# Safety contract

sllvm exposes the LLVM C API as safe Seal. The private `sllvm::ffi` layer owns
every `extern "c"` declaration, raw pointer conversion, and `unsafe` block. The
public modules expose only safe Seal types and return `Result<T, Error>` for
every operation that can fail.

## Ownership model

- Owned LLVM objects (`Context`, `Module`, `DIBuilder`, `MemoryBuffer`,
  `TargetData`, `TargetMachine`, `TargetMachineOptions`, `PassBuilderOptions`,
  `Jit`, diagnostics, and other owning values) release their LLVM resource with
  `Drop`.
- Borrowed handles (`Type`, `Function`, `Parameter`, `BasicBlock`, `Value`,
  typed value views, globals, `Comdat`, metadata handles, debug handles,
  instruction views, and `JitSymbol`) are non-owning and never free LLVM
  memory. `JitSymbol` borrows its engine with a Seal lifetime; the other
  borrowed handles are `Copy` and tied to their owner's region.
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

## JIT execution safety

- `Jit` owns one LLJIT instance and every module, private LLVM context, and
  generated code allocation transferred into it. Dropping the engine releases
  pending modules that were never materialized and all JIT'd code exactly once.
- `add_ir` and `add_bitcode` parse into a fresh context, configure the module
  with the JIT target triple and data layout, verify it, and transfer it to a
  thread-safe module. The caller's context and diagnostics are untouched.
- `add_module` verifies the source module before copying its IR and consumes the
  module by value. The caller's context remains valid and independent.
- `add_object` consumes the memory buffer on every path and links the object
  through LLVM's object-linking layer. Object-defined symbols have no observable
  typed signature: lookup reports `JitSignature::Unsupported` and typed helpers
  reject them. JIT'd IR can still call object symbols using the IR declaration.
- Duplicate definitions known to the engine are rejected before the LLVM add
  call with `JitDuplicateSymbol`; the engine remains unchanged. LLVM-reported
  duplicates from object definitions are classified from the consumed error
  diagnostic.
- `Jit::lookup` validates non-empty and NUL-free names, resolves through the
  main JITDylib, and returns a `JitSymbol` that borrows the engine. The borrow
  prevents the symbol from outliving the engine or being used during a mutable
  engine operation such as adding another module.
- Typed call helpers compare the recorded LLVM signature and calling convention
  with the required C signature before converting the executable address to a C
  function pointer. Only default-convention scalar signatures in
  `JitSignature` are callable; variadic and non-default-convention functions are
  recorded as `Unsupported` and rejected. A mismatch returns `InvalidArgument`
  and never casts or calls the address. Executable addresses and raw function
  pointers never appear in a public signature.
- Typed calls assume trusted JIT'd code that follows the C ABI and does not
  unwind through the Seal caller. The engine and symbols are single-thread-
  confined like the rest of sllvm.

## Rust-style FFI boundary

The FFI layer is private and audited mechanically by
`python3 tools/ffi_audit.py` (also `seal task ffi_audit`). The audit checks every
private `LLVM*` declaration against the installed LLVM 23.1 C headers and the
`libLLVM` shared library for missing declarations, return/parameter type or
arity mismatches, duplicate declarations, unresolved symbols, and unused
declarations. The expected result for this release is 705 declarations, zero
missing declarations, zero type/arity mismatches, zero duplicates, zero
unresolved symbols, and zero unused declarations; two test-only declarations
(`LLVMCreateMessage` and `LLVMCreateStringError`) are exercised by unit tests.
The audit covers the LLJIT/Orc declarations, thread-safe module transfers,
object linking, symbol-pool lookup, and typed call wrappers.

## Dynamic checks

`tests/hardening.sl` exercises owner-lifecycle stress loops, empty modules and
repeated verification, huge widths and zero lengths, long Unicode names,
retargeting and malformed buffers, and stale-handle families across functions,
parameters, function values, comdats, named metadata, block addresses, blocks,
and instructions. `tests/jit.sl` and the private `src/ffi/jit_tests.sl` unit
tests exercise engine creation, module and object ownership handoff, duplicate
and unresolved symbols, signature mismatches, bitcode round trips, debug
support, null-handle guards, and repeated engine creation/drop with pending
unmaterialized modules. Valgrind Memcheck reports zero errors and zero definite
or indirect leaks for every test in `tests/hardening.sl`, `tests/jit.sl`, and
`tests/examples_acceptance.sl`.

## Error recovery

Errors are values, not process termination. Callers can repair input, discard a
stale handle, recreate a module or builder position, and retry. The
`examples/error-handling` package demonstrates recovery from a NUL name, a
wrong-owner operand, a verification failure, a stale global, and an emission
failure, then re-verifies the repaired module. `tests/jit.sl` demonstrates
JIT recovery from invalid IR or bitcode, duplicate symbols, unresolved lookup,
and typed signature mismatches without leaving the engine in a broken state.
See [errors.md](errors.md) for the error kind reference, [jit.md](jit.md) for
the JIT contract, and [architecture.md](architecture.md) for the layer
boundaries.
