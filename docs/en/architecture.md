# sllvm architecture

## Purpose

sllvm lets Seal programs build and process LLVM IR without touching LLVM's C
ABI. Target users are compilers: a front end creates types, functions, globals,
and instructions through the safe API, runs the optimization pipeline, and
emits object files, assembly, or bitcode.

## Layers

The library has three layers. Dependencies point only downward.

```text
consumer Seal code
  -> public safe API
     -> internal safe helpers (conversion, validation, error mapping)
        -> private FFI module (extern "c", opaque types, raw pointers, unsafe)
           -> system LLVM C API (libLLVM)
```

### Public safe API

The public API is pure Seal:

- named structs and enums, not C handles or integer flags;
- `*T` and `*mut T` references with inferred or written regions;
- `*str` / `String` for text, `*[u8]` / `Vec<u8>` for bytes, `*Path` for paths;
- `Option` for absent objects and `Result<T, Error>` for fallible operations;
- `Drop` on owning wrappers and `Copy` on non-owning borrowed handles;
- no `*raw`, no C scalar types, no opaque FFI types, no `unsafe` required of
  callers.

LLVM concepts keep their own names (`Context`, `Module`, `Builder`, `Type`,
`Function`, `BasicBlock`, `TargetMachine`, and so on). C-specific names and
functions do not leak into this layer.

The current public modules are `sllvm` (root facade and re-exports),
`sllvm::error`, `sllvm::support`, `sllvm::targets`, `sllvm::target_machine`,
`sllvm::passes`, `sllvm::jit`, `sllvm::context`, `sllvm::types`,
`sllvm::modules`, `sllvm::functions`, `sllvm::blocks`, `sllvm::values`,
`sllvm::builder`, `sllvm::metadata`, `sllvm::debug`, `sllvm::enums`,
`sllvm::globals`, `sllvm::attributes`, and `sllvm::io`.

### Internal safe helpers

This layer converts Seal values to FFI values and back. In the current
foundation it:

- converts `*str` / `String` to NUL-terminated buffers and rejects interior NUL
  bytes with a typed error carrying the byte offset;
- copies LLVM-owned C strings into Seal `String` values and releases the
  original with the matching LLVM disposer;
- wraps LLVM error references and `char *` error messages in `Error` values,
  consuming the LLVM error reference;
- rejects null handles and maps allocation failures to typed errors;
- validates the runtime LLVM version against the build baseline.

### Private FFI layer

The `ffi` module is internal and is not exposed by the package API. It holds:

- `extern "c"` prototypes for LLVM C API functions, grouped by concern;
- one opaque `extern type` per LLVM opaque handle, so different handles cannot
  be mixed accidentally;
- exact C scalar spellings (`c_uint`, `c_int`, `c_char`, `size_t`);
- every raw pointer conversion and every `unsafe` block.

Its files are:

