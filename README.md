# sllvm

**Safe, typed LLVM IR construction and execution for Seal programs.**

sllvm exposes the LLVM C API as an idiomatic, memory-safe Seal library. A front
end can build and verify LLVM IR, describe DWARF debug information, configure
targets and pipelines, emit native objects or assembly, and execute code
in-process through LLJIT without writing raw pointers or `unsafe`.

The public API is pure Seal: named structs and enums, regions, `Copy` borrowed
handles, owning values with `Drop`, and `Result<T, Error>` for every fallible
operation. Every `extern "c"` declaration, opaque C handle, raw pointer
conversion, and `unsafe` block lives in the private `ffi` layer.

The library targets **LLVM 23.1**, is single-thread-confined, and keeps no
mutable global state.

## Status

**Phases 0 through 9 are implemented and verified.** The current release
provides the complete safe surface from version checks through in-process JIT
execution, with release gates, dynamic checks, an API snapshot, and mirrored
English and Brazilian Portuguese documentation.

Phase 9 adds the `sllvm::jit` module: owned LLJIT engines created from the host
or a consumed `TargetMachine`, verified handoff of IR, bitcode, `Module`, and
object files, duplicate-symbol detection, main-JITDylib lookup, borrowed
`JitSymbol` entries, signature-checked typed C ABI calls, JIT-specific error
kinds, optional GDB JIT debug support, and the `jit-repl` example.

## Capabilities

| Area | What is available |
|------|-------------------|
| **Context and diagnostics** | Owned `Context`, `ContextOptions`, optional diagnostic capture, value-name controls, and owned `Diagnostic` messages. |
| **Types** | Integers, byte, floating formats, pointers, functions, literal and identified structs, arrays, fixed and scalable vectors, target-extension types, label, metadata, token, x86_amx, predicates, and detailed queries. |
| **IR construction** | Owned `Module`, `Function`, `Parameter`, `BasicBlock`, typed value handles, universal `Value`, constants and constant expressions, inline assembly, block addresses, globals, aliases, IFuncs, comdats, attributes, and a complete `Builder` for arithmetic, casts, memory, atomics, GEP, intrinsics, aggregates, vectors, calls, and terminators. |
| **Metadata and debug** | Metadata strings, nodes, named metadata, module flags, attachments, `DIBuilder`, scopes, the full debug type surface, variables, expressions, locations, debug records, version helpers, and stripping. |
| **Module I/O and composition** | IR and bitcode parsing from text, bytes, files, and buffers; IR and bitcode output to files and buffers; cloning, linking, and module inline assembly. |
| **Targets and codegen** | Target registry and host queries, owned `TargetData` layouts, `ByteOrder`, `TargetMachineOptions`, `TargetMachine`, module configuration with rollback, codegen toggles, target-dependent attributes, and native object/assembly emission to owned buffers or atomic files. |
| **Optimization** | New Pass Manager `PassBuilderOptions`, `PassPipelinePreset` (`O0` through `O3`, `Os`, `Oz`), validated module and function pipeline runners, LLVM 23 `optsize`/`minsize` handling, and stale-handle invalidation after passes. |
| **JIT execution** | Owned LLJIT `Jit`, host or target-machine creation, verified `add_ir`/`add_bitcode`/`add_module`/`add_object`, duplicate rejection, `lookup`, borrowed `JitSymbol`, signature-checked `call_*` helpers for `void`, `i32`, `i64`, and `f64` scalar C signatures, target/layout/prefix/mangling queries, optional GDB JIT debug support, and deterministic drop cleanup. |
| **Errors and safety** | Typed `ErrorKind` values including `IoFailed`, `LinkFailed`, `EmitFailed`, `VerifyFailed`, `PassPipelineFailed`, `JitFailed`, `JitLookupFailed`, and `JitDuplicateSymbol`; stale-handle epochs across mutable families; validation before LLVM calls; owned LLVM diagnostics. |
| **Tooling** | Audited private FFI layer against LLVM 23.1 headers and libLLVM symbols, a public API snapshot, reproducible CI tasks, seven tested example packages, and Valgrind Memcheck verification. |

## Requirements

- Seal 0.1 (`seal` and `sealc`) with the 2026 edition.
- LLVM 23.1 C API headers and shared `libLLVM` installed on the host.
- POSIX file and atomic-rename semantics.
- For the JIT: host process executable-memory support (tested on Linux x86_64
  with the host LLVM target).
