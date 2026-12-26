# sllvm

sllvm is a safe Seal wrapper for the LLVM C API. It lets Seal programs build
LLVM IR through an idiomatic public API: modules, types, functions, basic
blocks, typed values, and an instruction builder.

The public API is pure, safe Seal. It uses regions, `Result` errors, borrowed
`Copy` handles, and owning values with `Drop`. Raw pointers, C handles, C
strings, and `unsafe` blocks stay inside the private FFI layer. Callers never
write `unsafe` or touch LLVM's C ABI.

The library targets LLVM 23.1 and is confined to one thread. It keeps no
mutable global state.

## Status

Phases 0 through 8 are implemented and verified, including slices 6a, 6b, and
6c. Phase 8 adds release hardening: an audited private FFI layer, stale-handle
checks across functions, parameters, function values, comdats, named metadata,
block addresses, blocks, and instructions, stress and edge tests, six tested
example packages, a committed API snapshot, reproducible CI tasks, Valgrind
checks, and complete mirrored English and Brazilian Portuguese documentation.
Phase 7 adds the New Pass Manager surface: typed `PassBuilderOptions`,
`PassPipelinePreset`, validated module and function pipeline runners, LLVM 23
size-preset handling, and conservative stale-handle invalidation. Phase 6 adds
the target registry, target and triple lookup, host queries, owned `TargetData`
layouts, `ByteOrder`, `TargetMachineOptions` and `TargetMachine`, module
configuration, codegen toggles, target-dependent function attributes, and
native object and assembly emission to owned memory buffers or atomic files.
Current public capabilities:

- `Error` and `ErrorKind` for typed, fallible operations with LLVM messages,
  including `IoFailed`, `LinkFailed`, `EmitFailed`, and `VerifyFailed`;
- LLVM version checks and idempotent target-registry initialization, including
  native host validation;
- `Target` registry enumeration and lookup, `ByteOrder`, host triple, triple
  normalization, and host CPU queries, plus owned `TargetData` layouts with
  size, alignment, pointer, offset, and intptr queries;
- `TargetMachineOptions`, `TargetMachine`, `CodeGenOptimizationLevel`,
  `CodeGenFileType`, `RelocationMode`, `CodeModel`, and `GlobalISelAbortMode`
  for target-machine creation, triple/CPU/features and data-layout getters,
  module configuration with rollback on failure, codegen toggles,
  target-dependent function attributes, and native object/assembly emission to
  owned memory buffers or atomically written files, with epoch invalidation of
  stale handles after emission;
- `PassBuilderOptions`, `PassPipelinePreset`, `run_passes`, and
  `run_passes_on_function` for New Pass Manager options, standard optimization
  presets, validated module and function pipelines, LLVM 23 `optsize`/`minsize`
  handling for `Os`/`Oz`, typed pipeline errors, and stale-handle invalidation
  after every pass run;
- `Context` ownership with options and opt-in diagnostic capture;
- `Type` handles, `TypeKind`, type constructors for integers, bytes, floating
  formats, pointers, functions, literal and identified structs with named
  lookup and body updates, arrays, fixed and scalable vectors, target
  extension types, label, metadata, token, and x86_amx, plus classification,
  struct, and target-extension queries;
- `Module` ownership, metadata, validated data layout, IR verification, IR
  text printing, IR and bitcode parsing from text, bytes, files, and buffers,
  cloning, linking, module inline assembly, IR and bitcode file output, and
  bitcode memory buffers;
- `Function`, `Parameter`, and `BasicBlock` declarations, lookups, naming,
  basic-block creation, insertion, movement, validated deletion, neighbor and
  terminator queries, predecessors, instruction iteration, verification, and
  function properties;
- typed property enums `Linkage`, `Visibility`, `DLLStorageClass`,
  `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`,
  `IntPredicate`, `RealPredicate`, `AtomicOrdering`, `AtomicRMWBinOp`, and
  `TailCallKind`;