| Path | Responsibility |
|------|----------------|
| `ffi/handles.sl` | Opaque `extern type` handles and C scalar aliases. |
| `ffi/core.sl` | LLVM 23.1 C declarations and the `link "LLVM"` directive. |
| `ffi/init.sl` | Target registry initializer declarations for all backends in `libLLVM`. |
| `ffi/raw.sl` | Safe internal wrappers around the unsafe version and initialization calls. |
| `ffi/strings.sl` | C string conversion, UTF-8 handling, error references, and owned LLVM messages. |
| `ffi/target_registry.sl` | Raw target enumeration, lookup, name/description copies, availability flags, host triple/CPU/features, and triple normalization. |
| `ffi/target_data.sl` | Raw `TargetData` creation/snapshot/disposal, layout-string copies, byte order, pointer sizes, intptr-in-context types, type sizes and alignments, preferred global alignment, and struct offset queries. |
| `ffi/target_machine.sl` | Raw target-machine options creation, disposal, and setters; machine creation with null-result mapping; triple/CPU/features getters; owned data-layout creation; boolean toggles; abort-mode validation; and target-dependent function attributes. |
| `ffi/target_emission.sl` | Raw `LLVMTargetMachineEmitToMemoryBuffer` declaration and wrapper with file-kind validation, null-handle checks, owned-buffer transfer, failure buffer disposal, and copied or synthesized error messages. |
| `ffi/pass_builder.sl` | Raw New Pass Manager option create/dispose/setters, boolean flag conversion, AA borrowed-pointer installation with owned buffer validation, inliner threshold range validation, module and function pass runners, and consumed error-reference message copying and disposal. |
| `ffi/jit.sl` | Raw ORC/LLJIT creation from the host or a consumed target machine, disposal, target/layout/global-prefix/mangling queries, debug support, private-context IR/bitcode preparation with target configuration and verification, thread-safe module transfer, object linking with ownership transfer, symbol lookup, and duplicate-error classification. |
| `ffi/jit_call.sl` | Typed C ABI call wrappers for `void`, `i32`, `i64`, and `f64` entries with zero, one, or two scalar arguments, sending every address cast and call through private `unsafe` blocks. |
| `ffi/jit_tests.sl` | Unit tests for null JIT handles, null callable addresses, error classification, and host engine creation failures. |
| `ffi/memory_buffer.sl` | Internal owning `RawMemoryBuffer` wrapper with from-file loading, owned LLVM buffer transfer, byte views, and `Drop`. |
| `ffi/context.sl` | Context creation, configuration, diagnostic callback, owned diagnostic sink, and scoped diagnostic handler capture. |
| `ffi/types.sl` | Raw type constructors, type-kind validation, owner checks, and type printing. |
| `ffi/type_queries.sl` | Raw type-category queries for bit widths, address spaces, element types, array and vector lengths, function return types, and contained-type traversal for recursion checks. |
| `ffi/special_types.sl` | Raw scalable-vector creation and target-extension creation, parameter validation, and queries. |
| `ffi/structs.sl` | Raw named-type lookup, struct queries, and validated body updates for identified structs. |
| `ffi/modules.sl` | Raw module creation, disposal, metadata access, verification, printing, and data layout validation. |
| `ffi/module_output.sl` | Raw bitcode-to-memory-buffer writer. |
| `ffi/module_input.sl` | Raw IR and bitcode parsers with non-consuming buffers and scoped diagnostic capture. |
| `ffi/module_composition.sl` | Raw module cloning and linking with source consumption, same-context validation, and scoped diagnostic capture. |
| `ffi/module_inline_asm.sl` | Raw module inline-assembly get, set, and append wrappers. |
| `ffi/module_block_addresses.sl` | Iterative module scanner for block-address references in values, instructions, debug records, and metadata. |
| `ffi/analysis.sl` | Raw function verification with module-verifier message retrieval. |
| `ffi/functions.sl` | Raw function creation, lookup, naming, value types, and parameter access. |
| `ffi/core_globals.sl` | LLVM 23.1 C declarations for global values, globals, aliases, IFuncs, comdats, and temporal/use queries. |
| `ffi/core_blocks.sl` | LLVM 23.1 C declarations for function properties, basic-block editing, instruction iteration, and terminator successors. |
| `ffi/epochs.sl` | Per-module global/block/instruction deletion epochs, conservative all-category bumps, and block-address pins. |
| `ffi/global_values.sl` | Raw global-value/property wrappers, use checks, module operand ownership, and comdat wrappers. |
| `ffi/globals.sl` | Raw global variable, alias, and IFunc creation, lookup, iteration, initializer, deletion, and target validation. |
| `ffi/function_properties.sl` | Raw function calling-convention, GC-name, and personality wrappers. |
| `ffi/blocks.sl` | Raw basic-block append, iteration, naming, lookup, insertion, movement, deletion, instruction queries, successors, and external-use checks. |
| `ffi/values.sl` | Raw value-kind, context ownership, constant checks, naming support, global-value-kind support, and printing. |
| `ffi/constant_support.sl` | Shared constant validation, type helpers, and byte copying. |
| `ffi/constant_scalars.sl` | Scalar, string, data-array, and size constant constructors and queries. |
| `ffi/constant_composites.sl` | Struct, array, vector, pointer-auth, and block-address constants. |
| `ffi/constant_arithmetic.sl` | Integer arithmetic constant expressions. |
| `ffi/constant_casts.sl` | Cast constant expressions and bit-width validation. |
| `ffi/constant_gep.sl` | GEP validation and element/shuffle constant expressions. |
| `ffi/inline_asm.sl` | Inline-assembly construction and queries. |
| `ffi/metadata.sl` | Metadata string/node construction and metadata-value queries. |
| `ffi/metadata_names.sl` | Shared validation for metadata names, named metadata names, and module flag keys. |
| `ffi/metadata_kinds.sl` | Metadata kind ids, direct kind queries, and MDNode kind classification. |
| `ffi/named_metadata.sl` | Raw named metadata lookup, insertion, iteration, operand copying, and append wrappers. |
| `ffi/module_flags.sl` | Raw module flag copying, lookup, and validated append wrappers. |
| `ffi/metadata_attachments.sl` | Raw instruction and global-object metadata attachment wrappers. |
| `ffi/core_debug.sl` | LLVM 23.1 C declarations for debug info, DIBuilder, debug metadata, and debug records. |
| `ffi/debug_builder.sl` | Raw DIBuilder lifecycle, debug metadata constructors, record insertion, and debug-flag validation. |
| `ffi/debug_queries.sl` | Raw debug metadata queries, text extraction, operand access, debug-location attachment, subprogram queries, and compile-unit detection. |
| `ffi/debug_types.sl` | Raw debug type constructors, getters, type-array creation, composite replacement, module debug flags, debug-info metadata version, and stripping. |
| `ffi/attributes.sl` | Raw enum and string attribute creation, queries, and function/call-site CRUD wrappers. |
| `ffi/builder.sl` | Raw builder lifecycle, positions, constants, arithmetic, calls, and basic terminators. |
| `ffi/builder_integer.sl` | Raw flagged integer arithmetic, shifts, and bitwise wrappers. |
| `ffi/builder_float.sl` | Raw floating-point arithmetic, negation, and fast-math flag wrappers. |
| `ffi/builder_compare.sl` | Raw integer and floating-point comparison wrappers. |
| `ffi/builder_cast.sl` | Raw cast and `freeze` wrappers. |
| `ffi/builder_terminators.sl` | Raw `switch`, `indirectbr`, `invoke`, `resume`, `landingpad`, and `callbr` wrappers. |
| `ffi/builder_memory.sl` | Raw memory, allocation, load/store option, global-string, and memory-intrinsic wrappers. |
| `ffi/builder_aggregate.sl` | Raw GEP, aggregate/vector, PHI, select, and va_arg wrappers. |
| `ffi/builder_atomic.sl` | Raw fence, atomic RMW, cmpxchg, and sync-scope wrappers. |
| `ffi/instruction_utils.sl` | Raw instruction inspection, PHI incoming, tail-call, erasure, and RAUW wrappers. |
| `ffi/core_ops.sl` | Shared raw validation and naming helpers for 3c builders and typed handles. |
| `ffi/tests.sl` | Unit tests for the private FFI layer. |
| `ffi/context_tests.sl` | Unit tests for context FFI and the diagnostic sink. |
| `ffi/io_tests.sl` | Unit tests for memory-buffer loading, byte views, atomic write failures, bitcode output, function verification, and scoped diagnostic capture. |
| `ffi/module_io_tests.sl` | Unit tests for raw module parsing, cloning, linking, inline assembly, invalid handles, truncated buffers, and diagnostic handler restoration. |
| `ffi/module_block_addresses_tests.sl` | Unit tests for null-handle validation in the module block-address scanner. |
| `ffi/types_tests.sl` | Unit tests for type FFI wrappers and validation helpers. |
| `ffi/type_queries_tests.sl` | Unit tests for type-query FFI wrappers, byte bounds, and wrong-kind errors. |
| `ffi/special_types_tests.sl` | Unit tests for scalable-vector and target-extension FFI wrappers, parameter-count rules, and wrong-kind errors. |
| `ffi/structs_tests.sl` | Unit tests for named lookup, struct queries, body validation, recursion rejection, and packed transitions. |
| `ffi/modules_tests.sl` | Unit tests for module FFI wrappers and length-based string copying. |
| `ffi/functions_tests.sl` | Unit tests for function and parameter FFI wrappers. |
| `ffi/blocks_tests.sl` | Unit tests for basic-block FFI wrappers. |
| `ffi/block_editing_tests.sl` | Unit tests for block editing, external uses, instruction iteration, and terminator successors. |
| `ffi/epochs_tests.sl` | Unit tests for module epochs and block-pin tracking. |
| `ffi/globals_tests.sl` | Unit tests for global properties, uses, aliases, IFuncs, comdats, and index validation. |
| `ffi/function_properties_tests.sl` | Unit tests for calling convention, GC name, and personality wrappers. |
| `ffi/attributes_tests.sl` | Unit tests for raw attribute creation, queries, validation, and CRUD wrappers. |
| `ffi/values_tests.sl` | Unit tests for value-kind and integer-constant FFI wrappers. |
| `ffi/builder_tests.sl` | Unit tests for builder, signature, and block-parent FFI wrappers. |
| `ffi/builder_operations_tests.sl` | Unit tests for 3c raw builder, sync-scope, aggregate, atomic, and instruction-utility wrappers. |
| `ffi/debug_builder_tests.sl` | Unit tests for raw DIBuilder handles, kind and string validation, debug records, debug queries, and disposer lifecycle. |
| `ffi/debug_types_tests.sl` | Unit tests for raw debug type constructors, validation errors, type arrays, replacement, and module debug state. |
| `ffi/target_registry_tests.sl` | Unit tests for null target handles, lookup with and without messages, owned-message disposal, name/description copies, NUL names, byte-order enum conversion, and registry termination. |
| `ffi/target_data_tests.sl` | Unit tests for null TargetData/type/global handles, owned layout disposal, borrowed module-layout snapshots, layout-string message disposal, raw query guards, and invalid enum codes. |
| `ffi/target_machine_tests.sl` | Unit tests for null target-machine options/machine/target handles, option and abort-mode code validation, machine creation null-result mapping, getter message disposal, data-layout ownership, null-safe toggles, and target-dependent attribute validation. |
| `ffi/target_emission_tests.sl` | Unit tests for raw emission null handles, invalid file-kind codes rejected before LLVM, owned buffer transfer, failed-result buffer disposal, missing-message synthesis, LLVM message disposal, and all-category epoch bumps. |
| `ffi/pass_builder_tests.sl` | Unit tests for null pass-builder option handles, boolean flag conversion, empty and NUL AA pipelines, out-of-range inliner thresholds, raw runner null and stale-handle checks, consumed error messages, missing-message fallback, and conservative epoch bumps after pass calls. |

Every `unsafe` block documents its invariant: non-null, live owner, initialized,
and ABI-correct arguments.

## Implemented foundation

