//! LLVM 23.1 C declarations for version, errors, strings, buffers, and targets.
//!
//! This file is the version-specific baseline selected by the default
//! `llvm_23_1` package feature. Prototypes use the exact C parameter names and
//! types from the LLVM 23.1 headers; the link directive requests the host
//! `libLLVM` shared library.

@cfg(feature("llvm_23_1"))
module ffi;

extern "c" {
  link "LLVM";

  // llvm-c/Core.h
  func LLVMContextCreate() -> LLVMContextRef;
  func LLVMContextDispose(context: LLVMContextRef);
  func LLVMContextSetDiagnosticHandler(
    context: LLVMContextRef,
    handler: LLVMDiagnosticHandler,
    diagnostic_context: *raw mut c_void,
  );
  func LLVMContextGetDiagnosticHandler(
    context: LLVMContextRef,
  ) -> LLVMDiagnosticHandler;
  func LLVMContextGetDiagnosticContext(
    context: LLVMContextRef,
  ) -> *raw mut c_void;
  func LLVMContextSetDiscardValueNames(
    context: LLVMContextRef,
    discard: LLVMBool,
  );
  func LLVMContextShouldDiscardValueNames(context: LLVMContextRef) -> LLVMBool;
  func LLVMGetDiagInfoDescription(
    info: LLVMDiagnosticInfoRef,
  ) -> *raw mut c_char;
  func LLVMGetDiagInfoSeverity(
    info: LLVMDiagnosticInfoRef,
  ) -> LLVMDiagnosticSeverity;

  // llvm-c/Core.h — modules
  func LLVMModuleCreateWithNameInContext(
    module_id: *raw c_char,
    context: LLVMContextRef,
  ) -> LLVMModuleRef;
  func LLVMDisposeModule(module: LLVMModuleRef);
  func LLVMGetModuleContext(module: LLVMModuleRef) -> LLVMContextRef;
  func LLVMGetModuleIdentifier(
    module: LLVMModuleRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMSetModuleIdentifier(
    module: LLVMModuleRef,
    identifier: *raw c_char,
    length: size_t,
  );
  func LLVMGetSourceFileName(
    module: LLVMModuleRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMSetSourceFileName(
    module: LLVMModuleRef,
    name: *raw c_char,
    length: size_t,
  );
  func LLVMGetTarget(module: LLVMModuleRef) -> *raw c_char;
  func LLVMSetTarget(module: LLVMModuleRef, triple: *raw c_char);
  func LLVMGetDataLayoutStr(module: LLVMModuleRef) -> *raw c_char;
  func LLVMSetDataLayout(module: LLVMModuleRef, layout: *raw c_char);
  func LLVMPrintModuleToString(module: LLVMModuleRef) -> *raw mut c_char;

  // llvm-c/Core.h — values, functions, parameters, and basic blocks
  func LLVMAddFunction(
    module: LLVMModuleRef,
    name: *raw c_char,
    function_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMGetNamedFunction(
    module: LLVMModuleRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMGetFirstFunction(module: LLVMModuleRef) -> LLVMValueRef;
  func LLVMGetNextFunction(function: LLVMValueRef) -> LLVMValueRef;
  func LLVMIsDeclaration(global: LLVMValueRef) -> LLVMBool;
  func LLVMGlobalGetValueType(global: LLVMValueRef) -> LLVMTypeRef;
  func LLVMTypeOf(value: LLVMValueRef) -> LLVMTypeRef;
  func LLVMGetValueName2(
    value: LLVMValueRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMSetValueName2(
    value: LLVMValueRef,
    name: *raw c_char,
    name_len: size_t,
  );
  func LLVMCountParams(function: LLVMValueRef) -> c_uint;
  func LLVMGetParam(function: LLVMValueRef, index: c_uint) -> LLVMValueRef;
  func LLVMCountBasicBlocks(function: LLVMValueRef) -> c_uint;
  func LLVMGetFirstBasicBlock(function: LLVMValueRef) -> LLVMBasicBlockRef;
  func LLVMGetNextBasicBlock(block: LLVMBasicBlockRef) -> LLVMBasicBlockRef;
  func LLVMAppendBasicBlockInContext(
    context: LLVMContextRef,
    function: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMBasicBlockRef;
  func LLVMBasicBlockAsValue(block: LLVMBasicBlockRef) -> LLVMValueRef;

  // llvm-c/Core.h — types
  func LLVMVoidTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMIntTypeInContext(
    context: LLVMContextRef,
    num_bits: c_uint,
  ) -> LLVMTypeRef;
  func LLVMFloatTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMDoubleTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMPointerTypeInContext(
    context: LLVMContextRef,
    address_space: c_uint,
  ) -> LLVMTypeRef;
  func LLVMFunctionType(
    return_type: LLVMTypeRef,
    param_types: *raw mut LLVMTypeRef,
    param_count: c_uint,
    is_vararg: LLVMBool,
  ) -> LLVMTypeRef;
  func LLVMStructTypeInContext(
    context: LLVMContextRef,
    element_types: *raw mut LLVMTypeRef,
    element_count: c_uint,
    packed: LLVMBool,
  ) -> LLVMTypeRef;
  func LLVMStructCreateNamed(
    context: LLVMContextRef,
    name: *raw c_char,
  ) -> LLVMTypeRef;
  func LLVMArrayType2(
    element_type: LLVMTypeRef,
    element_count: u64,
  ) -> LLVMTypeRef;
  func LLVMVectorType(
    element_type: LLVMTypeRef,
    element_count: c_uint,
  ) -> LLVMTypeRef;
  func LLVMGetTypeKind(ty: LLVMTypeRef) -> LLVMTypeKind;
  func LLVMTypeIsSized(ty: LLVMTypeRef) -> LLVMBool;
  func LLVMGetTypeContext(ty: LLVMTypeRef) -> LLVMContextRef;
  func LLVMPrintTypeToString(ty: LLVMTypeRef) -> *raw mut c_char;

  func LLVMGetVersion(
    major: *raw mut c_uint,
    minor: *raw mut c_uint,
    patch: *raw mut c_uint,
  );
  func LLVMCreateMessage(message: *raw c_char) -> *raw mut c_char;
  func LLVMDisposeMessage(message: *raw mut c_char);
  func LLVMGetBufferStart(buffer: LLVMMemoryBufferRef) -> *raw c_char;
  func LLVMGetBufferSize(buffer: LLVMMemoryBufferRef) -> size_t;
  func LLVMDisposeMemoryBuffer(buffer: LLVMMemoryBufferRef);
  func LLVMCreateMemoryBufferWithMemoryRangeCopy(
    input: *raw c_char,
    length: size_t,
    buffer_name: *raw c_char,
  ) -> LLVMMemoryBufferRef;

  // llvm-c/Analysis.h
  func LLVMVerifyModule(
    module: LLVMModuleRef,
    action: LLVMVerifierFailureAction,
    out_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;

  // llvm-c/IRReader.h
  func LLVMParseIRInContext2(
    context: LLVMContextRef,
    buffer: LLVMMemoryBufferRef,
    out_module: *raw mut LLVMModuleRef,
    out_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;

  // llvm-c/Error.h
  func LLVMGetErrorMessage(error: LLVMErrorRef) -> *raw mut c_char;
  func LLVMDisposeErrorMessage(message: *raw mut c_char);
  func LLVMConsumeError(error: LLVMErrorRef);
  func LLVMCreateStringError(message: *raw c_char) -> LLVMErrorRef;

  // llvm-c/TargetMachine.h
  func LLVMGetTargetFromTriple(
    triple: *raw c_char,
    target: *raw mut LLVMTargetRef,
    error_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;
  func LLVMGetTargetName(target: LLVMTargetRef) -> *raw c_char;
  func LLVMGetTargetDescription(target: LLVMTargetRef) -> *raw c_char;
}
