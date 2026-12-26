# sllvm

sllvm is a Seal library that wraps the LLVM C API for compiler construction.
A Seal program uses sllvm to create LLVM IR, optimize it, and emit native code.
The library is written in Seal, and its public API is pure, safe Seal.

## Status

The Phase 0 foundation, Phase 1, Phase 2, and Phase 3 slices 3a, 3b, and 3c are
implemented and verified. Phase 4 slice 4a adds metadata kinds, metadata
tuples and node queries, named metadata, module flags, and metadata
attachments on instructions, functions, globals, and generic values. Phase 4
slice 4b adds `DIBuilder`, debug scopes, types, variables, expressions,
locations, debug records, and subprogram attachment. Phase 4 slice 4c adds the
complete debug type surface (derived, composite, enum, subrange, string, and
type-array handles), replaceable composite replacement, typed module debug
flags, debug-info stripping, and end-to-end debug module verification. Phase 5
slice 5a adds owned memory buffers, atomic file output, module IR and bitcode
file output, and function verification. Phase 5 slice 5b adds IR and bitcode
parsing from text, bytes, files, and buffers, module cloning, linking with
typed conflict errors, module inline assembly, and `ErrorKind::LinkFailed`. Phase 6 slice 6a adds
target initialization with native host validation, registry enumeration and
lookup, host triple/CPU queries, triple normalization, owned `TargetData`
layouts and layout queries, and `ByteOrder`. Phase 6 slice 6b adds typed
target-machine options and codegen enums, `TargetMachine` creation,
triple/CPU/features/data-layout getters, module configuration with rollback,
codegen toggles, and target-dependent function attributes. Phase 6 slice 6c
adds native object and assembly emission to owned memory buffers or atomic
files, `CodeGenFileType`, compatibility and verification gates, and epoch
invalidation of stale handles after emission. Phase 7 adds the New Pass
Manager surface in the `passes` module: typed `PassBuilderOptions`,
`PassPipelinePreset`, validated module and function pipeline runners, LLVM 23
`optsize`/`minsize` handling for `Os`/`Oz`, typed `PassPipelineFailed`
errors, and conservative stale-handle invalidation after every pass run.
Phase 8 adds release hardening: an audited private FFI layer, stale-handle
checks across functions, parameters, function values, comdats, named metadata,
block addresses, blocks, and instructions, stress and edge tests, six tested
example packages, a committed API snapshot, reproducible CI tasks, Valgrind
checks, and complete mirrored English and Brazilian Portuguese documentation.
Phase 9 adds safe LLJIT execution in the `jit` module: an owned `Jit` engine,
verified IR, bitcode, module, and object handoff, duplicate-symbol detection,
symbol lookup, typed C ABI call helpers with recorded signature checks,
JIT-specific error kinds, and the REPL-style `jit-repl` example.
sllvm currently provides:

- `Error` and `ErrorKind` for fallible operations, with human and developer
  formatting and `std::error::Error`;
- `LlvmVersion`, `llvm_version()`, `is_supported_version()`,
  `require_supported_version()`, and the baseline constants
  `SUPPORTED_LLVM_MAJOR` and `SUPPORTED_LLVM_MINOR`;
- `initialize_targets()` and `initialize_native_targets()` (also available as
  `targets::initialize()` and `targets::initialize_native()`) for idempotent
  LLVM target-registry initialization and host-backend validation;
- `Target` registry enumeration and lookup by name, triple, or host, with
  name/description copies and JIT, target-machine, and asm-backend
  availability;
- `targets::host_triple()`, `normalize_triple()`, `host_cpu_name()`, and
  `host_cpu_features()` for owned triple and host CPU queries;
- `TargetData` owned, context-independent layouts created from a layout string
  or a module snapshot, with layout-string round trips, size, store/ABI size,
  ABI/call-frame/preferred alignment, preferred global alignment, struct
  offset and element-at-offset queries, pointer sizes, byte order, and
  context-typed intptr types;
- `ByteOrder` with `BigEndian`, `LittleEndian`, and `Unknown(u32)`;
- `TargetMachineOptions`, `TargetMachine`, `CodeGenOptimizationLevel`,
  `CodeGenFileType`, `RelocationMode`, `CodeModel`, and
  `GlobalISelAbortMode` for target-machine creation, triple/CPU/features and
  data-layout getters, module configuration,
  codegen toggles, target-dependent function attributes, and native object or
  assembly emission to owned memory buffers or atomically written files, with
  stale-handle invalidation after emission;