| Module | Public items |
|--------|--------------|
| `root` | Re-exports `Error`, `ErrorKind`, `LlvmVersion`, `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, `is_supported_version`, `llvm_version`, `require_supported_version`, `initialize_targets`, `initialize_native_targets`, `Target`, `TargetData`, `ByteOrder`, `TargetMachine`, `TargetMachineOptions`, `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode`, `PassBuilderOptions`, `PassPipelinePreset`, `run_passes`, `run_passes_on_function`, `Context`, `ContextOptions`, `Diagnostic`, `DiagnosticSeverity`, `Type`, `TypeKind`, `Module`, `MemoryBuffer`, `write_file_atomic`, `Function`, `Parameter`, `BasicBlock`, `IntValue`, `FunctionValue`, `InstructionValue`, `PointerValue`, `StructValue`, `ArrayValue`, `VectorValue`, `Value`, `ConstantValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags`, `RealConstant`, `InlineAsmValue`, `InlineAsmDialect`, `BlockAddressValue`, `Metadata`, `MetadataKind`, `MetadataValue`, `NamedMetadata`, `ModuleFlag`, `DIBuilder`, `DIFile`, `DICompileUnit`, `DISubprogram`, `DILexicalBlock`, `DILexicalBlockFile`, `DINamespace`, `DIModule`, `DIImportedEntity`, `DIType`, `DIBasicType`, `DISubroutineType`, `DIExpression`, `DIGlobalVariable`, `DIGlobalVariableExpression`, `DILocalVariable`, `DILabel`, `DILocation`, `DIScope`, `DIDerivedType`, `DICompositeType`, `DITypeArray`, `DIEnumerator`, `DISubrange`, `DISubrangeType`, `DIStringType`, `DEBUG_METADATA_VERSION`, `debug_metadata_version`, `Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `FloatValue`, `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, `Comdat`, `Attribute`, `AttributeKind`, `AttributeLocation`, `EnumAttribute`, `IntPredicate`, `RealPredicate`, `AtomicOrdering`, `AtomicRMWBinOp`, `ModuleFlagBehavior`, `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`, `DebugFlag`, `DebugFlags`, `TailCallKind`, `LoadOptions`, `StoreOptions`, `AtomicCmpXchgOptions`, `FastMathFlags`, `IntegerArithmeticFlags`, and `Builder`. |
| `error` | `ErrorKind` with `NulInString`, `InvalidUtf8`, `NullHandle`, `InvalidArgument`, `WrongOwner`, `VerifyFailed`, `EmitFailed`, `IoFailed`, `LinkFailed`, `PassPipelineFailed`, `UnsupportedVersion`, `LlvmMessage`, `JitFailed`, `JitLookupFailed`, `JitDuplicateSymbol`, and `AllocationFailed`; `Error` with `new`, `with_message`, `kind`, `message`, and `is`; `ErrorKind::name`. |
| `support` | `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, `LlvmVersion`, `llvm_version`, `is_supported_version`, and `require_supported_version`. |
| `targets` | `initialize` and `initialize_native`; `Target` with `all`, `by_name`, `from_triple`, `host`, `name`, `description`, `has_jit`, `has_target_machine`, `has_asm_backend`, and `is_same`; `host_triple`, `normalize_triple`, `host_cpu_name`, and `host_cpu_features`; `TargetData` with `from_layout`, `from_module`, `layout_string`, `size_in_bits`, `store_size`, `abi_size`, `abi_alignment`, `call_frame_alignment`, `preferred_alignment`, `preferred_global_alignment`, `element_at_offset`, `offset_of_element`, `pointer_size`, `pointer_size_for_address_space`, `byte_order`, `intptr_type`, and `intptr_type_for_address_space`; and `ByteOrder` from `enums`. |
| `target_machine` | `TargetMachineOptions` with `new`, `set_cpu`, `set_features`, `set_abi`, `set_optimization_level`, `set_relocation_mode`, and `set_code_model`; `TargetMachine` with `new`, `target`, `triple`, `cpu`, `features`, `data_layout`, `configure_module`, `set_asm_verbosity`, `set_fast_isel`, `set_global_isel`, `set_global_isel_abort`, and `set_machine_outliner`, plus `emit_to_memory_buffer`, `emit_object_to_memory_buffer`, `emit_assembly_to_memory_buffer`, `emit_to_file`, `emit_object_to_file`, and `emit_assembly_to_file`; `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel`, and `GlobalISelAbortMode` from `enums`. |
| `passes` | `PassBuilderOptions` with `new`, `set_verify_each`, `set_debug_logging`, `set_aa_pipeline`, `set_loop_interleaving`, `set_loop_vectorization`, `set_slp_vectorization`, `set_loop_unrolling`, `set_forget_all_scev_in_loop_unroll`, `set_licm_mssa_opt_cap`, `set_licm_mssa_no_acc_for_promotion_cap`, `set_call_graph_profile`, `set_merge_functions`, and `set_inliner_threshold`; `PassPipelinePreset` with `O0`, `O1`, `O2`, `O3`, `Os`, `Oz`, `name`, and `pipeline`; `run_passes` and `run_passes_on_function`. |
| `jit` | `Jit` with `new_host`, `new`, `triple`, `data_layout`, `global_prefix`, `mangled_name`, `enable_debug_support`, `add_ir`, `add_bitcode`, `add_module`, `add_object`, and `lookup`; `JitSymbol` with `name`, `signature`, `jit`, `call_void`, `call_i32`, `call_i32_with`, `call_i32_with_two`, `call_i64`, `call_i64_with`, `call_i64_with_two`, `call_f64`, `call_f64_with`, and `call_f64_with_two`; `JitSignature` with `Void`, `I32`, `I32FromI32`, `I32FromI32I32`, `I64`, `I64FromI64`, `I64FromI64I64`, `F64`, `F64FromF64`, `F64FromF64F64`, and `Unsupported`, plus `name`, `display_name`, and `is_supported`. |
| `context` | `Context` with `new`, `with_options`, `set_discard_value_names`, `should_discard_value_names`, `sync_scope_id`, `enable_diagnostics`, `disable_diagnostics`, `diagnostics_enabled`, `diagnostic_count`, `take_diagnostics`, `clear_diagnostics`, and `discarded_diagnostic_count`; `ContextOptions`; `Diagnostic` with `severity` and `message`; `DiagnosticSeverity`. |
| `types` | `Type` with `context`, `is_same`, `print_to_string`, `kind`, classification predicates, detailed queries, `set_struct_body`, struct queries, and target-extension queries; `TypeKind` with `name`, `label`, and formatted output; `Context` constructors `void_type`, `int1_type`, `int8_type`, `int16_type`, `int32_type`, `int64_type`, `int128_type`, `int_type`, `byte_type`, `half_type`, `bfloat_type`, `float_type`, `double_type`, `x86_fp80_type`, `fp128_type`, `ppc_fp128_type`, `label_type`, `metadata_type`, `token_type`, `x86_amx_type`, `pointer_type`, `pointer_type_with_address_space`, `function_type`, `struct_type`, `opaque_struct_type`, `array_type`, `vector_type`, `scalable_vector_type`, and `target_ext_type`, plus `named_type` lookup. |
| `modules` | `Module` with `new`, `context`, `identifier`, `set_identifier`, `source_filename`, `set_source_filename`, `target_triple`, `set_target_triple`, `data_layout`, `set_data_layout`, `verify`, `print_to_string`, `write_ir_to_file`, `write_bitcode_to_memory_buffer`, `write_bitcode_to_file`, `parse_ir`, `parse_ir_file`, `parse_ir_buffer`, `parse_bitcode`, `parse_bitcode_file`, `parse_bitcode_buffer`, `clone`, `link_from`, `inline_asm`, `set_inline_asm`, and `append_inline_asm`. |
| `io` | `MemoryBuffer` with `from_bytes`, `from_file`, `len`, `is_empty`, `bytes`, and `to_vec`, including zero-copy ownership of emitted buffers; `write_file_atomic`. |
| `functions` | `Function` with `name`, `set_name`, `function_type`, `verify`, `is_declaration`, `is_definition`, `is_same`, `param_count`, `param`, `to_value`, linkage/visibility/DLL/unnamed/alignment/section/calling-convention/GC/personality/comdat properties, `add_target_dependent_attr`, and `Value` property access; `Parameter` with `name`, `set_name`, `param_type`, `is_same`, and `to_value`; `Module` methods `add_function`, `function_count`, `function_at`, and `named_function`. |
| `enums` | `Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `IntPredicate`, `RealPredicate`, `AtomicOrdering`, `AtomicRMWBinOp`, `TailCallKind`, `CodeGenOptimizationLevel`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode`, and `ByteOrder` with `code`, `name`, equality including `Unknown(u32)`, and `Format`. |
| `attributes` | `Attribute`, `AttributeKind`, `AttributeLocation`, and `EnumAttribute`; context constructors; queries; and validated CRUD on functions, parameters, returns, and call sites. |
| `globals` | `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, and `Comdat`; module creation, lookup, count/at iteration, address spaces, properties, initializers, thread-local/externally-initialized state, aliasee/resolver access, validated deletion, and `Value` conversions. |
| `blocks` | `BasicBlock` with `name`, `set_name`, `is_same`, `to_value`, `function`, `next_block`, `previous_block`, `terminator`, `instruction_count`, `first_instruction`, `last_instruction`, `instruction_at`, `predecessor_count`, and `predecessor_at`; `Function` methods `basic_block_count`, `append_basic_block`, `insert_basic_block_before`, `insert_basic_block_after`, `last_basic_block`, `move_basic_block_before`, `move_basic_block_after`, `delete_basic_block`, `entry_block`, `basic_block_at`, and `named_basic_block`. |
| `values` | `IntValue`, `FloatValue`, `FunctionValue`, `InstructionValue`, `PointerValue`, `StructValue`, `ArrayValue`, `VectorValue`, and universal `Value` handles; instruction inspection and editing utilities (`opcode`, `parent_block`, `next_instruction`, `previous_instruction`, `is_terminator`, `erase_from_parent`, `replace_all_uses_with`, PHI incoming helpers, `tail_call_kind`/`set_tail_call_kind`); `ConstantValue`, `InlineAsmValue`, `BlockAddressValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags`, `RealConstant`, and `InlineAsmDialect`; `ConstantValue::to_value`, context constant constructors, and `Function::block_address`; `Module::value_of_constant`. |
| `metadata` | `Metadata`, `MetadataValue`, `MetadataKind`, `NamedMetadata`, and `ModuleFlag` handles; `Context::md_string`, `md_node`, `md_tuple`, `metadata_as_value`, and `metadata_kind_id`; `Metadata` kind/string/node/operand/printing queries; module named metadata lookup/insertion/iteration/operands/append; module flags (`add_module_flag`, `module_flag`, `module_flags`); metadata attachments on `Value`, `InstructionValue`, `Function`, and `GlobalVariable`; `ModuleFlagBehavior` in `enums` and root exports. |
| `debug` | `DIBuilder` lifecycle (`new`, `new_disallow_unresolved`, `finalize`, `finalize_subprogram`), debug scopes, the complete debug type surface (basic, subroutine, derived, composite, type array, enumerator, subrange, string, forward declaration, replaceable composite, and replacement), module debug state (`debug_metadata_version`, `strip_debug_info`, typed debug-info/DWARF flags), variables, expressions, locations, labels, imported entities, debug records, function subprogram attachment, and debug metadata queries; `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`, `DebugFlag`, and `DebugFlags` in `enums` and root exports. |
| `builder` | `Builder` with `new`, `context`, `insertion_block`, `position_at_end`, `position_before`, `clear_insertion_point`, `int_constant`, `float_constant`, integer arithmetic and flags, bitwise operations, floating-point arithmetic and fast-math flags, `build_icmp`, `build_fcmp`, all cast builders and `build_freeze`, `build_call`, `build_ret`, `build_ret_void`, `build_ret_float`, `build_br`, `build_condbr`, `build_switch`, `build_indirectbr`, `build_invoke`, `build_landingpad`, `build_resume`, `build_callbr`, `build_callbr_inline_asm`, `build_unreachable`, memory builders (`build_alloca`, `build_array_alloca`, `build_malloc`, `build_array_malloc`, `build_free`, `build_load`, `build_load_with_options`, `build_store`, `build_store_with_options`, `build_global_string`), GEP builders (`build_gep`, `build_in_bounds_gep`, `build_gep_with_flags`, `build_struct_gep`), atomic builders (`build_fence`, `build_atomic_rmw`, `build_atomic_cmpxchg`), memory intrinsics (`build_memset`, `build_memcpy`, `build_memmove`), aggregate/vector builders (`build_phi`, `build_select`, `build_va_arg`, `build_extract_element`, `build_insert_element`, `build_shuffle_vector`, `build_extract_value`, `build_insert_value`), value-based call builders (`build_call_with_values`, `build_indirect_call`, `build_invoke_with_values`, `build_indirect_invoke`, `build_callbr_with_values`, `build_callbr_inline_asm_with_values`); `FastMathFlags`, `IntegerArithmeticFlags`, `LoadOptions`, `StoreOptions`, and `AtomicCmpXchgOptions`. |

`ErrorKind` implements `Copy`, `Clone`, `PartialEq`, `Eq`, `Format<Human>`, and
`Format<Developer>`. `Error` implements `Format<Human>`,
`Format<Developer>`, and `std::error::Error`. `LlvmVersion` has public
`major`, `minor`, and `patch` fields and implements `Copy`, `Clone`,
`PartialEq`, `Eq`, `Format<Human>`, and `Format<Developer>`.
`ContextOptions` has public `discard_value_names` and `capture_diagnostics`
fields and implements `Copy`, `Clone`, `PartialEq`, and `Eq`. `Context`
implements `Drop`. `DiagnosticSeverity` implements `Copy`, `Clone`,
`PartialEq`, `Eq`, `Format<Human>`, and `Format<Developer>`; `Diagnostic`
implements `Format<Human>` and `Format<Developer>`. `Type<'ctx>` is a `Copy`
and `Clone` borrowed handle tied to its context region. `Module<'ctx>` owns its
LLVM module, borrows its context, and implements `Drop`. `Function<'m, 'ctx>`,
`Parameter<'m, 'ctx>`, and `BasicBlock<'m, 'ctx>` are `Copy` and `Clone`
borrowed handles tied to their module and context regions. `IntValue<'m, 'ctx>`,
`FunctionValue<'m, 'ctx>`, `InstructionValue<'m, 'ctx>`, `Value<'m, 'ctx>`,
`GlobalVariable<'m, 'ctx>`, `GlobalAlias<'m, 'ctx>`,
`GlobalIFunc<'m, 'ctx>`, and `Comdat<'m, 'ctx>` are `Copy` and `Clone`
borrowed handles tied to their module and context regions. `Target` is a `Copy`
and `Clone` borrowed handle over LLVM's process-global registry. `TargetData`
owns one LLVM data layout independently of every context and module and
implements `Drop`. `TargetMachineOptions` and `TargetMachine` own their LLVM
allocations independently of every context and module and implement `Drop`.
`MemoryBuffer` owns one LLVM memory buffer independently of
every context and implements `Drop`. Property enums, the codegen enums, and
`ByteOrder` are `Copy` values with `PartialEq` and `Eq`.
`Builder<'m, 'ctx>` owns its LLVM builder, borrows the module, and implements
`Drop`.