- `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, and `Comdat` creation,
  lookup, iteration, properties, initializers, thread-local modes, validated
  deletion, and module epochs that reject stale handles;
- `Value` as a universal module value handle with kind, type, name, printing,
  constant checks, typed conversions, and `Module::value_of_constant`;
- typed value handles for integers, floats, pointers, structs, arrays,
  vectors, functions, and instructions, with instruction utilities;
- `Attribute`, `AttributeKind`, `AttributeLocation`, and `EnumAttribute` for
  enum and string attributes and function, parameter, return, and call-site
  editing;
- `ConstantValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags`, and `RealConstant`
  for scalar, string, aggregate, data-array, vector, pointer-auth, size, and
  constant-expression constructors, queries, and printing;
- `InlineAsmValue` and `InlineAsmDialect` for inline assembly;
- `BlockAddressValue` for module-owned block addresses;
- `Metadata`, `MetadataKind`, `MetadataValue`, `NamedMetadata`, and
  `ModuleFlag` for metadata strings, nodes, named metadata, module flags, and
  metadata attachments;
- `DIBuilder` and debug handles for scopes, compile units, subprograms,
  variables, expressions, locations, debug records, types, and end-to-end
  debug modules, plus debug version and stripping helpers;
- `MemoryBuffer` and `write_file_atomic` for owned LLVM memory buffers,
  zero-copy ownership of emitted buffers, and atomic file output;
- `Builder` for insertion positions, integer and floating-point constants,
  arithmetic with flags, comparisons, casts, memory and atomic operations,
  GEP, memory intrinsics, aggregate and vector operations, calls, and all
  terminators.

Not yet implemented: JIT execution.

## Example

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
  builder.build_ret(forty_two)?;
  module.verify()?;
  Result::Ok(())
}
```

The module verifies and contains a function named `answer` whose entry block
returns `i32 42`. Six complete standalone examples live under `examples/`:
`minimal-ir`, `kaleidoscope`, `debug-info`, `target-layout`, `pass-pipeline`,
and `error-handling`. Run them from the repository root:

```console
$ seal run -p minimal-ir --release --offline --color=never
$ seal task examples
$ seal task ci
```

`seal task examples` runs all six examples. `seal task ci` runs release check,
build, full tests, docs, API output, and the FFI audit.

## Documentation

- [English documentation](docs/en/README.md)
- [Documentação em português do Brasil](docs/pt_br/README.md)

Guides cover the context, types, constants and constant expressions, modules,
I/O, targets and data layouts, target machines, native code emission, pass
pipelines, functions, globals and property enums, basic blocks, typed values,
generic `Value`, attributes, builder, metadata, and debug information in both
languages. Additional guides cover the [safety contract](docs/en/safety.md),
[compatibility and versioning](docs/en/compatibility.md),
[errors](docs/en/errors.md), [cookbook](docs/en/cookbook.md),
[examples](docs/en/examples.md), and [module reference](docs/en/reference.md)
with their [Portuguese counterparts](docs/pt_br/README.md).

## Project layout

| Path | Contents |
|------|----------|
| `src/` | Public Seal modules and the private `ffi` layer. |
| `src/ffi/` | LLVM C declarations, opaque handles, conversions, and safe FFI wrappers. |
| `tests/` | Consumer integration tests, including `hardening.sl` and `examples_acceptance.sl`. |
| `examples/` | Six standalone example packages tested by the acceptance suite. |
| `tools/ffi_audit.py` | FFI audit against LLVM 23.1 headers and libLLVM symbols. |
| `api/sllvm-api.json` | Reviewed public API snapshot. |
| `docs/en/` | User documentation in English. |
| `docs/pt_br/` | User documentation in Brazilian Portuguese. |

## Design contract

- The public API contains no raw pointers, C scalar types, opaque LLVM handles,
  or `unsafe`.
- Seal regions tie handles to their owning context or module.
- Owned LLVM objects implement `Drop`; borrowed handles are `Copy` and never
  free LLVM memory.
- Every fallible operation returns `Result<T, Error>` with a stable error kind
  and, when available, a copied LLVM diagnostic message.
- Invalid arguments, cross-context or cross-module misuse, NUL names, and
  invalid IR are rejected before LLVM can reach an assertion or undefined
  behavior.
- All `extern "c"` declarations, raw pointer conversions, and `unsafe` blocks
  live in the private FFI layer.
