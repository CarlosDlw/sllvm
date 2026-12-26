# Module reference

The public package root is `sllvm`. It re-exports the principal API from the
public modules below. The private `ffi` layer is never exposed. Every module
uses typed `Result` errors and safe Seal types; ownership, epoch invalidation,
and validation rules are described in [safety.md](safety.md) and
[architecture.md](architecture.md).

## Public modules

| Module | Main public items | Guide |
|--------|-------------------|-------|
| `sllvm` (root) | Facade re-exports: `Error`, `ErrorKind`, `LlvmVersion`, `llvm_version`, `require_supported_version`, `Context`, `Type`, `Module`, `Function`, `BasicBlock`, `Builder`, `PassBuilderOptions`, `PassPipelinePreset`, `run_passes`, `PRESET_O2`, `Jit`, `JitSignature`, `JitSymbol`, enums, metadata, debug, globals, attributes, `MemoryBuffer`, `write_file_atomic`, and target helpers. | This file and [README.md](README.md) |
| `sllvm::error` | `Error`, `ErrorKind`, human/developer formatting, `std::error::Error`. | [errors.md](errors.md) |
| `sllvm::support` | `LlvmVersion`, `llvm_version()`, `is_supported_version()`, `require_supported_version()`, `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, baseline constants and metadata version helpers. | [compatibility.md](compatibility.md) |
| `sllvm::targets` | `initialize_targets()`, `initialize_native_targets()`, `targets::initialize()`, `targets::initialize_native()`, `Target`, registry enumeration/lookup, `host_triple()`, `normalize_triple()`, `host_cpu_name()`, `host_cpu_features()`, `TargetData`, `ByteOrder`. | [targets.md](targets.md) |
| `sllvm::target_machine` | `TargetMachineOptions`, `TargetMachine`, `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode`, module configuration, toggles, target-dependent attributes, object/assembly emission to memory buffers or atomic files. | [target_machine.md](target_machine.md), [codegen.md](codegen.md) |
| `sllvm::passes` | `PassBuilderOptions`, `PassPipelinePreset`, `run_passes()`, `run_passes_on_function()`, `PassPipelineFailed` behavior, preset constants such as `PRESET_O2`, LLVM 23 `Os`/`Oz` size attributes. | [passes.md](passes.md) |
| `sllvm::jit` | `Jit` (owned LLJIT), `JitSymbol` (borrowed lookup result), `JitSignature`: host and `TargetMachine` creation, verified IR/bitcode/`Module`/`MemoryBuffer` object handoff, duplicate rejection, main-JITDylib lookup, typed `call_void`/`call_i32`/`call_i64`/`call_f64` and `*_with`/`*_with_two` helpers, target/layout/prefix/mangling queries, debug support, `JitFailed`/`JitLookupFailed`/`JitDuplicateSymbol`. | [jit.md](jit.md) |
| `sllvm::context` | `Context`, `ContextOptions`, `Diagnostic`, `DiagnosticSeverity`, diagnostic capture, discard-value-names control, context ownership. | [context.md](context.md) |
| `sllvm::types` | `Type`, `TypeKind`, constructors for integer/byte/floating/label/metadata/token/x86_amx, pointers, function types, literal/identified/opaque structs with named lookup and `set_struct_body`, arrays, fixed and scalable vectors, target-extension types, predicates and detailed queries. | [types.md](types.md), [constants.md](constants.md) |
| `sllvm::modules` | `Module`: ownership, context borrow, metadata methods, verification, IR printing, IR/bitcode input from text/bytes/files/buffers, IR/bitcode output to files/buffers, cloning, linking, inline assembly, module epochs. | [modules.md](modules.md), [io.md](io.md) |
| `sllvm::functions` | `Function`, `Parameter`: declarations/definitions, verification, parameter access, basic-block management, names, properties, target-dependent attributes; stale-handle checks and documented infallible accessor panic invariants. | [functions.md](functions.md) |
| `sllvm::blocks` | `BasicBlock`: lookup, creation, insertion, movement, deletion, neighbor and terminator queries, predecessors, instruction iteration, validation. | [blocks.md](blocks.md) |
| `sllvm::values` | `Value`, `ValueKind`, typed views (`IntValue`, `FloatValue`, `PointerValue`, `StructValue`, `ArrayValue`, `VectorValue`, `FunctionValue`, `InstructionValue`), `ConstantValue`, `Opcode`, `GEPNoWrapFlags`, `RealConstant`, `InlineAsmValue`, `InlineAsmDialect`, `BlockAddressValue`, instruction editing, PHI/RAUW/erasure utilities. | [values.md](values.md), [constants.md](constants.md) |
| `sllvm::builder` | `Builder`, `LoadOptions`, `StoreOptions`, `AtomicCmpXchgOptions`, insertion-position control, constants, integer/floating arithmetic and flags, comparisons, casts, memory and atomic operations, GEP, memory intrinsics, aggregates, vectors, direct/indirect calls, terminators, attributes, debug locations. | [builder.md](builder.md) |
| `sllvm::metadata` | `Metadata`, `MetadataKind`, `MetadataValue`, `NamedMetadata`, `ModuleFlag`, `ModuleFlagBehavior`, metadata attachments on instructions/functions/globals/generic values. | [metadata.md](metadata.md) |
| `sllvm::debug` | `DIBuilder`, debug scopes (`DIFile`, `DICompileUnit`, `DISubprogram`, lexical blocks/files, namespaces, modules, imported entities), type handles (`DIType`, `DIBasicType`, `DISubroutineType`, `DIDerivedType`, `DICompositeType`, `DITypeArray`, `DIEnumerator`, `DISubrange`, `DISubrangeType`, `DIStringType`), variables, expressions, locations, labels, debug records, debug flags/languages/checksum/type encodings, module debug version helpers and stripping. | [debug.md](debug.md) |
| `sllvm::enums` | Property enums (`Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `ModuleFlagBehavior`), comparison predicates (`IntPredicate`, `RealPredicate`), atomic/tail-call enums (`AtomicOrdering`, `AtomicRMWBinOp`, `TailCallKind`), codegen enums, `ByteOrder`, `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`, `DebugFlag`, `DebugFlags`, with `code()`, `name()`, equality, and `Unknown(u32)` preservation. | [types.md](types.md), [debug.md](debug.md) |
| `sllvm::globals` | `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, `Comdat`: creation, lookup, iteration, properties, initializers, thread-local modes, validated deletion, module/global epochs. | [globals.md](globals.md) |
| `sllvm::attributes` | `Attribute`, `AttributeKind`, `AttributeLocation`, `EnumAttribute`: enum/string attributes, enum catalog, validated function, parameter, return, and call-site editing. | [attributes.md](attributes.md) |
| `sllvm::io` | `MemoryBuffer`, `write_file_atomic`: owned LLVM memory buffers, byte views, text validation, zero-copy ownership transfer, atomic file output. | [io.md](io.md) |

## Root facade

`seal api --project . --json` exposes the exact public names, signatures, and
module ownership for this release; the reviewed snapshot is
[`api/sllvm-api.json`](../api/sllvm-api.json). The root module re-exports the
principal types so a program can import from `sllvm` or from a specific public
module, for example:

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
```

