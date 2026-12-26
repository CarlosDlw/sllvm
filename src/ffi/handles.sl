//! Opaque LLVM handle types and C ABI spellings used by the private FFI layer.
//!
//! Each `extern type` names one C opaque structure. A typedef alias gives the
//! handle its C spelling, and the compiler prevents one handle type from being
//! passed as another. The built-in C scalar names (`c_int`, `c_uint`, `size_t`,
//! `c_char`, `c_void`) are used directly in prototypes; `LLVMBool` is the one
//! C typedef with a non-built-in spelling.

module ffi;

/// C `int` used by LLVM C functions that return a boolean status.
internal type LLVMBool = c_int;

/// C `struct LLVMOpaqueError *`, the owned error handle.
extern type LLVMOpaqueError;
internal type LLVMErrorRef = *raw mut LLVMOpaqueError;

/// C `struct LLVMOpaqueContext *`, the owned context handle.
extern type LLVMOpaqueContext;
internal type LLVMContextRef = *raw mut LLVMOpaqueContext;

/// C `struct LLVMOpaqueDiagnosticInfo *`, a borrowed diagnostic descriptor.
extern type LLVMOpaqueDiagnosticInfo;
internal type LLVMDiagnosticInfoRef = *raw mut LLVMOpaqueDiagnosticInfo;

/// C `struct LLVMOpaqueType *`, a context-owned LLVM type handle.
extern type LLVMOpaqueType;
internal type LLVMTypeRef = *raw mut LLVMOpaqueType;

/// C `struct LLVMOpaqueModule *`, the owned module handle.
extern type LLVMOpaqueModule;
internal type LLVMModuleRef = *raw mut LLVMOpaqueModule;

/// C `struct LLVMOpaqueValue *`, a module-owned value handle.
extern type LLVMOpaqueValue;
internal type LLVMValueRef = *raw mut LLVMOpaqueValue;

/// C `struct LLVMOpaqueOperandBundle *`, an owned operand-bundle handle.
extern type LLVMOpaqueOperandBundle;
internal type LLVMOperandBundleRef = *raw mut LLVMOpaqueOperandBundle;

/// C `struct LLVMOpaqueBasicBlock *`, a function-owned block handle.
extern type LLVMOpaqueBasicBlock;
internal type LLVMBasicBlockRef = *raw mut LLVMOpaqueBasicBlock;

/// C `struct LLVMOpaqueBuilder *`, the owned instruction-builder handle.
extern type LLVMOpaqueBuilder;
internal type LLVMBuilderRef = *raw mut LLVMOpaqueBuilder;

/// C `struct LLVMOpaqueAttributeRef *`, a context-owned attribute handle.
extern type LLVMOpaqueAttributeRef;
internal type LLVMAttributeRef = *raw mut LLVMOpaqueAttributeRef;

/// C `LLVMAttributeIndex`, an unsigned attribute-slot index.
internal type LLVMAttributeIndex = c_uint;

/// C `LLVMIntPredicate`, an enum whose values fit in 32 bits.
internal type LLVMIntPredicate = c_uint;

/// C `LLVMRealPredicate`, an enum whose values fit in 32 bits.
internal type LLVMRealPredicate = c_uint;

/// C `LLVMFastMathFlags`, an unsigned bit mask.
internal type LLVMFastMathFlags = c_uint;

/// C `struct LLVMOpaqueMetadata *`, a context-owned metadata handle.
extern type LLVMOpaqueMetadata;
internal type LLVMMetadataRef = *raw mut LLVMOpaqueMetadata;

/// C `struct LLVMOpaqueNamedMDNode *`, a module-owned named metadata handle.
extern type LLVMOpaqueNamedMDNode;
internal type LLVMNamedMDNodeRef = *raw mut LLVMOpaqueNamedMDNode;

/// C `struct LLVMOpaqueDIBuilder *`, the owned debug-info builder handle.
extern type LLVMOpaqueDIBuilder;
internal type LLVMDIBuilderRef = *raw mut LLVMOpaqueDIBuilder;

/// C `struct LLVMOpaqueDbgRecord *`, an instruction-owned debug record.
extern type LLVMOpaqueDbgRecord;
internal type LLVMDbgRecordRef = *raw mut LLVMOpaqueDbgRecord;

/// C `struct LLVMOpaqueValueMetadataEntry`, one copied value metadata entry.
extern type LLVMOpaqueValueMetadataEntry;
internal type LLVMValueMetadataEntryPtr = *raw mut LLVMOpaqueValueMetadataEntry;

