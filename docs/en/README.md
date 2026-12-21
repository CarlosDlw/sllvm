# sllvm

sllvm is a Seal library that wraps the LLVM C API for compiler construction.
A Seal program uses sllvm to create LLVM IR, optimize it, and emit native code.
The library is written in Seal, and its public API is pure, safe Seal.

## Status

The Phase 0 foundation is implemented and verified. sllvm currently provides:

- `Error` and `ErrorKind` for fallible operations, with human and developer
  formatting and `std::error::Error`;
- `LlvmVersion`, `llvm_version()`, `is_supported_version()`,
  `require_supported_version()`, and the baseline constants
  `SUPPORTED_LLVM_MAJOR` and `SUPPORTED_LLVM_MINOR`;
- `initialize_targets()` (also available as `targets::initialize()`) for
  idempotent LLVM target-registry initialization;
- the default package feature `llvm_23_1`, which selects the LLVM 23.1 C API
  declarations.

Public modules are `sllvm`, `sllvm::error`, `sllvm::support`, and
`sllvm::targets`. The internal `ffi` layer is not exposed. Higher-level IR,
module, builder, target-machine, pass, and debug APIs are not implemented yet;
[architecture.md](architecture.md) explains the layer and safety model they
build on.

## Requirements

- Seal 0.1 (`seal` and `sealc` on `PATH`)
- LLVM 23.1 C API on the host (`libLLVM` shared library and `llvm-c` headers)

## Commands

```console
$ seal check --project .
$ seal test --project .
$ seal build --project .
$ seal api --project . --json
$ seal doc --project . --format json
```

## Project layout

| Path | Contents |
|------|----------|
| `seal.toml` | Package manifest, features, and package API exposure. |
| `src/lib.sl` | Package root and public facade. |
| `src/error.sl` | `Error`, `ErrorKind`, formatting, and standard error integration. |
| `src/support.sl` | Runtime LLVM version, baseline constants, and compatibility checks. |
| `src/targets.sl` | Target registry initialization. |
| `src/ffi/` | Private FFI declarations, handle types, conversions, owned buffers, and FFI unit tests. |
| `tests/foundation.sl` | Consumer integration tests for linkage, version, errors, and target initialization. |
| `docs/en/` | User documentation in English. |
| `docs/pt_br/` | User documentation in Brazilian Portuguese. |

[architecture.md](architecture.md) describes the layers, error model, memory
ownership, version gate, and current foundation. The private FFI layer is never
part of the public API.

## Documentation policy

Every completed feature is documented in both `docs/en/` and `docs/pt_br/` in
the same change. Both directories keep the same structure and the same facts.
Documentation describes implemented behavior. Planned work lives in the local
implementation plan, not here.

## Design contract

- The public API uses safe Seal only: structs, enums, traits, references,
  slices, `String`, `Vec`, `Option`, `Result`, and standard-library types.
- The public API never exposes raw pointers (`*raw`), opaque C handles, or C
  scalar types, and never requires callers to write `unsafe`.
- Ownership and lifetimes are enforced with Seal regions. Owned LLVM objects
  release their resources with `Drop`.
- Fallible LLVM operations return typed `Result` errors that preserve LLVM
  diagnostics.
- All `extern "c"` declarations, raw pointer conversions, and `unsafe` blocks
  stay inside the private internal FFI layer.
- The library is single-thread-confined and keeps no mutable global state.

See [architecture.md](architecture.md) for details.
