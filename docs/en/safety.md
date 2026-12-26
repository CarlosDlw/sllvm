# Safety contract

sllvm exposes the LLVM C API as safe Seal. The private `sllvm::ffi` layer owns
every `extern "c"` declaration, raw pointer conversion, and `unsafe` block. The
public modules expose only safe Seal types and return `Result<T, Error>` for
every operation that can fail.

## Ownership model

- Owned LLVM objects (`Context`, `Module`, `DIBuilder`, `MemoryBuffer`,
  `TargetData`, `TargetMachine`, `TargetMachineOptions`, `PassBuilderOptions`,
  diagnostics, and other owning values) release their LLVM resource with `Drop`.
- Borrowed handles (`Type`, `Function`, `Parameter`, `BasicBlock`, `Value`,
  typed value views, globals, `Comdat`, metadata handles, debug handles, and
  instruction views) are `Copy` and never free LLVM memory.
- Seal regions tie borrowed handles to the owner they came from. A handle cannot
  outlive its `Context`, `Module`, or `DIBuilder`.
- The library is single-thread-confined and keeps no mutable global state.
  Do not send an owning LLVM value or a borrowed handle to another thread.
- Dropping a `Module` invalidates all handles borrowed from it. Drop owning
  values in the reverse order of creation when their lifetimes are related.

## Handle epochs and stale handles

LLVM objects can be deleted or replaced by API calls while old handles remain
copyable in Seal registers. Every mutable family keeps an internal epoch, and
every fallible access validates the handle epoch before calling LLVM:

- Modules increment their epoch when functions, globals, aliases, IFuncs,
  comdats, named metadata, or attached state are invalidated by deletion,
  cloning, linking, parsing, pass runs, or emission.
- Functions, parameters, function values, comdats, named metadata, block
  addresses, blocks, instructions, globals, aliases, IFuncs, metadata values,
  and debug handles validate their owning object and module before use.

A stale handle returns `ErrorKind::InvalidArgument` with a specific message,
such as `function is no longer valid`, `parameter is no longer valid`,
`function value is no longer valid`, `comdat is no longer valid`,
`named metadata is no longer valid`, `basic block is no longer valid`,
`instruction is no longer valid`,
`global value is no longer valid`, or `value is no longer valid`.

Cross-module and cross-context handles return `ErrorKind::WrongOwner` with a
message that names the owner mismatch, for example
`function belongs to a different LLVM module` or
`basic block belongs to a different LLVM module`.

## Infallible accessors

A small set of `Function` accessors are part of the stable public API with
infallible return types: `is_declaration`, `is_definition`, `param_count`,
`basic_block_count`, `entry_block`, `last_basic_block`, and
`basic_block_at`. They perform the same epoch check and panic with a documented
invariant message if the function handle is stale. Use the corresponding
fallible methods when a stale handle is possible, for example
`function.name()` or the block accessors that return `Result`.

## Validation boundary

All external inputs are validated before LLVM sees them:

- Names, sections, source filenames, and inline assembly reject embedded NUL
  bytes with `ErrorKind::NulInString`.
- Type widths, alignment values, address spaces, instruction counts, and
  string lengths are range-checked.
- Operand types, function signatures, terminator placement, builder insertion
  positions, and option combinations are checked before constructing IR.
- Malformed IR, bitcode, layout strings, and target names return typed parse or
  target errors, never internal LLVM assertions.
- Failed operations do not leave partially modified module state when the API
  documents rollback (target-machine module configuration rolls back on
  failure).
- File output uses a temporary file and atomic rename; no partial output file
  is observed after a failure.

## Rust-style FFI boundary

The FFI layer is private and audited mechanically by
`python3 tools/ffi_audit.py` (also `seal task ffi_audit`). The audit checks every
private `LLVM*` declaration against the installed LLVM 23.1 C headers and the
`libLLVM` shared library for missing declarations, return/parameter type or
arity mismatches, duplicate declarations, unresolved symbols, and unused
declarations. The expected result for this release is 684 declarations, zero
missing declarations, zero type/arity mismatches, zero duplicates, zero
unresolved symbols, and zero unused declarations; two test-only declarations
(`LLVMCreateMessage` and `LLVMCreateStringError`) are exercised by unit tests.

## Dynamic checks

`tests/hardening.sl` exercises owner-lifecycle stress loops, empty modules and
repeated verification, huge widths and zero lengths, long Unicode names,
retargeting and malformed buffers, and stale-handle families across functions,
parameters, function values, comdats, named metadata, block addresses, blocks,
and instructions. Valgrind Memcheck reports zero errors and zero definite or
indirect leaks for every test in `tests/hardening.sl` and
`tests/examples_acceptance.sl`.

## Error recovery

Errors are values, not process termination. Callers can repair input, discard a
stale handle, recreate a module or builder position, and retry. The
`examples/error-handling` package demonstrates recovery from a NUL name, a
wrong-owner operand, a verification failure, a stale global, and an emission
failure, then re-verifies the repaired module. See [errors.md](errors.md) for
the error kind reference and [architecture.md](architecture.md) for the layer
boundaries.