/// C `struct LLVMOpaqueModuleFlagEntry`, one copied module flag entry.
extern type LLVMOpaqueModuleFlagEntry;
internal type LLVMModuleFlagEntryPtr = *raw mut LLVMOpaqueModuleFlagEntry;

/// C `LLVMMetadataKind`, an unsigned metadata-kind code.
internal type LLVMMetadataKind = c_uint;

/// C `LLVMDWARFSourceLanguage`, an enum whose values fit in 32 bits.
internal type LLVMDWARFSourceLanguage = c_uint;

/// C `LLVMDWARFEmissionKind`, an enum whose values fit in 32 bits.
internal type LLVMDWARFEmissionKind = c_uint;

/// C `LLVMChecksumKind`, an enum whose values fit in 32 bits.
internal type LLVMChecksumKind = c_uint;

/// C `LLVMDIFlags`, a debug-info flag bit mask carried as a C enum.
internal type LLVMDIFlags = c_uint;

/// C `LLVMDWARFTypeEncoding`, an unsigned DWARF base-type encoding.
internal type LLVMDWARFTypeEncoding = c_uint;

/// C `LLVMDbgRecordKind`, an enum whose values fit in 32 bits.
internal type LLVMDbgRecordKind = c_uint;

/// C `LLVMModuleFlagBehavior`, an enum whose values fit in 32 bits.
internal type LLVMModuleFlagBehavior = c_uint;

/// C `LLVMTypeKind`, an enum whose values fit in 32 bits.
internal type LLVMTypeKind = c_uint;

/// C `LLVMValueKind`, an enum whose values fit in 32 bits.
internal type LLVMValueKind = c_uint;

/// C `LLVMOpcode`, an enum whose values fit in 32 bits.
internal type LLVMOpcode = c_uint;

/// C `LLVMInlineAsmDialect`, an enum whose values fit in 32 bits.
internal type LLVMInlineAsmDialect = c_uint;

/// C `LLVMGEPNoWrapFlags`, an unsigned bit mask.
internal type LLVMGEPNoWrapFlags = c_uint;

/// C `LLVMAtomicOrdering`, an enum whose values fit in 32 bits.
internal type LLVMAtomicOrdering = c_uint;

/// C `LLVMAtomicRMWBinOp`, an enum whose values fit in 32 bits.
internal type LLVMAtomicRMWBinOp = c_uint;

/// C `LLVMTailCallKind`, an enum whose values fit in 32 bits.
internal type LLVMTailCallKind = c_uint;

/// C `LLVMVerifierFailureAction`, an enum whose values fit in 32 bits.
internal type LLVMVerifierFailureAction = c_uint;

/// C `void (*)(LLVMDiagnosticInfoRef, void *)`, the context diagnostic handler.
internal type LLVMDiagnosticHandler = *raw extern "c" func(
  LLVMDiagnosticInfoRef,
  *raw mut c_void,
) -> ();

/// C `LLVMDiagnosticSeverity`, an enum whose values fit in 32 bits.
internal type LLVMDiagnosticSeverity = c_uint;

/// C `struct LLVMOpaqueMemoryBuffer *`, the owned memory-buffer handle.
extern type LLVMOpaqueMemoryBuffer;
internal type LLVMMemoryBufferRef = *raw mut LLVMOpaqueMemoryBuffer;

/// C `struct LLVMTarget *`, a borrowed target descriptor.
extern type LLVMOpaqueTarget;
internal type LLVMTargetRef = *raw mut LLVMOpaqueTarget;

/// C `struct LLVMOpaqueTargetData *`, an owned data-layout handle.
extern type LLVMOpaqueTargetData;
internal type LLVMTargetDataRef = *raw mut LLVMOpaqueTargetData;

/// C `LLVMByteOrdering`, an enum whose values fit in 32 bits.
internal type LLVMByteOrdering = c_uint;

/// C `struct LLVMOpaqueTargetMachineOptions *`, an owned options handle.
extern type LLVMOpaqueTargetMachineOptions;
internal type LLVMTargetMachineOptionsRef =
  *raw mut LLVMOpaqueTargetMachineOptions;

/// C `struct LLVMOpaqueTargetMachine *`, the owned target-machine handle.
extern type LLVMOpaqueTargetMachine;
internal type LLVMTargetMachineRef = *raw mut LLVMOpaqueTargetMachine;

/// C `struct LLVMOpaquePassBuilderOptions *`, the owned New Pass Manager
/// options handle.
extern type LLVMOpaquePassBuilderOptions;
internal type LLVMPassBuilderOptionsRef =
  *raw mut LLVMOpaquePassBuilderOptions;