- `PassBuilderOptions`, `PassPipelinePreset`, `run_passes`, and
  `run_passes_on_function` for New Pass Manager options, standard optimization
  presets, validated module and function pipelines, LLVM 23 size-preset
  attributes, typed pipeline errors, and stale-handle invalidation after every
  pass run;
- `Jit`, `JitSymbol`, and `JitSignature` for owned LLJIT execution, host or
  target-machine creation, verified `add_ir`/`add_bitcode`/`add_module`/
  `add_object` handoff, duplicate-definition rejection, main-JITDylib lookup,
  borrowed symbols, signature-checked typed `call_*` helpers for `void`,
  `i32`, `i64`, and `f64` scalar C signatures, target and mangling queries,
  optional GDB JIT debug support, and deterministic drop cleanup;
- `Context`, `ContextOptions`, `Diagnostic`, and `DiagnosticSeverity` for LLVM
  context ownership, discard-value-names control, and opt-in diagnostic
  capture;
- `Type`, `TypeKind`, and the context type constructors for `void`, integers
  and bytes of any supported width, `half`, `bfloat`, `float`, `double`,
  `x86_fp80`, `fp128`, `ppc_fp128`, `label`, `metadata`, `token`, `x86_amx`,
  opaque pointers with address spaces, function types with varargs,
  literal/packed/empty and named opaque structs with `set_struct_body`, arrays,
  fixed-width and scalable vectors, and target extension types, plus named
  type lookup, printing, and context-ownership checks;
- type classification predicates and detailed queries for bit widths, pointer
  address spaces, element types, array and vector lengths, function
  signatures, struct metadata and fields, and target-extension parameters,
  with typed errors for wrong type categories;
- `Module` for owning an LLVM module, querying its context, reading or writing
  its identifier, source filename, target triple, and validated data layout,
  verifying its IR, printing LLVM IR text, parsing IR and bitcode from text,
  bytes, files, and memory buffers, cloning and linking modules, reading and
  editing module inline assembly, writing IR and bitcode to files, and
  producing bitcode memory buffers;
- `Function`, `Parameter`, and `BasicBlock` for declaring functions, verifying
  functions, inspecting parameters, appending, inserting, moving, deleting,
  naming, and looking up basic blocks, checking declaration/definition state,
  and reading function properties (linkage, visibility, DLL storage, unnamed
  address, alignment, section, calling convention, GC name, personality, and
  comdat);
- `MemoryBuffer`, `write_file_atomic`, and the `io` module for owned LLVM
  memory buffers, zero-copy ownership of emitted buffers, and atomic file
  output with typed I/O failures;
- `Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`,
  `ThreadLocalMode`, and `ComdatSelectionKind` as typed enums with unknown-code
  preservation;
