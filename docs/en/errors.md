# Error reference

Every fallible sllvm operation returns `Result<T, Error>`. `Error` carries a
stable `ErrorKind` and an optional Seal-owned diagnostic message. Messages are
copied from LLVM diagnostics or produced by sllvm validation, so they do not
borrow from LLVM after the error is created.

`Error` implements both human and developer formatting and the standard
`std::error::Error` trait. `error.kind()`, `error.message()`, and
`error.is(kind)` inspect it without consuming it; check the kind before moving
the error into a `Result::Err` or another owner.

## Error kinds

| Kind | Meaning | Typical cause |
|------|---------|---------------|
| `NulInString` | A Seal string passed to C had an interior zero byte. | Function, block, global, section, filename, or inline-asm name containing `\0`. |
| `InvalidUtf8` | Bytes returned by LLVM were not valid UTF-8. | Printed IR or diagnostic bytes containing invalid encoding. |
| `NullHandle` | A required live object was null. | Internal FFI validation of a missing LLVM object. |
| `InvalidArgument` | An argument violated a documented precondition. | Stale handle, bad alignment, zero length where positive is required, unsupported width, invalid terminator position, invalid enum/property combination, malformed buffer. |
| `WrongOwner` | A handle belongs to another context, module, or function. | Cross-module operands, block insertion into a foreign function, cross-context type or metadata use. |
| `VerifyFailed` | LLVM verifier rejected a module or function. | Missing terminator, type mismatch, invalid instruction structure. |
| `EmitFailed` | Native code emission failed. | Target compatibility failure, invalid target machine state, codegen error. |
| `IoFailed` | A file read or write failed. | Missing file, permission error, atomic write failure. |
| `LinkFailed` | Linking a source module into a destination failed. | Duplicate symbol or link conflict. |
| `PassPipelineFailed` | A pass pipeline could not be parsed or executed. | Invalid pipeline string, pass-manager error, post-pass verification failure. |
| `UnsupportedVersion` | The loaded LLVM is not compatible with this build. | `require_supported_version()` on an unsupported `libLLVM`. |
| `LlvmMessage` | An LLVM operation reported an error message. | Generic LLVM C API failure without a more specific kind. |
| `JitFailed` | A JIT engine or LLVM JIT operation failed. | LLJIT creation, thread-safe module transfer, object linking, debug support, or another LLVM JIT failure. |
| `JitLookupFailed` | A JIT symbol could not be resolved. | Missing symbol in the main JITDylib or a null resolved executable address. |
| `JitDuplicateSymbol` | A JIT definition duplicated an existing symbol. | Adding a module, IR, bitcode, or object that defines an already-defined symbol. |
| `AllocationFailed` | A Seal allocation could not complete. | Out-of-memory or allocation failure. |

The developer names match the variant names; `error.kind().name()` returns
them. `Error` formats as `Kind: message` for humans and as
`Error { kind: Kind, message: Some("...") }` (or `message: None`) for
developers.

## Validation and stale-handle messages

Messages are stable enough for diagnostics and tests. Commonly observed
messages include:

- NUL input: `interior zero byte at position N` (the offset of the first zero
  byte), with `ErrorKind::NulInString`.
- Wrong owner: `function belongs to a different LLVM module`,
  `value belongs to a different LLVM module`,
  `basic block belongs to a different LLVM module`,
  `basic block does not belong to function`,
  `type belongs to a different LLVM context`,
  `metadata belongs to a different LLVM context`.
- Stale handles: `function is no longer valid`,
  `parameter is no longer valid`, `function value is no longer valid`,
  `comdat is no longer valid`, `named metadata is no longer valid`,
  `basic block is no longer valid`, `instruction is no longer valid`,
  `global value is no longer valid`, `value is no longer valid`.
- Builder state: `builder insertion position is no longer valid`.
- Verification: LLVM verifier text is copied into the error message.
- Pass pipelines: `PassPipelineFailed` with the parse or execution diagnostic.
- Linking: `LinkFailed` with the conflict diagnostic.
- JIT validation: `symbol name must not be empty` and
  `bitcode buffer must not be empty` with `InvalidArgument`; duplicate
  definitions report `symbol '<name>' is already defined in this JIT` with
  `JitDuplicateSymbol`; typed call mismatches report
  `symbol '<name>' has JIT signature <actual>, but <helper> requires <expected>`
  or the unsupported-signature form with `InvalidArgument`; unresolved lookup
  reports LLVM's copied diagnostic with `JitLookupFailed`.

Infallible `Function` accessors can panic with `function is no longer valid`
when called on a stale handle; see [safety.md](safety.md) for the list and the
fallible alternatives.

## Recovery pattern

Errors are recoverable values. A caller can check the kind, repair the input or
rebuild the stale state, and retry the operation:

1. Reject or sanitize NUL bytes before retrying a name or section update.
2. Replace an operand from another module/context with a value created in the
   target module/context, or install a fresh builder position.
3. Recreate or repair IR after `VerifyFailed`, then call `module.verify()`
   again.
4. Discard stale handles after deletion, cloning, linking, parsing, passes, or
   emission, and reacquire them by name or by rebuilding the query.
5. For target-machine module configuration failure, the module configuration
   rolls back before the error returns, so a corrected configuration can be
   applied again.
6. For atomic file write or emission failure, fix the destination or target
   compatibility and retry; no partial output file is left by the atomic path.
7. For JIT failures, fix invalid IR, bitcode, or object input before adding it
   again; a duplicate symbol leaves the engine unchanged, and an unresolved
   lookup or signature mismatch can be retried after adding the missing entry
   or calling the matching typed helper.

The tested `examples/error-handling` package implements this pattern end to
end. It triggers `NulInString`, `WrongOwner`, `VerifyFailed`, a stale global
error (`InvalidArgument` with `global value is no longer valid`), and
`EmitFailed`, repairs each condition, and verifies the module again. Its
acceptance test runs through `seal run -p error-handling --release --offline
--color=never` from the repository root.

## LLVM diagnostic capture

`ContextOptions` and `Context` opt-in diagnostic capture are exposed through
`Diagnostic` and `DiagnosticSeverity`. A captured diagnostic is owned Seal text
and remains valid after the LLVM call returns. Errors that copy LLVM text use
the same owned representation.