All version-specific FFI declarations are gated by the default package feature
`llvm_23_1`.

## Error model

All fallible operations return `Result<T, Error>`. `Error` stores an
`ErrorKind` and an `Option<String>` diagnostic message owned by Seal. The
message is copied from any LLVM diagnostic text, so an `Error` never borrows
from LLVM after creation.

- `Error::new(kind)` creates an error without a message.
- `Error::with_message(kind, message)` copies the message; if the copy cannot
  be allocated, the result is `AllocationFailed` with no message.
- `Error::kind()` returns the stable kind, `Error::message()` returns
  `Option<*str>` borrowed from the error, and `Error::is(kind)` tests the kind.
- `Format<Human>` prints `Kind` or `Kind: message`; `Format<Developer>` prints
  the structured `Error { kind: ..., message: ... }` form.
- `ErrorKind::name()` returns the stable developer-facing kind name.

C string conversions reject an interior NUL with `NulInString` and the message
`interior zero byte at position N`. Invalid UTF-8 from C returns `InvalidUtf8`
with the message `invalid UTF-8 at byte N`. A null C string or null LLVM error
reference returns `NullHandle`. An LLVM error reference becomes `LlvmMessage`
with its copied message; a target lookup failure becomes `InvalidArgument`
with the copied LLVM message when one is present. Memory-buffer and file
failures become `IoFailed` with the operation, path, OS message, and raw OS
code when available; invalid paths and buffer names use `InvalidArgument`, and
interior NUL bytes use `NulInString`. Invalid IR or bitcode returns
`InvalidArgument` with copied parse diagnostics; module link failures return
`LinkFailed` with the captured LLVM diagnostic. Emission rejects an unknown
file type with `InvalidArgument`, an unconfigured module or a triple/data
layout mismatch and LLVM emitter failures with `EmitFailed` and an explicit
message (or `target machine emission failed` when LLVM provides none), and an
invalid module returns `VerifyFailed` before the emitter is called.

Caller mistakes never become undefined behavior, LLVM assertions, or silent
fallbacks. Public methods in this foundation return errors for invalid input
and do not panic on caller-recoverable failures. Target-machine validation
reports empty, unknown, or mismatched triples, missing target-machine support,
unknown codegen codes, empty attribute names, and stale function handles as
`InvalidArgument` with explicit messages; NUL bytes use `NulInString`.

## Memory rules

LLVM allocations and Seal allocations are separate contracts:

- Seal strings cross into C only through a `CString` built by
  `CString::try_new`; Seal memory is never freed by C.
- LLVM-owned C messages are wrapped in an internal `OwnedMessage` immediately
  on receipt, so the matching disposer (`LLVMDisposeMessage` or
  `LLVMDisposeErrorMessage`) runs exactly once on success and on every error
  path.
- `LLVMGetErrorMessage` consumes the LLVM error reference and returns an owned
  message that is copied before disposal.
- LLVM memory buffers are held by the private `RawMemoryBuffer` owner, which
  releases them with `LLVMDisposeMemoryBuffer` on drop. Public `MemoryBuffer`
  owns one raw buffer, returns either a borrowed byte view or a copied
  `Vec<u8>`, and disposes exactly once.
