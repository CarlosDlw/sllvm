//! LLVM 23.1 C declarations for memory, aggregate, atomic, and instruction
//! utility operations.
//!
//! Prototypes use the exact C parameter names and types from the LLVM 23.1
//! `llvm-c/Core.h` header. The library link directive lives in `ffi/core.sl`.

@cfg(feature("llvm_23_1"))
module ffi;

extern "c" {
  // llvm-c/Core.h — memory allocation and stack memory
  func LLVMBuildMalloc(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildArrayMalloc(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    value: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildMemSet(
    builder: LLVMBuilderRef,
    pointer: LLVMValueRef,
    value: LLVMValueRef,
    length: LLVMValueRef,
    align: c_uint,
  ) -> LLVMValueRef;
  func LLVMBuildMemCpy(
    builder: LLVMBuilderRef,
    destination: LLVMValueRef,
    destination_align: c_uint,
    source: LLVMValueRef,
    source_align: c_uint,
    size: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMBuildMemMove(
    builder: LLVMBuilderRef,
    destination: LLVMValueRef,
    destination_align: c_uint,
    source: LLVMValueRef,
    source_align: c_uint,
    size: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMBuildAlloca(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildArrayAlloca(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    value: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFree(
    builder: LLVMBuilderRef,
    pointer: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMBuildLoad2(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    pointer: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildStore(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    pointer: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMBuildGEP2(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    pointer: LLVMValueRef,
    indices: *raw mut LLVMValueRef,
    num_indices: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildInBoundsGEP2(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    pointer: LLVMValueRef,
    indices: *raw mut LLVMValueRef,
    num_indices: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildGEPWithNoWrapFlags(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    pointer: LLVMValueRef,
    indices: *raw mut LLVMValueRef,
    num_indices: c_uint,
    name: *raw c_char,
    no_wrap_flags: LLVMGEPNoWrapFlags,
  ) -> LLVMValueRef;
  func LLVMBuildStructGEP2(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    pointer: LLVMValueRef,
    index: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildGlobalString(
    builder: LLVMBuilderRef,
    string: *raw c_char,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMGetAllocatedType(alloca: LLVMValueRef) -> LLVMTypeRef;
  func LLVMIsInBounds(gep: LLVMValueRef) -> LLVMBool;
  func LLVMSetIsInBounds(gep: LLVMValueRef, in_bounds: LLVMBool);
  func LLVMGetGEPSourceElementType(gep: LLVMValueRef) -> LLVMTypeRef;
  func LLVMGEPGetNoWrapFlags(gep: LLVMValueRef) -> LLVMGEPNoWrapFlags;
  func LLVMGEPSetNoWrapFlags(
    gep: LLVMValueRef,
    no_wrap_flags: LLVMGEPNoWrapFlags,
  );
  func LLVMGetVolatile(instruction: LLVMValueRef) -> LLVMBool;
  func LLVMSetVolatile(instruction: LLVMValueRef, is_volatile: LLVMBool);
  func LLVMGetOrdering(instruction: LLVMValueRef) -> LLVMAtomicOrdering;
  func LLVMSetOrdering(
    instruction: LLVMValueRef,
    ordering: LLVMAtomicOrdering,
  );
  func LLVMGetAtomicSyncScopeID(instruction: LLVMValueRef) -> c_uint;
  func LLVMSetAtomicSyncScopeID(instruction: LLVMValueRef, scope: c_uint);

  // llvm-c/Core.h — aggregate, vector, and selection instructions
  func LLVMBuildPhi(
    builder: LLVMBuilderRef,
    ty: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMAddIncoming(
    phi: LLVMValueRef,
    incoming_values: *raw mut LLVMValueRef,
    incoming_blocks: *raw mut LLVMBasicBlockRef,
    count: c_uint,
  );
  func LLVMCountIncoming(phi: LLVMValueRef) -> c_uint;
  func LLVMGetIncomingValue(
    phi: LLVMValueRef,
    index: c_uint,
  ) -> LLVMValueRef;
  func LLVMGetIncomingBlock(
    phi: LLVMValueRef,
    index: c_uint,
  ) -> LLVMBasicBlockRef;
  func LLVMBuildSelect(
    builder: LLVMBuilderRef,
    condition: LLVMValueRef,
    then_value: LLVMValueRef,
    else_value: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildVAArg(
    builder: LLVMBuilderRef,
    list: LLVMValueRef,
    ty: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildExtractElement(
    builder: LLVMBuilderRef,
    vector: LLVMValueRef,
    index: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildInsertElement(
    builder: LLVMBuilderRef,
    vector: LLVMValueRef,
    element: LLVMValueRef,
    index: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildShuffleVector(
    builder: LLVMBuilderRef,
    vector_a: LLVMValueRef,
    vector_b: LLVMValueRef,
    mask: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildExtractValue(
    builder: LLVMBuilderRef,
    aggregate: LLVMValueRef,
    index: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildInsertValue(
    builder: LLVMBuilderRef,
    aggregate: LLVMValueRef,
    element: LLVMValueRef,
    index: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;

  // llvm-c/Core.h — atomics
  func LLVMBuildFence(
    builder: LLVMBuilderRef,
    ordering: LLVMAtomicOrdering,
    is_single_thread: LLVMBool,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFenceSyncScope(
    builder: LLVMBuilderRef,
    ordering: LLVMAtomicOrdering,
    scope: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildAtomicRMW(
    builder: LLVMBuilderRef,
    operation: LLVMAtomicRMWBinOp,
    pointer: LLVMValueRef,
    value: LLVMValueRef,
    ordering: LLVMAtomicOrdering,
    is_single_thread: LLVMBool,
  ) -> LLVMValueRef;
  func LLVMBuildAtomicRMWSyncScope(
    builder: LLVMBuilderRef,
    operation: LLVMAtomicRMWBinOp,
    pointer: LLVMValueRef,
    value: LLVMValueRef,
    ordering: LLVMAtomicOrdering,
    scope: c_uint,
  ) -> LLVMValueRef;
  func LLVMBuildAtomicCmpXchg(
    builder: LLVMBuilderRef,
    pointer: LLVMValueRef,
    compare: LLVMValueRef,
    replacement: LLVMValueRef,
    success_ordering: LLVMAtomicOrdering,
    failure_ordering: LLVMAtomicOrdering,
    is_single_thread: LLVMBool,
  ) -> LLVMValueRef;
  func LLVMBuildAtomicCmpXchgSyncScope(
    builder: LLVMBuilderRef,
    pointer: LLVMValueRef,
    compare: LLVMValueRef,
    replacement: LLVMValueRef,
    success_ordering: LLVMAtomicOrdering,
    failure_ordering: LLVMAtomicOrdering,
    scope: c_uint,
  ) -> LLVMValueRef;
  func LLVMGetWeak(cmp_xchg: LLVMValueRef) -> LLVMBool;
  func LLVMSetWeak(cmp_xchg: LLVMValueRef, is_weak: LLVMBool);
  func LLVMIsAtomic(instruction: LLVMValueRef) -> LLVMBool;

  // llvm-c/Core.h — instruction utilities and metadata-free queries
  func LLVMInstructionEraseFromParent(instruction: LLVMValueRef);
  func LLVMReplaceAllUsesWith(old_value: LLVMValueRef, new_value: LLVMValueRef);
  func LLVMGetTailCallKind(call: LLVMValueRef) -> LLVMTailCallKind;
  func LLVMSetTailCallKind(call: LLVMValueRef, kind: LLVMTailCallKind);
  func LLVMIsTailCall(call: LLVMValueRef) -> LLVMBool;
}