The tested examples show both root imports and module-qualified imports. The
README example in `README.md` / [`README.md`](README.md) is the same minimal
module construction shown in `examples/minimal-ir`.

## Failure and ownership conventions

- Fallible methods return `Result<T, Error>`. Constructors that create owned
  LLVM resources (`Context`, `Module`, `DIBuilder`, `TargetMachine`,
  `TargetData`, buffers) return `Result` and release partial resources on
  failure.
- Borrowed handles are `Copy`; ownership stays with the owning context, module,
  or builder. Deleting or replacing IR invalidates handles through epochs.
- `WrongOwner` reports cross-context, cross-module, or cross-function use;
  `InvalidArgument` reports validation failures and stale handles; stale
  messages are listed in [errors.md](errors.md).
- Module/target/pass operations that can invalidate handles advance the relevant
  epoch even when the caller's access is otherwise read-only, so old views fail
  deterministically instead of reaching LLVM with dangling pointers.
- Validation happens before LLVM calls; LLVM diagnostics are copied into owned
  `Error` messages. See [safety.md](safety.md) for the full contract.

## Documentation map

- Concepts and layers: [architecture.md](architecture.md)
- Guarantees and audits: [safety.md](safety.md)
- LLVM/toolchain compatibility and versioning: [compatibility.md](compatibility.md)
- Errors and recovery: [errors.md](errors.md)
- Recipes from tested examples: [cookbook.md](cookbook.md)
- Example package index: [examples.md](examples.md)
- Feature guides: [context.md](context.md), [types.md](types.md),
  [constants.md](constants.md), [modules.md](modules.md), [io.md](io.md),
  [targets.md](targets.md), [target_machine.md](target_machine.md),
  [codegen.md](codegen.md), [passes.md](passes.md), [jit.md](jit.md),
  [functions.md](functions.md),
  [blocks.md](blocks.md), [values.md](values.md), [globals.md](globals.md),
  [attributes.md](attributes.md), [builder.md](builder.md),
  [metadata.md](metadata.md), [debug.md](debug.md)
