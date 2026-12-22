//! LLVM 23.1 C declarations for function properties, basic-block editing,
//! predecessor queries, and instruction iteration.
//!
//! Prototypes use the exact C parameter names and types from the LLVM 23.1
//! `llvm-c/Core.h` header. The library link directive lives in `ffi/core.sl`.

@cfg(feature("llvm_23_1"))
module ffi;

extern "c" {
  // llvm-c/Core.h — function properties
  func LLVMGetFunctionCallConv(function: LLVMValueRef) -> c_uint;
  func LLVMSetFunctionCallConv(function: LLVMValueRef, cc: c_uint);
  func LLVMGetGC(function: LLVMValueRef) -> *raw c_char;
  func LLVMSetGC(function: LLVMValueRef, name: *raw c_char);
  func LLVMHasPersonalityFn(function: LLVMValueRef) -> LLVMBool;
  func LLVMGetPersonalityFn(function: LLVMValueRef) -> LLVMValueRef;
  func LLVMSetPersonalityFn(
    function: LLVMValueRef,
    personality: LLVMValueRef,
  );

  // llvm-c/Core.h — basic-block list editing
  func LLVMGetLastBasicBlock(function: LLVMValueRef) -> LLVMBasicBlockRef;
  func LLVMGetPreviousBasicBlock(block: LLVMBasicBlockRef) -> LLVMBasicBlockRef;
  func LLVMInsertBasicBlockInContext(
    context: LLVMContextRef,
    insert_before: LLVMBasicBlockRef,
    name: *raw c_char,
  ) -> LLVMBasicBlockRef;
  func LLVMDeleteBasicBlock(block: LLVMBasicBlockRef);
  func LLVMMoveBasicBlockBefore(
    block: LLVMBasicBlockRef,
    move_pos: LLVMBasicBlockRef,
  );
  func LLVMMoveBasicBlockAfter(
    block: LLVMBasicBlockRef,
    move_pos: LLVMBasicBlockRef,
  );

  // llvm-c/Core.h — instruction iteration and terminator successors
  func LLVMGetFirstInstruction(block: LLVMBasicBlockRef) -> LLVMValueRef;
  func LLVMGetLastInstruction(block: LLVMBasicBlockRef) -> LLVMValueRef;
  func LLVMGetNextInstruction(instruction: LLVMValueRef) -> LLVMValueRef;
  func LLVMGetPreviousInstruction(instruction: LLVMValueRef) -> LLVMValueRef;
  func LLVMIsATerminatorInst(instruction: LLVMValueRef) -> LLVMValueRef;
  func LLVMGetNumSuccessors(terminator: LLVMValueRef) -> c_uint;
  func LLVMGetSuccessor(
    terminator: LLVMValueRef,
    index: c_uint,
  ) -> LLVMBasicBlockRef;
}