- Atomic file output writes a sibling `path.sllvm-tmp.N` with exclusive
  creation, syncs it, closes it, renames it over the destination, and removes
  it on failure while preserving the previous destination. Bitcode is always
  generated into a memory buffer and copied before atomic output; the
  path-based LLVM writer is not used.
- A scoped diagnostic capture saves the context handler and payload, installs
  an internal sink, and restores both on finish or drop without disturbing
  buffered diagnostics. IR/bitcode parsing and module linking use this capture,
  so caller diagnostics never receive parser or linker messages.
- Module parsing uses non-consuming memory buffers and disposes parse messages
  on every path. Linking consumes the source module on every outcome because
  LLVM destroys it; the destination bumps all handle epochs.
- Block deletion scans live module constants, instructions, debug records, and
  metadata for block-address references; scanner allocation failures fail
  closed with `AllocationFailed` instead of deleting a possibly referenced
  block.
- Allocation failures in Seal conversions are mapped to `AllocationFailed`.
- Empty C strings and empty memory buffers are valid; interior NUL bytes are
  rejected before reaching LLVM.

## Context and diagnostics

`Context` owns one `LLVMContextRef` and disposes it exactly once with
`LLVMContextDispose` in `Drop`. The public wrapper holds the raw handle and an
owned diagnostic sink in private fields; no FFI type appears in a public field,
signature, or alias.

- `Context::new()` uses default `ContextOptions`.
- `Context::with_options(options)` applies `discard_value_names` and
  `capture_diagnostics` at creation. If the sink was allocated but context
  creation fails, the sink is dropped before the error is returned.
- `set_discard_value_names` and `should_discard_value_names` set and query the
  per-context flag. The setting is isolated between contexts.
- `enable_diagnostics` installs a C callback whose `void *` payload points to
  the heap-owned `DiagnosticSink`. `disable_diagnostics` clears the handler and
  restores LLVM's default handler; buffered diagnostics stay until taken or
  cleared.
- The callback copies each description with the LLVM disposer and appends it
  to the sink. It never panics across the C boundary: allocation failures
  increment the discarded counter, and invalid UTF-8 is recorded explicitly as
  the conversion error text.
- `take_diagnostics` returns a `Vec<Diagnostic>` in capture order or
  `AllocationFailed` when the result vector cannot be allocated, leaving the
  buffer intact. `clear_diagnostics` drops the buffered entries.
- `Drop` removes the callback before disposing the context and before the sink
  allocation is released.

The sink pointer stays stable because it is a separate heap allocation; a
context value can move without invalidating an installed callback payload.
Diagnostics are opt-in, so a default context keeps LLVM's normal handler.
The internal `DiagnosticCapture` helper saves the current handler and payload,
installs a temporary sink, and restores both in `finish` or `Drop`; it is used
by module parsing and linking and by internal tests.

## Memory buffers and file output

`MemoryBuffer` is independent of every LLVM context. `from_bytes` copies the
input into an LLVM buffer, `from_file` reads a complete file, `bytes` borrows
a view for the buffer borrow, `to_vec` copies all bytes, and `len`/`is_empty`
report the size. Empty names and paths return `InvalidArgument`; interior NUL
bytes return `NulInString`; file-open failures return `IoFailed`; allocation
failures return `AllocationFailed`.

`io::write_file_atomic(path, bytes)` writes a sibling temporary file with
exclusive creation over a bounded search of `path.sllvm-tmp.0` through
`path.sllvm-tmp.1023`, writes all bytes, calls `sync_all`, closes it, and renames
it over `path`. Any failure removes the temporary and returns `IoFailed` with
failed cleanup details when cleanup also fails. Parent directories are never
created. Module IR output prints and writes atomically; bitcode output uses
`LLVMWriteBitcodeToMemoryBuffer` and then copies into the atomic writer. These
output methods never verify the module implicitly.

Module input uses `LLVMParseIRInContext2` and `LLVMParseBitcodeInContext2`
without consuming the buffer. IR text rejects interior NUL bytes; arbitrary
bitcode bytes are accepted. Parsed modules borrow the supplied context, use
the memory buffer name as the starting identifier, preserve `source_filename`,
and capture parser diagnostics without touching caller diagnostics. Cloning
uses `LLVMCloneModule` with fresh epoch state. Linking uses `LLVMLinkModules2`,
validates matching contexts, consumes the source by value, returns `LinkFailed`
with captured diagnostics, and bumps every destination epoch; failed links are
not transactional. Module inline assembly uses
`LLVMGetModuleInlineAsm`/`LLVMSetModuleInlineAsm2`/`LLVMAppendModuleInlineAsm`,
rejects interior NUL bytes, clears on empty set, and treats empty append as a
no-op.

## Types

`Type<'ctx>` is a `Copy` borrowed handle whose region ties it to the owning
`Context`; LLVM owns and deduplicates the type for the context lifetime.
`context()` returns the owner, `is_same(other)` compares LLVM type identity,
`print_to_string()` returns the LLVM spelling as an owned `String`, and
`kind()` returns `TypeKind`. `TypeKind` mirrors `LLVMTypeKind`, is `Copy`,
`Clone`, `PartialEq`, and `Eq`, and preserves unrecognized values in
`Unknown(u32)`.

Constructors live on `Context` and return `Result<Type<'ctx>, Error>`:
`void_type`, `int1_type`, `int8_type`, `int16_type`, `int32_type`,
`int64_type`, `int128_type`, `int_type`, `byte_type`, `half_type`,
`bfloat_type`, `float_type`, `double_type`, `x86_fp80_type`, `fp128_type`,
`ppc_fp128_type`, `label_type`, `metadata_type`, `token_type`,
`x86_amx_type`, `pointer_type`, `pointer_type_with_address_space`,
`function_type`, `struct_type`, `opaque_struct_type`, `array_type`,
`vector_type`, `scalable_vector_type`, and `target_ext_type`;
`Context::named_type(name)` looks up a registered named type. The
implementation is split into `types/scalars.sl`, `types/special.sl`,
`types/compound.sl`, `types/structs.sl`, `types/target_ext.sl`,
`types/kind.sl`, and `types/queries.sl`.

Classification predicates query the type kind or LLVM's sizedness without
failure. Detailed queries validate the type category first: integer and byte
bit widths, pointer address space, array and vector element type, array and
vector length, function return type, parameter count, parameter types, and
vararg flag, struct name, field count, field types, indexed field type and
packed/opaque/literal flags, and target-extension name, type parameters, and
integer parameters. Wrong categories return `ErrorKind::InvalidArgument` with
the documented `type is not ... type` message before LLVM is called.

Public validation runs before LLVM calls: integer and byte widths must be in
`1..=8388608`; function return and parameter types, struct fields, array
elements, and vector elements are checked against LLVM's kind and sizedness
rules; vector counts must be non-zero; opaque struct names reject interior
NUL bytes. Identified struct bodies reject literal structs, invalid or
foreign fields, direct or indirect recursion through contained types, and
packed-to-unpacked transitions before calling `LLVMStructSetBody`. Target
extension construction enforces the exact LLVM parameter counts for
`aarch64.svcount`, `riscv.vector.tuple`, `amdgcn.named.barrier`, and
`amdgpu.stridemark` before calling `LLVMTargetExtTypeInContext`. Types passed
from another context return `ErrorKind::WrongOwner` with
`type belongs to a different LLVM context`. Invalid input returns
`ErrorKind::InvalidArgument` or `ErrorKind::NulInString` with the documented
message instead of reaching an LLVM assertion.

## Modules