- `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, and `Comdat` with creation,
  exact-name lookup, iteration, address spaces, properties, initializers,
  thread-local and externally-initialized state, resolver and aliasee access,
  validated deletion, and stale-handle rejection after deletion;
- `Value` as a universal module-owned value handle with kind, type, name,
  printing, constant checks, typed conversions, and `Module::value_of_constant`;
- `IntValue`, `FloatValue`, `FunctionValue`, `PointerValue`, `StructValue`,
  `ArrayValue`, `VectorValue`, and `InstructionValue` for typed, module-owned
  value handles with type, name, identity, typed views, and instruction
  utilities;
- `Attribute`, `AttributeKind`, `AttributeLocation`, and `EnumAttribute` for
  context-owned enum and string attributes, the full LLVM 23.1 enum attribute
  catalog, and validated CRUD at function, parameter, return, and call-site
  slots;
- `ConstantValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags`, and `RealConstant`
  for scalar, byte, floating-point, string, data-array, struct, array, vector,
  pointer-auth, size, and constant-expression constructors, queries, and
  printing;
- `InlineAsmValue` and `InlineAsmDialect` for inline assembly;
- `BlockAddressValue` for module-owned block addresses;
- `Metadata`, `MetadataKind`, `MetadataValue`, `NamedMetadata`, and
  `ModuleFlag` for metadata strings, tuples, node queries, kinds, named
  metadata, module flags, and metadata-as-value handles;
- `ModuleFlagBehavior` for module flag linking behaviors;
- metadata attachments (`metadata`, `set_metadata`, `erase_metadata`) on
  `Value`, `InstructionValue`, `Function`, and `GlobalVariable`;
- `DIBuilder` and debug handles (`DIFile`, `DICompileUnit`, `DISubprogram`,
  `DILexicalBlock`, `DILexicalBlockFile`, `DINamespace`, `DIModule`,
  `DIImportedEntity`, `DIType`, `DIBasicType`, `DISubroutineType`, `DIDerivedType`,
  `DICompositeType`, `DITypeArray`, `DIEnumerator`, `DISubrange`,
  `DISubrangeType`, `DIStringType`, `DIExpression`, `DIGlobalVariable`,
  `DIGlobalVariableExpression`, `DILocalVariable`, `DILabel`, and `DILocation`)
  with constructors, queries, replaceable composite replacement, debug records,
  debug locations on builders and instructions, and function subprogram
  attachment;
- module debug state (`Module::debug_metadata_version`, `debug_info_version`,
  `set_debug_info_version`, `dwarf_version`, `set_dwarf_version`, and
  `strip_debug_info`) plus `DEBUG_METADATA_VERSION` and
  `debug_metadata_version()` for the loaded LLVM;
- `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`,
  `DebugFlag`, and `DebugFlags` for debug metadata construction;
- `Builder` for owning an LLVM instruction builder, setting insertion
  positions, creating integer and floating-point constants, building integer
  arithmetic and bitwise operations with `nsw`/`nuw`/`exact` flags,
  floating-point arithmetic with fast-math flags, integer and floating-point
  comparisons, casts, `freeze`, memory and atomic operations with options,
  GEP, memory intrinsics, aggregate and vector operations, direct/indirect
  calls, and all terminators including `switch`, `indirectbr`, `invoke`,
  `landingpad`, `resume`, and `callbr`, validating ownership, operand types,
  options, and terminator rules before calling LLVM;
- the default package feature `llvm_23_1`, which selects the LLVM 23.1 C API
  declarations.

Public modules are `sllvm`, `sllvm::error`, `sllvm::support`, `sllvm::targets`,
`sllvm::target_machine`, `sllvm::passes`, `sllvm::jit`, `sllvm::context`,
`sllvm::types`, `sllvm::modules`, `sllvm::functions`, `sllvm::blocks`,
`sllvm::values`, `sllvm::builder`, `sllvm::metadata`, `sllvm::debug`,
`sllvm::enums`, `sllvm::globals`, `sllvm::attributes`, and `sllvm::io`. The
internal `ffi` layer is not exposed. [architecture.md](architecture.md) explains
the layer and safety model they build on.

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
$ seal test --release --offline --color=never -j 1
$ seal task ci
$ seal task examples
$ seal task ffi_audit
```

## Project layout

