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
  func LLVMGetValueKind(value: LLVMValueRef) -> LLVMValueKind;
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
  func LLVMGetBasicBlockParent(block: LLVMBasicBlockRef) -> LLVMValueRef;
  func LLVMGetBasicBlockTerminator(block: LLVMBasicBlockRef) -> LLVMValueRef;
  func LLVMGetInstructionParent(instruction: LLVMValueRef) -> LLVMBasicBlockRef;
  func LLVMIsAInstruction(value: LLVMValueRef) -> LLVMValueRef;
  func LLVMIsFunctionVarArg(function_type: LLVMTypeRef) -> LLVMBool;
  func LLVMGetReturnType(function_type: LLVMTypeRef) -> LLVMTypeRef;
  func LLVMCountParamTypes(function_type: LLVMTypeRef) -> c_uint;
  func LLVMGetParamTypes(
    function_type: LLVMTypeRef,
    destinations: *raw mut LLVMTypeRef,
  );

  // llvm-c/Core.h — types
  func LLVMVoidTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMLabelTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMMetadataTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMTokenTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMX86AMXTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMByteTypeInContext(
    context: LLVMContextRef,
    num_bits: c_uint,
  ) -> LLVMTypeRef;
  func LLVMGetByteTypeWidth(ty: LLVMTypeRef) -> c_uint;
  func LLVMIntTypeInContext(
    context: LLVMContextRef,
    num_bits: c_uint,
  ) -> LLVMTypeRef;
  func LLVMHalfTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMBFloatTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMFloatTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMDoubleTypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMX86FP80TypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMFP128TypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
  func LLVMPPCFP128TypeInContext(context: LLVMContextRef) -> LLVMTypeRef;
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
  func LLVMStructSetBody(
    struct_ty: LLVMTypeRef,
    element_types: *raw mut LLVMTypeRef,
    element_count: c_uint,
    packed: LLVMBool,
  );
  func LLVMGetStructName(ty: LLVMTypeRef) -> *raw c_char;
  func LLVMCountStructElementTypes(ty: LLVMTypeRef) -> c_uint;
  func LLVMGetStructElementTypes(
    ty: LLVMTypeRef,
    destinations: *raw mut LLVMTypeRef,
  );
  func LLVMStructGetTypeAtIndex(
    ty: LLVMTypeRef,
    index: c_uint,
  ) -> LLVMTypeRef;
  func LLVMIsPackedStruct(ty: LLVMTypeRef) -> LLVMBool;
  func LLVMIsOpaqueStruct(ty: LLVMTypeRef) -> LLVMBool;
  func LLVMIsLiteralStruct(ty: LLVMTypeRef) -> LLVMBool;
  func LLVMGetTypeByName2(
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
  func LLVMScalableVectorType(
    element_type: LLVMTypeRef,
    element_count: c_uint,
  ) -> LLVMTypeRef;
  func LLVMTargetExtTypeInContext(
    context: LLVMContextRef,
    name: *raw c_char,
    type_params: *raw mut LLVMTypeRef,
    type_param_count: c_uint,
    int_params: *raw mut c_uint,
    int_param_count: c_uint,
  ) -> LLVMTypeRef;
  func LLVMGetTargetExtTypeName(ty: LLVMTypeRef) -> *raw c_char;
  func LLVMGetTargetExtTypeNumTypeParams(ty: LLVMTypeRef) -> c_uint;
  func LLVMGetTargetExtTypeTypeParam(
    ty: LLVMTypeRef,
    index: c_uint,
  ) -> LLVMTypeRef;
  func LLVMGetTargetExtTypeNumIntParams(ty: LLVMTypeRef) -> c_uint;
  func LLVMGetTargetExtTypeIntParam(
    ty: LLVMTypeRef,
    index: c_uint,
  ) -> c_uint;
  func LLVMGetTypeKind(ty: LLVMTypeRef) -> LLVMTypeKind;
  func LLVMGetIntTypeWidth(ty: LLVMTypeRef) -> c_uint;
  func LLVMTypeIsSized(ty: LLVMTypeRef) -> LLVMBool;
  func LLVMGetTypeContext(ty: LLVMTypeRef) -> LLVMContextRef;
  func LLVMGetElementType(ty: LLVMTypeRef) -> LLVMTypeRef;
  func LLVMGetSubtypes(ty: LLVMTypeRef, destinations: *raw mut LLVMTypeRef);
  func LLVMGetNumContainedTypes(ty: LLVMTypeRef) -> c_uint;
  func LLVMGetArrayLength2(ty: LLVMTypeRef) -> u64;
  func LLVMGetPointerAddressSpace(ty: LLVMTypeRef) -> c_uint;
  func LLVMGetVectorSize(ty: LLVMTypeRef) -> c_uint;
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

  // llvm-c/Core.h — constants and builder
  func LLVMConstInt(
    integer_type: LLVMTypeRef,
    value: u64,
    sign_extend: LLVMBool,
  ) -> LLVMValueRef;
  func LLVMCreateBuilderInContext(context: LLVMContextRef) -> LLVMBuilderRef;
  func LLVMDisposeBuilder(builder: LLVMBuilderRef);
  func LLVMPositionBuilderAtEnd(builder: LLVMBuilderRef, block: LLVMBasicBlockRef);
  func LLVMPositionBuilderBefore(
    builder: LLVMBuilderRef,
    instruction: LLVMValueRef,
  );
  func LLVMClearInsertionPosition(builder: LLVMBuilderRef);
  func LLVMGetInsertBlock(builder: LLVMBuilderRef) -> LLVMBasicBlockRef;
  func LLVMBuildRetVoid(builder: LLVMBuilderRef) -> LLVMValueRef;
  func LLVMBuildRet(builder: LLVMBuilderRef, value: LLVMValueRef) -> LLVMValueRef;
  func LLVMBuildBr(
    builder: LLVMBuilderRef,
    destination: LLVMBasicBlockRef,
  ) -> LLVMValueRef;
  func LLVMBuildCondBr(
    builder: LLVMBuilderRef,
    condition: LLVMValueRef,
    then_block: LLVMBasicBlockRef,
    else_block: LLVMBasicBlockRef,
  ) -> LLVMValueRef;
  func LLVMBuildUnreachable(builder: LLVMBuilderRef) -> LLVMValueRef;
  func LLVMBuildCall2(
    builder: LLVMBuilderRef,
    function_type: LLVMTypeRef,
    callee: LLVMValueRef,
    arguments: *raw mut LLVMValueRef,
    argument_count: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildAdd(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildSub(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildMul(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildSDiv(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildUDiv(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildSRem(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildURem(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;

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
