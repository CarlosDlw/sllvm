//! sllvm — a safe Seal wrapper for the LLVM C API.
//!
//! The public API is pure Seal: it uses regions, owning wrappers with `Drop`,
//! borrowed handles with `Copy`, and typed `Result` errors. LLVM opaque handles,
//! raw pointers, C strings, and `unsafe` blocks stay inside the private `ffi`
//! module and are never part of a public signature.
//!
//! This foundation provides:
//!
//! - [`Error`] and [`ErrorKind`] for every fallible operation;
//! - [`LlvmVersion`], [`llvm_version`], and [`require_supported_version`] for
//!   the LLVM 23.1 baseline;
//! - [`initialize_targets`] and [`initialize_native_targets`] for idempotent
//!   target-registry initialization, [`Target`] for borrowed registry entries,
//!   triple and host helpers in `targets`, [`TargetData`] for owned layout
//!   queries, and [`ByteOrder`] for data-layout byte ordering;
//! - [`TargetMachineOptions`] and [`TargetMachine`] for typed target-machine
//!   creation, identity and data-layout getters, module configuration, codegen
//!   toggles, target-dependent function attributes, and native object or
//!   assembly emission to memory buffers or atomic files, with
//!   [`CodeGenOptimizationLevel`], [`RelocationMode`], [`CodeModel`],
//!   [`GlobalISelAbortMode`], and [`CodeGenFileType`] for options, selection
//!   behavior, and output format;
//! - [`PassBuilderOptions`], [`PassPipelinePreset`], [`run_passes`], and
//!   [`run_passes_on_function`] for New Pass Manager options, standard
//!   optimization presets, validated module and function pipelines, and
//!   conservative handle-epoch invalidation after every pass run;
//! - [`Jit`], [`JitSymbol`], and [`JitSignature`] for owned LLJIT execution,
//!   verified module handoff, symbol lookup, signature-checked typed entry
//!   calls, object linking, and deterministic engine disposal;
//! - [`Context`], [`ContextOptions`], [`Diagnostic`], and
//!   [`DiagnosticSeverity`] for LLVM context ownership and diagnostic capture;
//! - [`Type`], [`TypeKind`], and context type constructors for integers,
//!   bytes, all LLVM floating formats, label/metadata/token/x86_amx, pointers,
//!   functions, literal and identified structs with named lookup and body
//!   updates, arrays, fixed and scalable vectors, and target extension types,
//!   plus classification, struct, and target-extension queries with typed
//!   errors for wrong type categories;
//! - [`Module`] for owning an LLVM module, querying its context, reading or
//!   writing its identifier, source filename, target triple, and data layout,
//!   verifying its IR, parsing IR and bitcode from text, bytes, files, and
//!   buffers, cloning and linking modules, editing module inline assembly, and
//!   printing, file-writing, or bitcode-writing its IR;
//! - [`Function`], [`Parameter`], and [`BasicBlock`] for declaring or defining
//!   functions, verifying functions, inspecting parameters, setting function
//!   properties, and creating, inserting, moving, deleting, and querying basic
//!   blocks;
//! - [`MemoryBuffer`] and [`write_file_atomic`] for owned byte buffers and
//!   atomic file output;
//! - [`IntValue`], [`FloatValue`], [`PointerValue`], [`StructValue`],
//!   [`ArrayValue`], [`VectorValue`], [`FunctionValue`], [`InstructionValue`],
//!   and [`Value`] for typed and generic module-owned value handles, plus
//!   instruction inspection, PHI editing, RAUW, erasure, and tail-call
//!   utilities;
//! - [`GlobalVariable`], [`GlobalAlias`], [`GlobalIFunc`], and [`Comdat`] for
//!   module globals, aliases, IFuncs, and comdats;
//! - [`Linkage`], [`Visibility`], [`DLLStorageClass`], [`UnnamedAddr`],
//!   [`CallingConv`], [`ThreadLocalMode`], [`ComdatSelectionKind`],
//!   [`IntPredicate`], [`RealPredicate`], [`AtomicOrdering`],
//!   [`AtomicRMWBinOp`], [`TailCallKind`], [`CodeGenOptimizationLevel`],
//!   [`RelocationMode`], [`CodeModel`], [`GlobalISelAbortMode`], and
//!   [`CodeGenFileType`] for global-value, function, comparison, atomic,
//!   tail-call, and codegen enums;
//! - [`ConstantValue`], [`ValueKind`], [`Opcode`], [`GEPNoWrapFlags`], and
//!   [`RealConstant`] for scalar, string, aggregate, data-array, vector,
//!   pointer-auth, size, and constant-expression constructors, queries, and
//!   printing;
//! - [`InlineAsmValue`], [`InlineAsmDialect`], and [`BlockAddressValue`] for
//!   inline assembly and block addresses;
//! - [`Metadata`], [`MetadataValue`], [`MetadataKind`], [`NamedMetadata`],
//!   and [`ModuleFlag`] for metadata strings, nodes, tuples, metadata-as-value
//!   handles, named metadata, module flags, and metadata attachments;
//! - [`ModuleFlagBehavior`] for module flag linking behaviors;
//! - [`DIBuilder`] for LLVM debug-information construction, [`DIFile`],
//!   [`DICompileUnit`], [`DISubprogram`], lexical scopes, namespaces, modules,
//!   imported entities, variables, expressions, locations, and subprogram
//!   attachment, with [`DWARFSourceLanguage`], [`DWARFEmissionKind`],
//!   [`ChecksumKind`], [`TypeEncoding`], [`DebugFlag`], and [`DebugFlags`]
//!   for compile-unit, checksum, type-encoding, and debug-flag values;
//! - [`Attribute`], [`AttributeKind`], [`AttributeLocation`], and
//!   [`EnumAttribute`] for context-owned enum and string attributes, the enum
//!   attribute catalog, and function, parameter, return, and call-site CRUD;
//! - [`Builder`] for constants, integer and floating-point arithmetic with
//!   flags, comparisons, casts, memory and atomic operations, GEP, memory
//!   intrinsics, aggregate and vector operations, direct/indirect calls,
//!   terminators, attributes, and insertion-point control; [`LoadOptions`],
//!   [`StoreOptions`], and [`AtomicCmpXchgOptions`] carry validated operation
//!   options.
//!
//! The package exposes the modules `error`, `support`, `targets`,
//! `target_machine`, `passes`, `jit`, `context`, `types`, `modules`,
//! `functions`, `blocks`, `values`, `attributes`, `builder`, `metadata`,
//! `debug`, `enums`, `globals`, and `io`, and re-exports their principal items
//! here.