`Module<'ctx>` owns one `LLVMModuleRef` and disposes it exactly once with
`LLVMDisposeModule` in `Drop`. The public wrapper holds the context reference
and the private raw handle; no FFI type appears in a public field, signature,
or alias. `Module::new(&context, name)` creates a module whose identifier and
source filename both start as `name` (LLVM's constructor behavior).

- `context()` returns the owning context.
- `identifier`/`set_identifier`, `source_filename`/`set_source_filename`,
  `target_triple`/`set_target_triple`, and `data_layout`/`set_data_layout`
  read and write the module metadata. Getters return owned `String` copies;
  setters require a mutable module and reject interior NUL bytes.
- Identifier and source filename getters use LLVM's length out-parameter and
  copy the exact byte range; invalid UTF-8 becomes `InvalidUtf8`.
- `set_data_layout` validates through LLVM's IR parser in an isolated temporary
  context before calling `LLVMSetDataLayout`, because the C setter aborts the
  process on malformed layouts. Quotes, backslashes, and non-printable ASCII
  are rejected before parsing. Parse failures return `InvalidArgument` with
  LLVM's copied error and leave the previous layout unchanged.
- The temporary context, temporary module, memory buffer, and error message
  are released on success and on every error path.
- `verify()` runs `LLVMVerifyModule` with `LLVMReturnStatusAction` and returns
  `Ok(())` or `VerifyFailed` with LLVM's copied message. It does not mutate the
  module. `print_to_string()` copies the owned string returned by
  `LLVMPrintModuleToString` and disposes the LLVM allocation on every path.
- `write_ir_to_file` prints IR and writes it atomically;
  `write_bitcode_to_memory_buffer` returns an owned independent buffer; and
  `write_bitcode_to_file` copies bitcode into `io::write_file_atomic`. None of
  these methods verifies the module implicitly.
- `parse_ir`, `parse_ir_file`, and `parse_ir_buffer` parse IR text;
  `parse_bitcode`, `parse_bitcode_file`, and `parse_bitcode_buffer` parse
  bitcode. Buffers are borrowed for the call only and never consumed; invalid
  input returns `InvalidArgument` with copied diagnostics and file errors return
  `IoFailed`. Caller diagnostics stay unchanged through scoped capture.
- `clone()` creates an independent module in the same context with fresh epoch
  state. `link_from(source)` consumes the source by value, rejects foreign
  contexts with `WrongOwner`, returns `LinkFailed` with captured diagnostics on
  conflicts, and advances all destination epochs before returning; failed links
  are not transactional and callers must reload handles and verify.
- `inline_asm`, `set_inline_asm`, and `append_inline_asm` access module-level
  inline assembly. Interior NUL bytes return `NulInString`; empty set clears,
  and empty append is a no-op. LLVM may normalize non-empty text with newlines.

The context reference in `Module<'ctx>` prevents dropping or mutably borrowing
the context while a module is live. After the module is dropped, the context is
usable again.

## Functions, parameters, and basic blocks

`Function<'m, 'ctx>` and `Parameter<'m, 'ctx>` are owned by LLVM inside the
module and are borrowed handles, not disposers. `BasicBlock<'m, 'ctx>` is owned
inside its function. They are `Copy` and `Clone`, tied to the module region,
and have no `Drop`. Dropping the module while one is live is a compile error.
All mutating handle methods take shared module/function borrows, so handles can
coexist; module metadata setters remain `*mut Module` and conflict with live
handles by design.

- `module.add_function(name, function_type)` validates context ownership
  (`WrongOwner`), function-type kind (`InvalidArgument`, `type is not a
  function type`), and NUL bytes (`NulInString`) before calling LLVM. An empty
  name creates an unnamed function that `named_function` cannot find; numeric
  suffixes make duplicate names unique.
- `function_count`, `function_at`, and `named_function` expose module-order and
  exact-name lookup. `function_at` returns `Option`; `named_function` returns
  `Result<Option<...>>` to report NUL names.
- `Function::function_type` and `Parameter::param_type` return `Type<'ctx>` in
  the same context. `Function::verify` calls `LLVMVerifyFunction` with
  `LLVMReturnStatusAction`; on failure it obtains the copied message from
  `LLVMVerifyModule` without invoking the context diagnostic handler. Both
  calls leave the function, module, handler, payload, and buffered diagnostics
  unchanged. `Function::param` checks bounds and returns `InvalidArgument`
  with `parameter index N is out of bounds` before calling LLVM.
- `Function::append_basic_block` creates blocks; the first block turns a
  declaration into a definition and becomes `entry_block()`. `basic_block_count`,
  `entry_block`, `last_basic_block`, `basic_block_at`, and `named_basic_block`
  cover traversal and exact-name lookup. Names accept Unicode and empty strings;
  interior NUL bytes are rejected without changing state.
- `insert_basic_block_before`, `insert_basic_block_after`,
  `move_basic_block_before`, and `move_basic_block_after` validate same-function
  and same-module membership before LLVM. `BasicBlock` queries expose `function`,
  neighbors, terminator, instruction count/first/last/at iteration, and
  predecessor count/at by walking live terminator successors.
- `delete_basic_block` is atomic: it rejects blocks with external block or
  instruction uses (`basic block is still used`) and blocks referenced by any
  block-address constant (`basic block has a block address`) before LLVM frees
  them. The block-address check consults the module pin state and scans live
  module values, instructions, debug records, and metadata, so constants
  imported through parsing, cloning, or linking are covered. Deleting the sole
  block leaves a declaration.
- `Function`, `Parameter`, and `BasicBlock` compare identity with `is_same`;
  names are read as owned `String` copies through the exact-length FFI helper.
  Function properties cover linkage, visibility, DLL storage, unnamed address,
  alignment, section, calling convention, GC name, personality, and comdat with
  typed enums and validated values.
- No public signature exposes a raw pointer, C handle, or `unsafe`.

The `Function` and `Parameter` structs keep their raw handle, module owner, and
context reference private; `BasicBlock` keeps its raw handle and module owner
private. The private `ffi/functions.sl`, `ffi/function_properties.sl`, and
`ffi/blocks.sl` layers validate null handles, owner context, value kinds,
terminators, and NUL bytes and release nothing because LLVM owns these entities.

## Enums, globals, and deletion epochs

`Module` owns global variables, aliases, IFuncs, comdats, and its private
epoch/pin state. `GlobalVariable`, `GlobalAlias`, and `GlobalIFunc` are borrowed
`Copy` handles; `Comdat` is a borrowed handle shared by functions and global
variables. Creation validates value-type categories, context ownership, alias
pointer target and address space, IFunc resolver function and return pointer,
and NUL names. Module lookup and iteration provide `named_*`, `*_count`, and
`*_at` for each category, and `Module::comdat` looks up or inserts by name.

Global variables expose properties, constant/thread-local/externally-initialized
flags, initializer get/set/clear, comdat attach/query/clear, and validated
deletion. `set_initializer` validates context, module, constancy, and exact type
before LLVM. Aliases expose target get/set and common properties; LLVM 23.1 has
no alias deletion API, so none is exposed. IFuncs expose resolver get/set and
validated deletion. Deletion rejects used globals and IFuncs with
`global variable is still used` or `global ifunc is still used` because LLVM
would abort on a used delete.

The private `ffi/epochs.sl` state keeps monotone `global_epoch`,
`block_epoch`, and `instruction_epoch` counters plus a list of block-address
pins. Every public handle captures its category epoch or block pin at creation;
operations check the epoch before dereferencing LLVM. Deleting a global or IFunc
bumps the global epoch and invalidates all global-value handles conservatively;
deleting a block bumps block and instruction epochs and invalidates all block,
instruction, and builder-position handles. Block-address constants created
through `Function::block_address` pin their block because LLVM does not record
them in the block use list; deletion also scans module values, instructions,
debug records, and metadata for block-address constants imported by parsing,
cloning, or linking. `Module` frees the state and pin list exactly once in
`Drop`.

The universal `Value<'m, 'ctx>` handle wraps any module value and records its
epoch scope (`NONE`, `GLOBAL`, `BLOCK`, or `INSTRUCTION`). It exposes kind,
type, name/set_name, constant check, printing, identity, and conversions to
`IntValue`, `FunctionValue`, `InstructionValue`, global handles, or
`BlockAddressValue`; `Module::value_of_constant` checks context ownership.
Stale values return `value is no longer valid` (or the more specific global,
block, or instruction message from typed handles) before LLVM.

## Builder and typed values

`Builder<'m, 'ctx>` owns its LLVM builder and disposes it once on drop. Its
module borrow keeps the module alive and blocks mutable module metadata changes
while the builder is live. Build methods borrow the builder shared with an
independent receiver region so returned handles stay tied to the module region,
not to the builder borrow; position changes do not retire previously built
values. Position methods use a mutable builder borrow.

- Positions validate module identity, block/instruction epochs, and terminator
  state before LLVM: `position_at_end` rejects terminated or stale blocks,
  `position_before` inserts before a current instruction, and failed requests
  preserve the previous position. `insertion_block()` returns a stale-position
  error (`builder insertion position is no longer valid`) instead of returning
  a dangling block; `clear_insertion_point()` resets the position safely.
- `int_constant` validates the integer type and context ownership. Integer
  arithmetic validates both operands belong to the builder's module and have
  the same type. All name arguments reject interior NUL bytes before C
  conversion.
- Calls validate module ownership for the callee and arguments, fixed/vararg
  argument count and fixed parameter types, and the empty-name rule for
  void-returning callees. Terminators validate return type compatibility,
  `i1` conditions, current same-function branch destinations, and reject stale
  block handles before LLVM.
- `IntValue`, `FunctionValue`, and `InstructionValue` are `Copy` borrowed
  handles tied to the module. `set_name` rejects integer constants and
  non-empty names on void instructions before calling LLVM; `raw_set_value_name`
  additionally checks the LLVM value kind for every caller. `PointerValue`,
  `StructValue`, `ArrayValue`, and `VectorValue` add pointer and aggregate
  typed views across `Parameter`, `InstructionValue`, and `Value`, with the
  same instruction-epoch staleness checks.
- Memory, GEP, atomic, memory-intrinsic, aggregate/vector, and value-based
  call builders validate types, ownership, option orderings, alignments,
  sync-scope pairing, GEP index shapes, struct indices, PHI incoming entries,
  and control-flow destinations before LLVM. `Context::sync_scope_id` maps
  system, single-thread, and target-specific sync-scope names to context-local
  ids. `InstructionValue` exposes inspection, PHI editing, tail-call kinds,
  RAUW, and guarded erasure with epoch invalidation.

The private `ffi/builder.sl`, `ffi/values.sl`, and `ffi/functions.sl` layers
validate handles, contexts, and value kinds before LLVM and release nothing
except the owned builder. See [builder.md](builder.md) and
[values.md](values.md).

## Constants and metadata

Constants are context-owned `Copy` handles through `ConstantValue`; inline
assembly is context-owned through `InlineAsmValue`; block addresses are
module-owned through `BlockAddressValue`; metadata strings, nodes, and
metadata-as-values use `Metadata` and `MetadataValue`. `MetadataKind`
classifies metadata, `NamedMetadata` is a module-owned borrowed handle, and
`ModuleFlag` reports copied module flag entries. Module flags, named metadata,
and instruction/function/global/value metadata attachments are validated before
LLVM. The FFI wrappers validate context ownership, type categories, literal
grammar, vector shapes, cast rules, GEP index traversal, metadata kinds, MDNode
requirements, and metadata ownership before calling LLVM. Debug builders,
scopes, debug types, module debug state, variables, locations, records, and
subprogram attachment are validated for kind, scope, context, and module
ownership before calling LLVM. See
[constants.md](constants.md), [metadata.md](metadata.md), and
[debug.md](debug.md).

## LLVM version, linking, and target initialization

The supported baseline is LLVM 23.1 (`SUPPORTED_LLVM_MAJOR = 23`,
`SUPPORTED_LLVM_MINOR = 1`). `llvm_version()` calls `LLVMGetVersion` at call
time and reports the loaded library version; it is not a compile-time
constant. `is_supported_version` accepts the baseline major and minor with any
patch number. `require_supported_version` returns
`ErrorKind::UnsupportedVersion` otherwise, with the message
`unsupported LLVM version X.Y.Z; sllvm requires 23.1`.

The default feature `llvm_23_1` selects the version-specific FFI declarations
in the private `ffi` modules. The native library is requested with
`link "LLVM"` inside the private `extern "c"` block. The consumer integration
tests in `tests/foundation.sl` compile, link, and run with the host `libLLVM`
and with no extra linker flags; they also verify that the linked runtime
version matches the baseline.

`targets::initialize()` (re-exported as `initialize_targets()`) validates the
runtime version and then calls LLVM's idempotent target initializers for every
backend built into the linked `libLLVM`: target info, target, target MC, asm
printer, and asm parser where the backend provides one. It is safe to call
more than once. Initialization changes process-global LLVM state and is
documented as single-thread-confined; sllvm keeps no mutable global state of
its own.

`targets::initialize_native()` (re-exported as `initialize_native_targets()`)
runs the same checks and initializer set, then resolves LLVM's default host
triple and confirms that the host target reports target-machine and asm-backend
support. A version mismatch returns `UnsupportedVersion`; an unresolvable host
triple or missing host backend returns `InvalidArgument` with a message.

Every public target, triple, host, `TargetData`, and `TargetMachine` entry
point calls the version check and full initialization internally.
`Target` enumerates and looks up registry entries by name, triple, or host and
copies name/description strings before return; `Target::all` maps allocation
failure to `AllocationFailed`. `host_triple`, `normalize_triple` (which
normalizes the empty string to `unknown`), `host_cpu_name`, and
`host_cpu_features` return owned strings copied from LLVM messages, disposed on
every path. `TargetData` validates layout strings through the same parser as
`Module::set_data_layout`, snapshots modules through
`LLVMCopyStringRepOfTargetData` plus `LLVMCreateTargetData`, and disposes its
layout exactly once. Its queries validate fixed-size types, struct categories,
index/offset bounds, and global-variable liveness before LLVM. `ByteOrder`
mirrors `LLVMByteOrdering` with `BigEndian`, `LittleEndian`, and
`Unknown(u32)`.

`TargetMachineOptions` owns LLVM target-machine options and exposes typed
setters for CPU, features, ABI, optimization level, relocation mode, and code
model; unknown enum codes and interior NUL bytes are rejected before LLVM.
`TargetMachine::new` validates a non-empty NUL-free triple, resolves the
triple through the registry, requires the same registry target and
target-machine support, and uses `LLVMCreateTargetMachineWithOptions` with a
typed null-result error. `TargetMachine` exposes `target`, `triple`, `cpu`,
`features`, and an owned `data_layout`; `configure_module` writes the triple
and canonical layout and restores the previous triple if the layout write
fails. Boolean codegen toggles are null-safe and infallible; the global ISel
abort-mode setter rejects unknown codes. `Function::add_target_dependent_attr`
validates the function epoch, a non-empty name, and NUL-free name/value before
calling LLVM. `LLVMAddAnalysisPasses` is intentionally omitted because it
requires the excluded legacy pass manager; Phase 7 uses `LLVMRunPasses`.

Emission validates `CodeGenFileType`, requires a module configured with the
machine's normalized triple and canonical data layout, verifies the module,
and emits through `LLVMTargetMachineEmitToMemoryBuffer` only. Success takes
ownership of LLVM's returned buffer without a copy; failure disposes any
returned buffer and copies or synthesizes `EmitFailed` messages. File methods
write the emitted bytes through `write_file_atomic`, preserving the destination
on every failure. After any LLVM emission call, all module handle epochs advance
conservatively because codegen can mutate IR and replace the module layout;
stale handles are rejected with typed errors. `LLVMTargetMachineEmitToFile` is
not declared.

`PassBuilderOptions` owns its LLVM options allocation and the copied AA pipeline
buffer, because LLVM retains that pointer without copying. Setters validate the
handle, non-empty NUL-free AA text, and the 32-bit signed inliner threshold
before calling LLVM. `PassPipelinePreset` exposes the exact standard New Pass
Manager preset strings. `run_passes` validates non-empty pipeline text, rejects
combined pipelines containing the LLVM 23 removed `default<Os>` or
`default<Oz>` tokens before LLVM, verifies the module before calling LLVM,
attaches `optsize` or `minsize` for the exact size presets, runs
`LLVMRunPasses`, consumes and disposes any error reference into
`PassPipelineFailed`, bumps all module handle epochs conservatively on success
and failure, and post-verifies the module when `set_verify_each(true)` is
active. `run_passes_on_function` rejects module presets and runs function
pipelines through `LLVMRunPassesOnFunction` with the same validation, epoch,
and post-verification rules.

See [targets.md](targets.md) for the complete 6a surface,
[target_machine.md](target_machine.md) for the 6b surface,
[codegen.md](codegen.md) for the complete 6c emission surface, and
[passes.md](passes.md) for the complete Phase 7 pass-pipeline surface.

## Safety model

- Public signatures, fields, and type aliases contain no raw pointers, C
  scalar types, opaque LLVM handles, or `unsafe`.
- The public API snapshot exposes `root`, `error`, `support`, `targets`,
  `target_machine`, `passes`, `context`, `types`, `modules`, `functions`,
  `blocks`, `values`, `builder`, `metadata`, `enums`, `globals`, `attributes`,
  and `io`; `ffi` is present in metadata as unexposed and has no public items.
- `LlvmVersion` is a `Copy` value type; `Error` owns its message copy.
- LLVM-owned messages and memory buffers are owned and disposed by private
  wrappers, never by callers.
- `Context` owns its LLVM handle and its diagnostic sink. Dropping it clears
  the diagnostic callback, disposes the context once, and releases the sink.
- Null handles are rejected before dereference, NUL bytes are rejected before
  C conversion, and invalid UTF-8 is converted into a typed error.
- `Type<'ctx>` is a borrowed `Copy` handle tied to its context region; every
  constructor checks context ownership before calling LLVM. Identified struct
  body updates validate kind, ownership, field validity, recursion, and packed
  transitions before LLVM; target extension construction validates recognized
  parameter-count rules before LLVM.
- `Module<'ctx>` is an owning wrapper with `Drop`; its context borrow prevents
  use after the context is dropped, and its FFI layer validates data layouts
  before calling LLVM's fatal C setter.
- `Function<'m, 'ctx>`, `Parameter<'m, 'ctx>`, and `BasicBlock<'m, 'ctx>` are
  borrowed handles tied to the module region; the module owns their LLVM
  storage and the FFI layer rejects null handles, foreign context types, and
  NUL names before calling LLVM.
- `IntValue<'m, 'ctx>`, `FunctionValue<'m, 'ctx>`, `InstructionValue<'m, 'ctx>`,
  `Value<'m, 'ctx>`, global handles, `BasicBlock`, and `Builder` positions
  validate deletion epochs before dereferencing LLVM; stale handles and stale
  positions return typed `InvalidArgument` errors. Global type categories, alias
  targets, IFunc resolvers, deletion preconditions, and block-address pins are
  checked before LLVM can reach an assertion.
- `Target` is a borrowed `Copy` handle over LLVM's process-global registry and
  never disposes the entry. `TargetData` owns its layout, validates layout
  strings, struct categories, fixed-size types, and index/offset bounds before
  LLVM, and disposes its allocation exactly once. `host_triple`,
  `normalize_triple`, `host_cpu_name`, `host_cpu_features`, target names and
  descriptions, and layout strings copy LLVM-owned text and dispose it on every
  path; invalid UTF-8 and interior NUL bytes return typed errors.
- `TargetMachineOptions` and `TargetMachine` own their LLVM allocations and
  dispose them exactly once. Option setters, machine creation, getters,
  `configure_module`, and abort-mode setting validate handles, strings, enum
  codes, target/triple compatibility, and target-machine support before LLVM;
  `configure_module` restores the previous module triple if the layout write
  fails, and toggles ignore null handles defensively.
- `Function::add_target_dependent_attr` validates the module global-value epoch,
  non-empty attribute names, and interior NUL bytes before calling LLVM.
- `PassBuilderOptions` owns its LLVM allocation and the copied AA pipeline
  buffer, replacing it only after validation; option setters validate handles,
  NUL-free text, and the inliner threshold range before LLVM. Both runners
  validate pipeline text, function handles, and module IR before LLVM, consume
  every returned LLVM error reference, and bump all module handle epochs after
  every LLVM pass call, on success and on failure; stale handles return typed
  errors.
- `Builder<'m, 'ctx>` owns and drops its LLVM builder; its module borrow
  prevents dropping or mutably borrowing the module while it is live. All
  builder operations validate positions, ownership, operand and branch types,
  flags, casts, terminator rules, and naming preconditions before calling
  LLVM. `Attribute<'ctx>` is a borrowed `Copy` handle tied to its context;
  attribute CRUD validates context ownership, location applicability, parameter
  and argument bounds, and call-site opcodes before calling LLVM.
- Future LLVM wrappers will preserve these rules: owning wrappers use `Drop`,
  borrowed handles are `Copy`, and Seal regions prevent use after the owner is
  dropped.

## Release hardening (Phase 8)

The Phase 8 hardening pass extends epoch validation beyond module, block, and
instruction handles to `Function`, `Parameter`, `FunctionValue`, `Comdat`,
`NamedMetadata`, and `BlockAddressValue`. Every fallible method in those
families validates its handle before LLVM and returns `ErrorKind::InvalidArgument`
with a family-specific `... is no longer valid` message; cross-owner use
returns `ErrorKind::WrongOwner`. The stable infallible `Function` accessors
(`is_declaration`, `is_definition`, `param_count`, `basic_block_count`,
`entry_block`, `last_basic_block`, `basic_block_at`) keep their signatures and
share one documented panic invariant (`function is no longer valid`).

The private FFI layer is audited by `tools/ffi_audit.py` (also
`seal task ffi_audit`) against the installed LLVM 23.1 headers and libLLVM
exports. The audit reports 705 declarations with zero missing declarations,
zero type/arity mismatches, zero duplicates, zero unresolved symbols, and zero
unused declarations; two test-only helpers are exercised by unit tests. The
public API snapshot [`api/sllvm-api.json`](../api/sllvm-api.json) is generated by
`seal api --project . --json` and contains no raw pointers, `unsafe`, or public
items from the private FFI layer; the `ffi` module is marked unexposed.

`tests/hardening.sl` covers owner-lifecycle stress loops, empty modules and
repeated verification, huge widths and zero lengths, long Unicode names,
retargeting and malformed buffers, and stale-handle families with typed errors.
`tests/jit.sl` covers safe LLJIT construction, Seal module handoff, every typed
signature, duplicate and unresolved symbols, signature mismatches, invalid
input, bitcode round trips, object linking, debug support, and repeated
lifecycle cleanup; its private FFI unit tests cover null handles and error
classification. `tests/examples_acceptance.sl` builds and runs all seven
standalone packages under `examples/` in release mode through
`seal run -p <package>` and checks exit status and stdout markers. Valgrind
Memcheck reports zero errors and zero definite/indirect leaks for every
hardening, JIT, unit-test JIT, and example acceptance test. CI
tasks in `seal.toml` (`ci`, `examples`, `ffi_audit`) make the release gate
reproducible; detailed behavior is documented in [safety.md](safety.md),
[errors.md](errors.md), [compatibility.md](compatibility.md), and
[examples.md](examples.md).

## JIT execution (Phase 9)

`sllvm::jit` wraps LLVM's in-process ORC/LLJIT engine as a safe owning API.
`Jit::new_host()` detects the host target and creates an LLJIT instance;
`Jit::new(machine)` consumes an existing `TargetMachine` through its private
raw-handle transfer. The engine exposes its target triple, data layout, global
symbol prefix, mangled names, and optional GDB JIT debug support.

Every add operation is validated and prepared before transfer:

- `add_ir`, `add_bitcode`, and `add_module` prepare a module in a fresh context
  owned by the engine, configure it with the JIT triple and data layout, verify
  it, and transfer it as a thread-safe module. `add_module` verifies the caller's
  module first and copies its IR, so the consumed source module's context stays
  valid and independent.
- `add_object` consumes a `MemoryBuffer` and links the object with LLVM's object
  layer; LLVM takes buffer ownership on every outcome.
- Known symbol definitions are collected before each add call and duplicates are
  rejected with `JitDuplicateSymbol` while leaving the engine unchanged; LLVM
  object-link diagnostics are classified as duplicates when applicable.

`lookup` validates non-empty, NUL-free names, resolves through the main
JITDylib, and returns a `JitSymbol` borrowed from the engine. The symbol carries
the recorded `JitSignature`; typed helpers check that signature and calling
convention before calling the typed FFI wrapper. The public API never exposes
raw addresses, raw function pointers, or `unsafe`. Dropping `Jit` disposes the
LLJIT instance once, releasing all JIT'd code, modules, contexts, and pending
unmaterialized modules. Typed errors use `JitFailed`, `JitLookupFailed`, and
`JitDuplicateSymbol`, plus `InvalidArgument` for validation and signature
mismatches. See [jit.md](jit.md) for the full guide.

## Concurrency

Seal has no threads or atomics in the current language version. sllvm keeps no
mutable global state and confines each context and module to one thread. Target
initialization is idempotent and documented. The contract will be revisited
with compile-time confinement when Seal adds threading support.

## Documentation policy

Every completed feature is documented in `docs/en/` and `docs/pt_br/` in the same
change, with identical structure and facts. Public items carry doc comments,
and examples are compiled or tested so documentation cannot drift from the
implementation.