- For `seal task ffi_audit`: Python 3, `clang`, `nm`, and `llvm-config` (or
  discoverable `llvm-c` headers and `libLLVM`).
- For example acceptance tests: `seal` available on `PATH`.

## Quick start

Add sllvm to a Seal package:

```toml
[dependencies]
sllvm = { path = "../sllvm" }
```

Build, verify, and print a module:

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::Type;

func build_answer(context: *Context) -> Result<(), Error> {
  let module = Module::new(context, "answer")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 0] = [];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("answer", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let forty_two = builder.int_constant(i32_type, 42)?;
  let _ = builder.build_ret(forty_two)?;
  drop(builder);
  module.verify()?;
  Result::Ok(())
}
```

Run a function in-process with LLJIT:

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Jit;
use sllvm::Module;
use sllvm::Type;

func run_answer() -> Result<i32, Error> {
  let context = Context::new()?;
  let module = Module::new(&context, "jit-answer")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 0] = [];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("main", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let answer = builder.int_constant(i32_type, 42)?;
  let _ = builder.build_ret(answer)?;
  drop(builder);
  module.verify()?;

  let mut jit = Jit::new_host()?;
  jit.add_module(module)?;
  let symbol = jit.lookup("main")?;
  symbol.call_i32()
}
```

`run_answer()` returns `Ok(42)`. The engine owns the added module and code;
dropping `Jit` releases both. See [docs/en/jit.md](docs/en/jit.md) for every
supported signature, object linking, error behavior, and REPL details.

## Examples

Seven standalone packages live under `examples/`, each with its own
`seal.toml` and `src/main.sl`. Run any of them from the repository root:

```console
$ seal run -p minimal-ir --release --offline --color=never
$ seal run -p kaleidoscope --release --offline --color=never
$ seal run -p debug-info --release --offline --color=never
$ seal run -p target-layout --release --offline --color=never
$ seal run -p pass-pipeline --release --offline --color=never
$ seal run -p error-handling --release --offline --color=never
$ seal run -p jit-repl --release --offline --color=never
$ seal run -p jit-repl --release --offline --color=never -- "7 * 6" "100 - 58"
```

- **`minimal-ir`** — smallest verified `i32 42` module.
- **`kaleidoscope`** — expression compiler with lexer, parser, O2 pipeline, and
  native object emission.
- **`debug-info`** — `DIBuilder` compile unit, subprogram, parameters, and
  debug locations.
- **`target-layout`** — registry, host target/triple/CPU queries, `TargetData`
  layout queries, and `ByteOrder`.
- **`pass-pipeline`** — pre/post-optimization IR through a `TargetMachine` and
  `PassBuilderOptions`.
- **`error-handling`** — end-to-end typed error recovery with repairs and final
  verification.
- **`jit-repl`** — parses integer expressions (`+`, `-`, `*`, parentheses),
  compiles one function per expression into a single owned `Jit`, looks up the
  symbol, and executes it with the typed `call_i32` helper.

`seal task examples` runs all seven packages and checks their output. See
[docs/en/examples.md](docs/en/examples.md) for transcripts and markers, and
[docs/en/cookbook.md](docs/en/cookbook.md) for linked recipes.

## Safety contract

- The public API contains no raw pointers, C scalar types, opaque LLVM handles,
  or `unsafe`.
- Seal regions tie borrowed handles to their owning `Context`, `Module`,
  `DIBuilder`, or `Jit`; `JitSymbol` borrows its engine.
- Owned LLVM objects implement `Drop`; borrowed handles never free LLVM memory.
- Every fallible operation returns `Result<T, Error>` with a stable `ErrorKind`
  and, when available, a copied LLVM diagnostic.
- Invalid arguments, cross-context or cross-module misuse, embedded NUL bytes,
  malformed IR/bitcode/objects, duplicate JIT symbols, and typed signature
  mismatches are rejected with typed errors before LLVM can reach an assertion
  or undefined behavior.
- Module, block, function, parameter, value, global, comdat, metadata, and debug
  handle families validate epochs or ownership on fallible access; stale uses
  return `InvalidArgument` with a specific message.
- JIT calls are checked against the recorded scalar C signature and calling
  convention before any address cast or call. Only the documented scalar C ABI
  forms are callable; object-defined symbols resolve with
  `JitSignature::Unsupported` and typed helpers reject them, while JIT'd IR can
  still call object symbols through its IR declaration.