public use context::Context;
public use context::ContextOptions;
public use context::Diagnostic;
public use context::DiagnosticSeverity;
public use types::Type;
public use types::TypeKind;
public use modules::Module;
public use io::MemoryBuffer;
public use io::write_file_atomic;
public use functions::Function;
public use functions::Parameter;
public use blocks::BasicBlock;
public use attributes::Attribute;
public use attributes::AttributeKind;
public use attributes::AttributeLocation;
public use attributes::EnumAttribute;
public use enums::AtomicOrdering;
public use enums::AtomicRMWBinOp;
public use enums::CallingConv;
public use enums::ComdatSelectionKind;
public use enums::ModuleFlagBehavior;
public use enums::DWARFSourceLanguage;
public use enums::DWARFEmissionKind;
public use enums::ChecksumKind;
public use enums::DebugFlag;
public use enums::DebugFlags;
public use enums::TypeEncoding;
public use enums::TailCallKind;
public use enums::DLLStorageClass;
public use enums::IntPredicate;
public use enums::Linkage;
public use enums::RealPredicate;
public use enums::ThreadLocalMode;
public use enums::UnnamedAddr;
public use enums::Visibility;
public use globals::Comdat;
public use globals::GlobalAlias;
public use globals::GlobalIFunc;
public use globals::GlobalVariable;
public use values::IntValue;
public use values::FloatValue;
public use values::PointerValue;
public use values::StructValue;
public use values::ArrayValue;
public use values::VectorValue;
public use values::FunctionValue;
public use values::InstructionValue;
public use values::Value;
public use values::ConstantValue;
public use values::ValueKind;
public use values::Opcode;
public use values::GEPNoWrapFlags;
public use values::RealConstant;
public use values::InlineAsmValue;
public use values::InlineAsmDialect;
public use values::BlockAddressValue;
public use metadata::Metadata;
public use metadata::MetadataKind;
public use metadata::MetadataValue;
public use metadata::NamedMetadata;
public use metadata::ModuleFlag;
public use debug::DIBuilder;
public use debug::DIScope;
public use debug::DIFile;
public use debug::DICompileUnit;
public use debug::DISubprogram;
public use debug::DILexicalBlock;
public use debug::DILexicalBlockFile;
public use debug::DINamespace;
public use debug::DIModule;
public use debug::DIImportedEntity;
public use debug::DILocalVariable;
public use debug::DIGlobalVariable;
public use debug::DIGlobalVariableExpression;
public use debug::DIExpression;
public use debug::DILocation;
public use debug::DILabel;
public use debug::DIType;
public use debug::DIBasicType;
public use debug::DISubroutineType;
public use debug::DIDerivedType;
public use debug::DICompositeType;
public use debug::DIStringType;
public use debug::DISubrange;
public use debug::DIEnumerator;
public use debug::DISubrangeType;
public use debug::DITypeArray;
public use debug::DEBUG_METADATA_VERSION;
public use debug::debug_metadata_version;
public use builder::Builder;
public use builder::FastMathFlags;
public use builder::IntegerArithmeticFlags;
public use builder::LoadOptions;
public use builder::StoreOptions;
public use builder::AtomicCmpXchgOptions;
public use error::Error;
public use error::ErrorKind;
public use support::LlvmVersion;
public use support::SUPPORTED_LLVM_MAJOR;
public use support::SUPPORTED_LLVM_MINOR;
public use support::is_supported_version;
public use support::llvm_version;
public use support::require_supported_version;
public use enums::ByteOrder;
public use enums::CodeGenFileType;
public use enums::CodeGenOptimizationLevel;
public use enums::CodeModel;
public use enums::GlobalISelAbortMode;
public use enums::RelocationMode;
public use target_machine::TargetMachine;
public use target_machine::TargetMachineOptions;
public use passes::PassBuilderOptions;
public use passes::PassPipelinePreset;
public use passes::run_passes;
public use passes::run_passes_on_function;
public use jit::Jit;
public use jit::JitSignature;
public use jit::JitSymbol;
public use targets::Target;
public use targets::TargetData;
public use targets::initialize as initialize_targets;
public use targets::initialize_native as initialize_native_targets;