/// C `LLVMCodeGenOptLevel`, an enum whose values fit in 32 bits.
internal type LLVMCodeGenOptLevel = c_uint;

/// C `LLVMRelocMode`, an enum whose values fit in 32 bits.
internal type LLVMRelocMode = c_uint;

/// C `LLVMCodeModel`, an enum whose values fit in 32 bits.
internal type LLVMCodeModel = c_uint;

/// C `LLVMGlobalISelAbortMode`, an enum whose values fit in 32 bits.
internal type LLVMGlobalISelAbortMode = c_uint;

/// C `LLVMCodeGenFileType`, an enum whose values fit in 32 bits.
internal type LLVMCodeGenFileType = c_uint;

/// C `struct LLVMUse *`, a borrowed use-list node.
extern type LLVMOpaqueUse;
internal type LLVMUseRef = *raw mut LLVMOpaqueUse;

/// C `struct LLVMComdat *`, a module-owned comdat handle.
extern type LLVMComdat;
internal type LLVMComdatRef = *raw mut LLVMComdat;

/// C `LLVMLinkage`, an enum whose values fit in 32 bits.
internal type LLVMLinkage = c_uint;

/// C `LLVMVisibility`, an enum whose values fit in 32 bits.
internal type LLVMVisibility = c_uint;

/// C `LLVMDLLStorageClass`, an enum whose values fit in 32 bits.
internal type LLVMDLLStorageClass = c_uint;

/// C `LLVMUnnamedAddr`, an enum whose values fit in 32 bits.
internal type LLVMUnnamedAddr = c_uint;

/// C `LLVMThreadLocalMode`, an enum whose values fit in 32 bits.
internal type LLVMThreadLocalMode = c_uint;

/// C `LLVMComdatSelectionKind`, an enum whose values fit in 32 bits.
internal type LLVMComdatSelectionKind = c_uint;

/// C `uint64_t LLVMOrcExecutorAddress`, an executable address in the JIT.
internal type LLVMOrcExecutorAddress = u64;

/// C `struct LLVMOrcOpaqueLLJITBuilder *`, an owned LLJIT builder.
extern type LLVMOpaqueOrcLLJITBuilder;
internal type LLVMOrcLLJITBuilderRef =
  *raw mut LLVMOpaqueOrcLLJITBuilder;

/// C `struct LLVMOrcOpaqueLLJIT *`, the owned LLJIT engine handle.
extern type LLVMOpaqueOrcLLJIT;
internal type LLVMOrcLLJITRef = *raw mut LLVMOpaqueOrcLLJIT;

/// C `struct LLVMOrcOpaqueJITTargetMachineBuilder *`, an owned JIT target
/// machine builder handle.
extern type LLVMOpaqueOrcJITTargetMachineBuilder;
internal type LLVMOrcJITTargetMachineBuilderRef =
  *raw mut LLVMOpaqueOrcJITTargetMachineBuilder;

/// C `struct LLVMOrcOpaqueExecutionSession *`, a borrowed execution session.
extern type LLVMOpaqueOrcExecutionSession;
internal type LLVMOrcExecutionSessionRef =
  *raw mut LLVMOpaqueOrcExecutionSession;

/// C `struct LLVMOrcOpaqueJITDylib *`, a borrowed JIT dynamic library.
extern type LLVMOpaqueOrcJITDylib;
internal type LLVMOrcJITDylibRef = *raw mut LLVMOpaqueOrcJITDylib;

/// C `struct LLVMOrcOpaqueThreadSafeContext *`, an owned thread-safe context
/// reference.
extern type LLVMOpaqueOrcThreadSafeContext;
internal type LLVMOrcThreadSafeContextRef =
  *raw mut LLVMOpaqueOrcThreadSafeContext;

/// C `struct LLVMOrcOpaqueThreadSafeModule *`, an owned thread-safe module.
extern type LLVMOpaqueOrcThreadSafeModule;
internal type LLVMOrcThreadSafeModuleRef =
  *raw mut LLVMOpaqueOrcThreadSafeModule;

/// C `struct LLVMOrcOpaqueSymbolStringPoolEntry *`, a retained symbol-pool
/// entry.
extern type LLVMOpaqueOrcSymbolStringPoolEntry;
internal type LLVMOrcSymbolStringPoolEntryRef =
  *raw mut LLVMOpaqueOrcSymbolStringPoolEntry;