- All `extern "c"` declarations, raw pointer conversions, and `unsafe` blocks
  live in the private FFI layer.

Detailed guarantees are in
[docs/en/safety.md](docs/en/safety.md) and
[docs/pt_br/safety.md](docs/pt_br/safety.md).

## Architecture

```text
consumer Seal code
  -> public safe API (sllvm::* modules)
     -> internal safe helpers (conversion, validation, error mapping)
        -> private FFI module (extern "c", opaque handles, raw pointers, unsafe)
           -> system LLVM C API (libLLVM 23.1)
```

Public modules: `sllvm` (root facade), `sllvm::error`, `sllvm::support`,
`sllvm::targets`, `sllvm::target_machine`, `sllvm::passes`, `sllvm::jit`,
`sllvm::context`, `sllvm::types`, `sllvm::modules`, `sllvm::functions`,
`sllvm::blocks`, `sllvm::values`, `sllvm::builder`, `sllvm::metadata`,
`sllvm::debug`, `sllvm::enums`, `sllvm::globals`, `sllvm::attributes`, and
`sllvm::io`. The `ffi` layer is private and unexposed. The reviewed API snapshot
is [`api/sllvm-api.json`](api/sllvm-api.json).

See [docs/en/architecture.md](docs/en/architecture.md) for layer boundaries,
ownership rules, epochs, and the Phase 9 JIT design.

## Verification and CI

Release checks are reproducible through the manifest tasks:

```console
$ seal task ci          # check, build, full tests, docs, API output, FFI audit
$ seal task examples    # run every standalone example package
$ seal task ffi_audit   # audit private FFI prototypes and symbols
```

The `ci` task runs `seal check --release`, `seal build --release`,
`seal test --release --offline -j 1`, `seal doc --project . --format json`,
`seal api --project . --json`, and `python3 tools/ffi_audit.py`.

The FFI audit compares every private `LLVM*` declaration against the installed
LLVM 23.1 headers and libLLVM exports. The expected result is **705
declarations** with zero missing declarations, zero type/arity mismatches, zero
duplicates, zero unresolved symbols, and zero unused declarations; two
test-only declarations are exercised by unit tests.

Dynamic verification includes Valgrind Memcheck over `tests/hardening.sl`,
`tests/jit.sl`, `tests/examples_acceptance.sl`, and the private JIT FFI unit
tests, reporting zero errors and zero definite or indirect leaks. The API
snapshot is generated with `seal api --project . --json` and contains no raw
pointers, `unsafe`, or public declarations from the private FFI layer.

See [docs/en/compatibility.md](docs/en/compatibility.md) for LLVM baseline,
platform constraints, compatibility rules, and CI details.

## Project layout

| Path | Contents |
|------|----------|
| `src/` | Public Seal modules and the private `ffi` layer. |
| `src/ffi/` | LLVM C declarations, opaque handles, conversions, safe FFI wrappers, and unit tests. |
| `tests/` | Consumer integration tests, including `hardening.sl`, `jit.sl`, and `examples_acceptance.sl`. |
| `examples/` | Seven standalone example packages tested by the acceptance suite. |
| `tools/ffi_audit.py` | FFI audit against LLVM 23.1 headers and libLLVM symbols. |
| `api/sllvm-api.json` | Reviewed public API snapshot. |
| `docs/en/` | User documentation in English. |
| `docs/pt_br/` | User documentation in Brazilian Portuguese. |

## Documentation

- [English documentation](docs/en/README.md)
- [Documentação em português do Brasil](docs/pt_br/README.md)
- [JIT guide (EN)](docs/en/jit.md) · [Guia JIT (PT-BR)](docs/pt_br/jit.md)
- [Safety contract](docs/en/safety.md) · [Contrato de segurança](docs/pt_br/safety.md)
- [Errors](docs/en/errors.md) · [Erros](docs/pt_br/errors.md)
- [Compatibility](docs/en/compatibility.md) · [Compatibilidade](docs/pt_br/compatibility.md)
- [Cookbook](docs/en/cookbook.md) · [Cookbook](docs/pt_br/cookbook.md)
- [Examples](docs/en/examples.md) · [Exemplos](docs/pt_br/examples.md)
- [Module reference](docs/en/reference.md) · [Referência de módulos](docs/pt_br/reference.md)