| Path | Contents |
|------|----------|
| `seal.toml` | Package manifest, features, package API exposure, workspace members, and CI task definitions. |
| `examples/` | Seven standalone example packages (`minimal-ir`, `kaleidoscope`, `debug-info`, `target-layout`, `pass-pipeline`, `error-handling`, `jit-repl`), tested by `tests/examples_acceptance.sl`. |
| `tools/ffi_audit.py` | FFI audit against LLVM 23.1 headers and libLLVM symbols. |
| `api/sllvm-api.json` | Reviewed public API snapshot. |
| `src/lib.sl` | Package root and public facade. |
| `src/error.sl` | `Error`, `ErrorKind`, formatting, and standard error integration. |
| `src/support.sl` | Runtime LLVM version, baseline constants, and compatibility checks. |
| `src/targets.sl` | Target registry initialization and native host validation; `src/targets/registry.sl` adds `Target` enumeration, lookup, and queries; `src/targets/triple.sl` adds host triple, normalization, and host CPU helpers; `src/targets/data_layout.sl` adds owned `TargetData` and layout queries. |
| `src/target_machine.sl` | Module documentation; `src/target_machine/options.sl` adds owned `TargetMachineOptions` and setters; `src/target_machine/machine.sl` adds `TargetMachine` creation, getters, data layout, module configuration, toggles, and `Drop`; `src/target_machine/emission.sl` adds compatibility and verification gates plus object/assembly emission to memory buffers and atomic files. |
| `src/passes.sl` | Module documentation; `src/passes/preset.sl` adds `PassPipelinePreset`; `src/passes/options.sl` adds owned `PassBuilderOptions` and validated setters; `src/passes/run.sl` adds pipeline validation, LLVM 23 size-attribute handling, module and function runners, post-run verification, and handle invalidation. |
| `src/jit.sl` | Module documentation; `src/jit/engine.sl` adds owned `Jit`, host and target-machine creation, target/layout/prefix/mangling getters, debug support, and `Drop`; `src/jit/modules.sl` adds `add_ir`, `add_bitcode`, `add_module`, `add_object`, definition collection, and duplicate rejection; `src/jit/symbol.sl` adds `Jit::lookup`, borrowed `JitSymbol`, and typed `call_*` helpers; `src/jit/signature.sl` adds `JitSignature` and function classification. |
| `src/context.sl` | `Context` ownership, options, and diagnostic capture. |
| `src/types.sl` | `Type` borrowed handles; `src/types/scalars.sl`, `src/types/special.sl`, and `src/types/compound.sl` hold the `Context` constructors; `src/types/structs.sl` holds named lookup, struct queries, and body updates; `src/types/target_ext.sl` holds target-extension construction and queries; `src/types/kind.sl` holds `TypeKind`; `src/types/queries.sl` holds classification and structure queries. |
| `src/modules.sl` | Owning `Module` with context borrow, metadata methods, verification, and printing; `src/modules/io.sl` adds IR/bitcode output, `src/modules/input.sl` adds IR/bitcode parsing, `src/modules/composition.sl` adds cloning and linking, and `src/modules/inline_asm.sl` adds module inline assembly. |
| `src/io.sl` | Owned `MemoryBuffer` and atomic file writer; `src/io/buffer.sl` adds buffer operations, owned LLVM buffer transfer, and text validation; `src/io/atomic.sl` adds `write_file_atomic`. |
| `src/functions.sl` | Borrowed `Function` and `Parameter` handles, function creation, verification, lookups, parameter access; `src/functions/properties.sl` adds function properties and `add_target_dependent_attr`. |
| `src/enums.sl` | Property enums (`Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `ModuleFlagBehavior`), comparison predicates (`IntPredicate`, `RealPredicate`), atomic/tail-call enums (`AtomicOrdering`, `AtomicRMWBinOp`, `TailCallKind`), `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode`, and `ByteOrder` with code/name helpers and unknown-code preservation. |
| `src/attributes.sl` | `Attribute`, `AttributeKind`, `AttributeLocation`, and attribute CRUD; `src/attributes/catalog.sl` holds `EnumAttribute`; `src/attributes/attribute.sl` holds creation and queries; `src/attributes/editing.sl` holds validated function, parameter, and call-site editing. |
| `src/globals.sl` | `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, and `Comdat`; `src/globals/` holds creation, lookup, properties, initializers, deletion, and conversions. |
| `src/blocks.sl` | Borrowed `BasicBlock` handles and queries; `src/blocks/editing.sl` adds insertion, movement, and validated deletion; `src/blocks/queries.sl` adds neighbors, terminators, predecessors, and instruction iteration. |
| `src/values.sl` | Borrowed typed value handles `IntValue`, `FloatValue`, and `FunctionValue`; `src/values/value.sl` adds universal `Value`; `src/values/instruction.sl` adds `InstructionValue`; `src/values/pointer.sl`, `aggregate_values.sl`, `typed_support.sl`, and `instruction_editing.sl` add pointer/aggregate handles, conversions, staleness checks, and instruction utilities; `src/values/kind.sl`, `opcode.sl`, `constant_types.sl`, `constant.sl`, `constants.sl`, `constant_expressions.sl`, `inline_asm.sl`, and `block_address.sl` add constants, expressions, inline assembly, and block addresses. |
| `src/metadata.sl` | `Metadata` and `MetadataValue` handles, strings, nodes, and ownership checks; `src/metadata/` adds `MetadataKind`, metadata queries, `NamedMetadata`, module flags, and metadata attachments. |
| `src/debug.sl` | Debug handles and `DIBuilder`; `src/debug/text.sl` parses LLVM metadata text; `src/debug/scopes.sl`, `types.sl`, `derived.sl`, `composite.sl`, `type_array.sl`, `enumerator.sl`, `subrange.sl`, `subrange_type.sl`, `string_type.sl`, `type_builder.sl`, `module_debug.sl`, `variables.sl`, `locations.sl`, `attachments.sl`, and `builder.sl` add scopes, the complete debug type surface, module debug state, variables, expressions, locations, debug records, and subprogram attachment. |
| `src/builder.sl` | Owning `Builder` positions, epoch-validated positions, and lifecycle; `src/builder/instructions.sl` adds constants, calls, and basic terminators; `src/builder/arithmetic.sl` and `integer_flags.sl` add integer arithmetic and flags; `bitwise.sl`, `floating.sl`, `comparisons.sl`, `casts.sl`, `casts_pointer.sl`, and `terminators.sl` add bitwise, floating-point, comparison, cast, and extended terminator builders; `memory.sl`, `memory_options.sl`, `gep.sl`, `atomic.sl`, `intrinsics.sl`, `aggregate.sl`, `calls.sl`, and `operand_checks.sl` add memory, GEP, atomic, intrinsic, aggregate/vector, and value-based call builders; `flags.sl` adds flag value types. |
| `src/ffi/` | Private FFI declarations, handle types, conversions, owned buffers, context/type/module/function/global/enum/block/value/builder/target-machine/emission/pass-builder/JIT wrappers, epochs, and FFI unit tests. |
| `tests/foundation.sl` | Consumer integration tests for linkage, version, errors, and target initialization. |
| `tests/targets.sl` | Consumer integration tests for target initialization, registry enumeration and lookup, host resolution, availability flags, triple normalization, host CPU queries, and typed lookup errors. |
| `tests/target_data.sl` | Consumer integration tests for owned `TargetData` creation, layout round trips, scalar and aggregate queries, struct offsets, address spaces and intptr types, byte order, module snapshots, validation errors, and repeated create/drop. |
| `tests/target_machine.sl` | Consumer integration tests for codegen enums, target-machine options and validation, host and cross-target machines, getter and data-layout round trips, `configure_module`, toggles, abort modes, and target-dependent attributes. |
| `tests/native_emission.sl` | Consumer integration tests for `CodeGenFileType`, host object/assembly emission at O0 and O2, atomic file output and destination preservation, compatibility, verification, path and file-kind errors, combined IR/bitcode/object/assembly outputs, determinism, and stale handles after emission. |
| `tests/native_link.sl` | Consumer integration tests that link and run the emitted object and the emitted assembly through the host compiler driver, asserting exit status 42 and failing clearly without a driver. |
| `tests/cross_target_emission.sl` | Consumer integration tests that select an installed non-host target with target-machine and asm-backend support (AArch64 preferred), emit an object, and check a different ELF machine field from the host object. |
| `tests/debug_object_emission.sl` | Consumer integration tests that emit a host object from a complete `DIBuilder` debug module and parse the ELF section-name table for `.debug_info`, `.debug_abbrev`, and `.debug_line`. |
| `tests/passes.sl` | Consumer integration tests for preset and options validation, pipeline folding and DCE, loop vectorization, LLVM 23 `Os`/`Oz` attributes, invalid-pipeline errors preserving the module and gating stale handles, function pipelines, and AA pipeline lifetime across repeated runs. |
| `tests/pass_pipeline_e2e.sl` | Consumer end-to-end test that optimizes a loop module with every preset, emits an object, links and runs it through the host compiler driver, and checks exit status 55. |
| `tests/jit.sl` | Consumer integration tests for Seal-built module handoff, every typed JIT signature, signature mismatches, duplicate and unresolved symbols, invalid IR and bitcode, object linking from IR, debug support, and repeated lifecycle cleanup. |
| `tests/hardening.sl` | Release hardening tests: owner-lifecycle stress loops, empty modules and repeated verification, huge widths and zero lengths, long Unicode names, retargeting and malformed buffers, and stale-handle families with typed errors. |
| `tests/examples_acceptance.sl` | Acceptance tests that run every standalone example package in release mode through `seal run -p <package>` and check exit status and stdout markers. |
| `tests/context.sl` | Consumer integration tests for context creation, options, diagnostics controls, and drop safety. |
| `tests/types.sl` | Consumer integration tests for type constructors, printing, identity, and validation errors. |
| `tests/type_queries.sl` | Consumer integration tests for extended scalar and special types, `TypeKind`, predicates, detailed queries, and wrong-kind errors. |
| `tests/scalable_vectors.sl` | Consumer integration tests for scalable vector spellings, queries, composition, bounds, and context checks. |
| `tests/structs.sl` | Consumer integration tests for literal and identified structs, named lookup, struct queries, bodies, recursion, and packed transitions. |
| `tests/target_ext.sl` | Consumer integration tests for target-extension parameters, recognized-name count rules, queries, and validation errors. |
| `tests/modules.sl` | Consumer integration tests for module ownership, metadata, validation, and drop safety. |
| `tests/io.sl` | Consumer integration tests for `MemoryBuffer`, byte views, validation, and atomic file writes. |
| `tests/module_output.sl` | Consumer integration tests for module IR/bitcode output, atomic preservation, and function verification. |
| `tests/module_input.sl` | Consumer integration tests for IR and bitcode parsing from text, bytes, files, and buffers, typed parse errors, and context independence. |
| `tests/module_composition.sl` | Consumer integration tests for module cloning, linking, duplicate-symbol diagnostics, epoch invalidation, inline assembly, caller diagnostic isolation, and block-address deletion safety after parsing and cloning. |
| `tests/functions.sl` | Consumer integration tests for function declarations, names, lookups, parameters, and errors. |
| `tests/blocks.sl` | Consumer integration tests for basic blocks, verification failures, and module IR printing. |
| `tests/values.sl` | Consumer integration tests for typed value handles, names, types, integer views, and validation errors. |
| `tests/builder.sl` | Consumer integration tests for builder positions, constants, arithmetic, branches, loops, calls, terminators, and lifecycle loops. |
| `tests/builder_errors.sl` | Consumer integration tests for builder validation, terminator rules, type mismatches, and cross-module/cross-context misuse. |
| `tests/constants.sl` | Consumer integration tests for scalar, byte, real, string, data, struct, array, vector, pointer-auth, size, and alignment constants, queries, and error paths. |
| `tests/constant_expressions.sl` | Consumer integration tests for integer arithmetic, casts, GEP validation, vector expressions, flags, and error paths. |
| `tests/inline_asm.sl` | Consumer integration tests for inline-assembly construction, dialect, flags, and error paths. |
| `tests/block_address.sl` | Consumer integration tests for module-owned block addresses, queries, and membership errors. |
| `tests/metadata.sl` | Consumer integration tests for metadata strings, nodes, kinds, tuples, metadata values, and context ownership. |
| `tests/metadata_named.sl` | Consumer integration tests for named metadata lookup, insertion, operand appends, iteration, and validation. |
| `tests/metadata_flags.sl` | Consumer integration tests for module flag behaviors, add/query/list operations, duplicates, and validation. |
| `tests/metadata_attachments.sl` | Consumer integration tests for instruction, function, global, and generic value metadata attachments. |
| `tests/debug_builder.sl` | Consumer integration tests for `DIBuilder`, scopes, basic and subroutine types, variables, expressions, locations, debug records, subprogram attachment, validation, and lifecycle. |
| `tests/debug_types.sl` | Consumer integration tests for derived, composite, enum, subrange, string, and type-array debug handles, replaceable composites, getters, parent/kind validation, and cross-context errors. |
| `tests/debug_module.sl` | Consumer integration tests for debug module flags and stripping plus a complete verified debug module with struct, global variable, subprogram, locals, member access, and IR checks. |
| `tests/enums.sl` | Consumer integration tests for property enum codes, names, equality, and unknown-code rejection. |
| `tests/function_properties.sl` | Consumer integration tests for function properties, IR spelling, alignment, personality, and validation errors. |
| `tests/globals.sl` | Consumer integration tests for globals, aliases, IFuncs, comdats, initializers, deletion rules, stale handles, and IR printing. |
| `tests/block_editing.sl` | Consumer integration tests for block insertion, movement, deletion rules, stale handles, terminators, predecessors, and instruction iteration. |
| `tests/generic_value.sl` | Consumer integration tests for universal `Value` queries, conversions, and stale-global checks. |
| `tests/attributes.sl` | Consumer integration tests for the enum attribute catalog, attribute creation and queries, and validated function, parameter, and call-site CRUD. |
| `tests/builder_flags_comparisons.sl` | Consumer integration tests for integer flags, bitwise operations, floating-point arithmetic and fast-math flags, and comparisons. |
| `tests/builder_casts.sl` | Consumer integration tests for integer, floating-point, pointer, address-space casts, `freeze`, and validation errors. |
| `tests/builder_terminators.sl` | Consumer integration tests for `switch`, `indirectbr`, `invoke`, `landingpad`, `resume`, and `callbr` terminators and validation errors. |
| `tests/builder_memory.sl` | Consumer integration tests for alloca, malloc/free, loads/stores with options, global strings, memory intrinsics, sync scopes, and validation errors. |
| `tests/builder_gep_atomics.sl` | Consumer integration tests for GEP builders/flags, struct GEP, fences, atomic RMW, cmpxchg options, and validation errors. |
| `tests/builder_aggregates.sl` | Consumer integration tests for PHI/select/va_arg, vector and aggregate operations, typed value handles, and staleness. |
| `tests/builder_calls.sl` | Consumer integration tests for value-based direct/indirect calls, invokes, callbr, and validation errors. |
| `tests/builder_instruction_utils.sl` | Consumer integration tests for opcodes, parents, sibling navigation, terminators, tail-call kinds, RAUW, erasure, and staleness. |
| `docs/en/` | User documentation in English. |
| `docs/pt_br/` | User documentation in Brazilian Portuguese. |

[architecture.md](architecture.md) describes the layers, error model, memory
ownership, version gate, and current foundation. [context.md](context.md)
documents context creation, options, and diagnostic capture.
[types.md](types.md) documents the borrowed type handles, constructors,
`TypeKind`, classification, and queries.
[modules.md](modules.md) documents module ownership, metadata, data layout
validation, verification, printing, IR/bitcode output, parsing, cloning,
linking, and inline assembly. [io.md](io.md) documents memory buffers, module
input and composition methods, atomic file writes, and the complete text output
surface. [targets.md](targets.md) documents target initialization, registry and
host queries, owned `TargetData`, layout queries, and `ByteOrder`.
[target_machine.md](target_machine.md) documents target-machine options,
creation, getters, data layouts, module configuration, toggles, and
target-dependent function attributes. [codegen.md](codegen.md) documents
native object and assembly emission, `CodeGenFileType`, validation gates,
atomic file output, handle invalidation, cross-target and debug-section
behavior, and toolchain notes. [passes.md](passes.md) documents
`PassBuilderOptions`, `PassPipelinePreset`, module and function pipeline
runners, LLVM 23 `Os`/`Oz` handling, pipeline validation, stale handles, error
messages, and an end-to-end optimize-emit-link-run example.
[jit.md](jit.md) documents owned LLJIT lifecycle, verified IR/bitcode/module/
object handoff, duplicate and lookup errors, typed C signature helpers,
object-symbol restrictions, safety rules, and the REPL example.
[functions.md](functions.md) documents
function declarations, parameters, properties, and naming. [blocks.md](blocks.md)
documents basic blocks, editing, queries, deletion epochs, and
declaration/definition transitions. [values.md](values.md) documents typed
value handles, universal `Value`, and naming rules. [globals.md](globals.md)
documents property enums, globals, aliases, IFuncs, comdats, and stale-handle
rules. [attributes.md](attributes.md) documents attributes, the enum catalog,
and validated function, parameter, return, and call-site editing.
[builder.md](builder.md) documents builder positions, constants, integer and
floating-point arithmetic, flags, bitwise operations, comparisons, casts,
memory operations, GEP, atomics, memory intrinsics, aggregates and vectors,
generic calls, terminators, instruction utilities, and validation errors. [constants.md](constants.md)
documents constants, constant expressions, inline assembly, block addresses,
metadata values, and their validation rules. [metadata.md](metadata.md)
documents metadata kinds, named metadata, module flags, and metadata
attachments. [debug.md](debug.md) documents `DIBuilder`, debug scopes, the full
debug type surface, module debug state, variables, expressions, debug
locations, debug records, and subprogram attachment. The private FFI layer is
never part of the public API. [safety.md](safety.md) documents ownership, stale
handles, validation boundaries, and audits; [compatibility.md](compatibility.md)
documents LLVM/toolchain compatibility, versioning, the API snapshot, and CI
tasks; [errors.md](errors.md) is the error kind and recovery reference;
[cookbook.md](cookbook.md) provides recipes linked to the tested examples;
[examples.md](examples.md) indexes the example packages; and
[reference.md](reference.md) maps the public modules and their guides.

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
