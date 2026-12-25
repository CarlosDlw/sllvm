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
  func LLVMGetSyncScopeID(
    context: LLVMContextRef,
    name: *raw c_char,
    length: size_t,
  ) -> c_uint;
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
  func LLVMCloneModule(module: LLVMModuleRef) -> LLVMModuleRef;
  func LLVMGetModuleInlineAsm(
    module: LLVMModuleRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMSetModuleInlineAsm2(
    module: LLVMModuleRef,
    text: *raw c_char,
    length: size_t,
  );
  func LLVMAppendModuleInlineAsm(
    module: LLVMModuleRef,
    text: *raw c_char,
    length: size_t,
  );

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
  func LLVMGetParamParent(parameter: LLVMValueRef) -> LLVMValueRef;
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
  func LLVMCreateMemoryBufferWithContentsOfFile(
    path: *raw c_char,
    out_mem_buf: *raw mut LLVMMemoryBufferRef,
    out_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;
  func LLVMCreateMemoryBufferWithMemoryRangeCopy(
    input: *raw c_char,
    length: size_t,
    buffer_name: *raw c_char,
  ) -> LLVMMemoryBufferRef;

  // llvm-c/Core.h — constants and constant expressions
  func LLVMConstNull(ty: LLVMTypeRef) -> LLVMValueRef;
  func LLVMConstAllOnes(ty: LLVMTypeRef) -> LLVMValueRef;
  func LLVMGetUndef(ty: LLVMTypeRef) -> LLVMValueRef;
  func LLVMGetPoison(ty: LLVMTypeRef) -> LLVMValueRef;
  func LLVMConstPointerNull(ty: LLVMTypeRef) -> LLVMValueRef;
  func LLVMConstInt(
    integer_type: LLVMTypeRef,
    value: u64,
    sign_extend: LLVMBool,
  ) -> LLVMValueRef;
  func LLVMConstIntOfArbitraryPrecision(
    integer_type: LLVMTypeRef,
    num_words: c_uint,
    words: *raw u64,
  ) -> LLVMValueRef;
  func LLVMConstIntOfStringAndSize(
    integer_type: LLVMTypeRef,
    text: *raw c_char,
    length: c_uint,
    radix: u8,
  ) -> LLVMValueRef;
  func LLVMConstByte(byte_type: LLVMTypeRef, value: u64) -> LLVMValueRef;
  func LLVMConstByteOfArbitraryPrecision(
    byte_type: LLVMTypeRef,
    num_words: c_uint,
    words: *raw u64,
  ) -> LLVMValueRef;
  func LLVMConstByteOfStringAndSize(
    byte_type: LLVMTypeRef,
    text: *raw c_char,
    length: size_t,
    radix: u8,
  ) -> LLVMValueRef;
  func LLVMConstReal(real_type: LLVMTypeRef, value: f64) -> LLVMValueRef;
  func LLVMConstRealOfStringAndSize(
    real_type: LLVMTypeRef,
    text: *raw c_char,
    length: c_uint,
  ) -> LLVMValueRef;
  func LLVMConstFPFromBits(ty: LLVMTypeRef, words: *raw u64) -> LLVMValueRef;
  func LLVMConstStringInContext2(
    context: LLVMContextRef,
    text: *raw c_char,
    length: size_t,
    dont_null_terminate: LLVMBool,
  ) -> LLVMValueRef;
  func LLVMConstStructInContext(
    context: LLVMContextRef,
    values: *raw mut LLVMValueRef,
    count: c_uint,
    packed: LLVMBool,
  ) -> LLVMValueRef;
  func LLVMConstNamedStruct(
    struct_type: LLVMTypeRef,
    values: *raw mut LLVMValueRef,
    count: c_uint,
  ) -> LLVMValueRef;
  func LLVMConstArray2(
    element_type: LLVMTypeRef,
    values: *raw mut LLVMValueRef,
    length: u64,
  ) -> LLVMValueRef;
  func LLVMConstDataArray(
    element_type: LLVMTypeRef,
    data: *raw c_char,
    size_in_bytes: size_t,
  ) -> LLVMValueRef;
  func LLVMConstVector(
    values: *raw mut LLVMValueRef,
    size: c_uint,
  ) -> LLVMValueRef;
  func LLVMConstantPtrAuth(
    ptr: LLVMValueRef,
    key: LLVMValueRef,
    disc: LLVMValueRef,
    addr_disc: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMGetAggregateElement(
    constant: LLVMValueRef,
    index: c_uint,
  ) -> LLVMValueRef;
  func LLVMGetNumOperands(value: LLVMValueRef) -> c_int;
  func LLVMGetOperand(
    value: LLVMValueRef,
    index: c_uint,
  ) -> LLVMValueRef;
  func LLVMIsConstantString(constant: LLVMValueRef) -> LLVMBool;
  func LLVMGetAsString(
    constant: LLVMValueRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMGetRawDataValues(
    constant: LLVMValueRef,
    size_in_bytes: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMIsConstant(value: LLVMValueRef) -> LLVMBool;
  func LLVMIsNull(value: LLVMValueRef) -> LLVMBool;
  func LLVMIsUndef(value: LLVMValueRef) -> LLVMBool;
  func LLVMIsPoison(value: LLVMValueRef) -> LLVMBool;
  func LLVMGetValueContext(value: LLVMValueRef) -> LLVMContextRef;
  func LLVMPrintValueToString(value: LLVMValueRef) -> *raw mut c_char;
  func LLVMConstIntGetZExtValue(constant: LLVMValueRef) -> u64;
  func LLVMConstIntGetSExtValue(constant: LLVMValueRef) -> i64;
  func LLVMConstByteGetZExtValue(constant: LLVMValueRef) -> u64;
  func LLVMConstByteGetSExtValue(constant: LLVMValueRef) -> i64;
  func LLVMConstRealGetDouble(
    constant: LLVMValueRef,
    loses_info: *raw mut LLVMBool,
  ) -> f64;
  func LLVMGetConstOpcode(constant: LLVMValueRef) -> LLVMOpcode;
  func LLVMAlignOf(ty: LLVMTypeRef) -> LLVMValueRef;
  func LLVMSizeOf(ty: LLVMTypeRef) -> LLVMValueRef;
  func LLVMConstNeg(constant: LLVMValueRef) -> LLVMValueRef;
  func LLVMConstNSWNeg(constant: LLVMValueRef) -> LLVMValueRef;
  func LLVMConstNot(constant: LLVMValueRef) -> LLVMValueRef;
  func LLVMConstAdd(
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstNSWAdd(
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstNUWAdd(
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstSub(
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstNSWSub(
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstNUWSub(
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstXor(
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstGEP2(
    source_type: LLVMTypeRef,
    constant: LLVMValueRef,
    indices: *raw mut LLVMValueRef,
    num_indices: c_uint,
  ) -> LLVMValueRef;
  func LLVMConstInBoundsGEP2(
    source_type: LLVMTypeRef,
    constant: LLVMValueRef,
    indices: *raw mut LLVMValueRef,
    num_indices: c_uint,
  ) -> LLVMValueRef;
  func LLVMConstGEPWithNoWrapFlags(
    source_type: LLVMTypeRef,
    constant: LLVMValueRef,
    indices: *raw mut LLVMValueRef,
    num_indices: c_uint,
    no_wrap_flags: LLVMGEPNoWrapFlags,
  ) -> LLVMValueRef;
  func LLVMConstTrunc(
    constant: LLVMValueRef,
    to_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMConstPtrToInt(
    constant: LLVMValueRef,
    to_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMConstIntToPtr(
    constant: LLVMValueRef,
    to_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMConstBitCast(
    constant: LLVMValueRef,
    to_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMConstAddrSpaceCast(
    constant: LLVMValueRef,
    to_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMConstTruncOrBitCast(
    constant: LLVMValueRef,
    to_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMConstPointerCast(
    constant: LLVMValueRef,
    to_type: LLVMTypeRef,
  ) -> LLVMValueRef;
  func LLVMConstExtractElement(
    vector: LLVMValueRef,
    index: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstInsertElement(
    vector: LLVMValueRef,
    element: LLVMValueRef,
    index: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMConstShuffleVector(
    vector_a: LLVMValueRef,
    vector_b: LLVMValueRef,
    mask: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMBlockAddress(
    function: LLVMValueRef,
    block: LLVMBasicBlockRef,
  ) -> LLVMValueRef;
  func LLVMGetBlockAddressFunction(
    block_address: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMGetBlockAddressBasicBlock(
    block_address: LLVMValueRef,
  ) -> LLVMBasicBlockRef;
  func LLVMGetInlineAsm(
    function_type: LLVMTypeRef,
    asm_string: *raw c_char,
    asm_string_size: size_t,
    constraints: *raw c_char,
    constraints_size: size_t,
    has_side_effects: LLVMBool,
    is_align_stack: LLVMBool,
    dialect: LLVMInlineAsmDialect,
    can_throw: LLVMBool,
  ) -> LLVMValueRef;
  func LLVMGetInlineAsmAsmString(
    inline_asm: LLVMValueRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMGetInlineAsmConstraintString(
    inline_asm: LLVMValueRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMGetInlineAsmDialect(
    inline_asm: LLVMValueRef,
  ) -> LLVMInlineAsmDialect;
  func LLVMGetInlineAsmFunctionType(
    inline_asm: LLVMValueRef,
  ) -> LLVMTypeRef;
  func LLVMGetInlineAsmHasSideEffects(
    inline_asm: LLVMValueRef,
  ) -> LLVMBool;
  func LLVMGetInlineAsmNeedsAlignedStack(
    inline_asm: LLVMValueRef,
  ) -> LLVMBool;
  func LLVMGetInlineAsmCanUnwind(
    inline_asm: LLVMValueRef,
  ) -> LLVMBool;
  func LLVMMDStringInContext2(
    context: LLVMContextRef,
    text: *raw c_char,
    length: size_t,
  ) -> LLVMMetadataRef;
  func LLVMMDNodeInContext2(
    context: LLVMContextRef,
    operands: *raw mut LLVMMetadataRef,
    count: size_t,
  ) -> LLVMMetadataRef;
  func LLVMMetadataAsValue(
    context: LLVMContextRef,
    metadata: LLVMMetadataRef,
  ) -> LLVMValueRef;
  func LLVMValueAsMetadata(value: LLVMValueRef) -> LLVMMetadataRef;
  func LLVMIsAMDNode(value: LLVMValueRef) -> LLVMValueRef;
  func LLVMIsAMDString(value: LLVMValueRef) -> LLVMValueRef;
  func LLVMGetMDString(
    value: LLVMValueRef,
    length: *raw mut c_uint,
  ) -> *raw c_char;
  func LLVMGetMDNodeNumOperands(value: LLVMValueRef) -> c_uint;
  func LLVMGetMDNodeOperands(
    value: LLVMValueRef,
    dest: *raw mut LLVMValueRef,
  ) -> ();
  func LLVMGetMDKindIDInContext(
    context: LLVMContextRef,
    name: *raw c_char,
    slen: c_uint,
  ) -> c_uint;
  func LLVMGetMetadataKind(metadata: LLVMMetadataRef) -> LLVMMetadataKind;
  func LLVMGetFirstNamedMetadata(module: LLVMModuleRef) -> LLVMNamedMDNodeRef;
  func LLVMGetLastNamedMetadata(module: LLVMModuleRef) -> LLVMNamedMDNodeRef;
  func LLVMGetNextNamedMetadata(
    named: LLVMNamedMDNodeRef,
  ) -> LLVMNamedMDNodeRef;
  func LLVMGetPreviousNamedMetadata(
    named: LLVMNamedMDNodeRef,
  ) -> LLVMNamedMDNodeRef;
  func LLVMGetNamedMetadata(
    module: LLVMModuleRef,
    name: *raw c_char,
    name_length: size_t,
  ) -> LLVMNamedMDNodeRef;
  func LLVMGetOrInsertNamedMetadata(
    module: LLVMModuleRef,
    name: *raw c_char,
    name_length: size_t,
  ) -> LLVMNamedMDNodeRef;
  func LLVMGetNamedMetadataName(
    named: LLVMNamedMDNodeRef,
    name_length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMGetNamedMetadataNumOperands(
    module: LLVMModuleRef,
    name: *raw c_char,
  ) -> c_uint;
  func LLVMGetNamedMetadataOperands(
    module: LLVMModuleRef,
    name: *raw c_char,
    dest: *raw mut LLVMValueRef,
  ) -> ();
  func LLVMAddNamedMetadataOperand(
    module: LLVMModuleRef,
    name: *raw c_char,
    value: LLVMValueRef,
  ) -> ();
  func LLVMCopyModuleFlagsMetadata(
    module: LLVMModuleRef,
    length: *raw mut size_t,
  ) -> LLVMModuleFlagEntryPtr;
  func LLVMDisposeModuleFlagsMetadata(entries: LLVMModuleFlagEntryPtr);
  func LLVMModuleFlagEntriesGetFlagBehavior(
    entries: LLVMModuleFlagEntryPtr,
    index: c_uint,
  ) -> LLVMModuleFlagBehavior;
  func LLVMModuleFlagEntriesGetKey(
    entries: LLVMModuleFlagEntryPtr,
    index: c_uint,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMModuleFlagEntriesGetMetadata(
    entries: LLVMModuleFlagEntryPtr,
    index: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMGetModuleFlag(
    module: LLVMModuleRef,
    key: *raw c_char,
    key_length: size_t,
  ) -> LLVMMetadataRef;
  func LLVMAddModuleFlag(
    module: LLVMModuleRef,
    behavior: LLVMModuleFlagBehavior,
    key: *raw c_char,
    key_length: size_t,
    value: LLVMMetadataRef,
  ) -> ();
  func LLVMGlobalSetMetadata(
    global: LLVMValueRef,
    kind: c_uint,
    metadata: LLVMMetadataRef,
  ) -> ();
  func LLVMGlobalEraseMetadata(global: LLVMValueRef, kind: c_uint);
  func LLVMGlobalCopyAllMetadata(
    value: LLVMValueRef,
    num_entries: *raw mut size_t,
  ) -> LLVMValueMetadataEntryPtr;
  func LLVMDisposeValueMetadataEntries(entries: LLVMValueMetadataEntryPtr);
  func LLVMValueMetadataEntriesGetKind(
    entries: LLVMValueMetadataEntryPtr,
    index: c_uint,
  ) -> c_uint;
  func LLVMValueMetadataEntriesGetMetadata(
    entries: LLVMValueMetadataEntryPtr,
    index: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMGetMetadata(value: LLVMValueRef, kind_id: c_uint) -> LLVMValueRef;
  func LLVMSetMetadata(
    value: LLVMValueRef,
    kind_id: c_uint,
    node: LLVMValueRef,
  ) -> ();
  func LLVMInstructionGetAllMetadataOtherThanDebugLoc(
    instruction: LLVMValueRef,
    num_entries: *raw mut size_t,
  ) -> LLVMValueMetadataEntryPtr;

  // llvm-c/Core.h — builder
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
  func LLVMBuildShl(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildLShr(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildAShr(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildAnd(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildOr(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildXor(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFAdd(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFSub(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFMul(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFDiv(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFRem(
    builder: LLVMBuilderRef,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFNeg(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMSetNUW(instruction: LLVMValueRef, has_nuw: LLVMBool);
  func LLVMSetNSW(instruction: LLVMValueRef, has_nsw: LLVMBool);
  func LLVMSetExact(instruction: LLVMValueRef, is_exact: LLVMBool);
  func LLVMGetFastMathFlags(instruction: LLVMValueRef) -> LLVMFastMathFlags;
  func LLVMSetFastMathFlags(
    instruction: LLVMValueRef,
    flags: LLVMFastMathFlags,
  );
  func LLVMCanValueUseFastMathFlags(instruction: LLVMValueRef) -> LLVMBool;
  func LLVMBuildICmp(
    builder: LLVMBuilderRef,
    predicate: LLVMIntPredicate,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFCmp(
    builder: LLVMBuilderRef,
    predicate: LLVMRealPredicate,
    lhs: LLVMValueRef,
    rhs: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildTrunc(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildZExt(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildSExt(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFPTrunc(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFPExt(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFPToUI(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFPToSI(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildUIToFP(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildSIToFP(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildPtrToInt(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildIntToPtr(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildBitCast(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildAddrSpaceCast(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    destination_type: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildFreeze(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildSwitch(
    builder: LLVMBuilderRef,
    value: LLVMValueRef,
    default_destination: LLVMBasicBlockRef,
    case_count: c_uint,
  ) -> LLVMValueRef;
  func LLVMBuildIndirectBr(
    builder: LLVMBuilderRef,
    address: LLVMValueRef,
    destination_count: c_uint,
  ) -> LLVMValueRef;
  func LLVMBuildInvoke2(
    builder: LLVMBuilderRef,
    function_type: LLVMTypeRef,
    callee: LLVMValueRef,
    arguments: *raw mut LLVMValueRef,
    argument_count: c_uint,
    then_block: LLVMBasicBlockRef,
    catch_block: LLVMBasicBlockRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMBuildResume(
    builder: LLVMBuilderRef,
    exception: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMBuildCallBr(
    builder: LLVMBuilderRef,
    function_type: LLVMTypeRef,
    callee: LLVMValueRef,
    default_destination: LLVMBasicBlockRef,
    indirect_destinations: *raw mut LLVMBasicBlockRef,
    indirect_destination_count: c_uint,
    arguments: *raw mut LLVMValueRef,
    argument_count: c_uint,
    bundles: *raw mut *raw mut c_void,
    bundle_count: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMAddCase(
    switch_instruction: LLVMValueRef,
    on_value: LLVMValueRef,
    destination: LLVMBasicBlockRef,
  );
  func LLVMAddDestination(
    indirect_branch: LLVMValueRef,
    destination: LLVMBasicBlockRef,
  );
  func LLVMBuildLandingPad(
    builder: LLVMBuilderRef,
    result_type: LLVMTypeRef,
    personality_fn: LLVMValueRef,
    clause_count: c_uint,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMAddClause(
    landing_pad: LLVMValueRef,
    clause_value: LLVMValueRef,
  );
  func LLVMSetCleanup(
    landing_pad: LLVMValueRef,
    is_cleanup: LLVMBool,
  );

  // llvm-c/Core.h — attributes and call-site queries
  func LLVMGetEnumAttributeKindForName(
    name: *raw c_char,
    name_length: size_t,
  ) -> c_uint;
  func LLVMCreateEnumAttribute(
    context: LLVMContextRef,
    kind: c_uint,
    value: u64,
  ) -> LLVMAttributeRef;
  func LLVMGetEnumAttributeKind(attribute: LLVMAttributeRef) -> c_uint;
  func LLVMGetEnumAttributeValue(attribute: LLVMAttributeRef) -> u64;
  func LLVMCreateStringAttribute(
    context: LLVMContextRef,
    key: *raw c_char,
    key_length: c_uint,
    value: *raw c_char,
    value_length: c_uint,
  ) -> LLVMAttributeRef;
  func LLVMGetStringAttributeKind(
    attribute: LLVMAttributeRef,
    length: *raw mut c_uint,
  ) -> *raw c_char;
  func LLVMGetStringAttributeValue(
    attribute: LLVMAttributeRef,
    length: *raw mut c_uint,
  ) -> *raw c_char;
  func LLVMIsEnumAttribute(attribute: LLVMAttributeRef) -> LLVMBool;
  func LLVMIsStringAttribute(attribute: LLVMAttributeRef) -> LLVMBool;
  func LLVMIsTypeAttribute(attribute: LLVMAttributeRef) -> LLVMBool;
  func LLVMAddAttributeAtIndex(
    function: LLVMValueRef,
    index: LLVMAttributeIndex,
    attribute: LLVMAttributeRef,
  );
  func LLVMGetAttributeCountAtIndex(
    function: LLVMValueRef,
    index: LLVMAttributeIndex,
  ) -> c_uint;
  func LLVMGetAttributesAtIndex(
    function: LLVMValueRef,
    index: LLVMAttributeIndex,
    attributes: *raw mut LLVMAttributeRef,
  );
  func LLVMGetEnumAttributeAtIndex(
    function: LLVMValueRef,
    index: LLVMAttributeIndex,
    kind: c_uint,
  ) -> LLVMAttributeRef;
  func LLVMGetStringAttributeAtIndex(
    function: LLVMValueRef,
    index: LLVMAttributeIndex,
    key: *raw c_char,
    key_length: c_uint,
  ) -> LLVMAttributeRef;
  func LLVMRemoveEnumAttributeAtIndex(
    function: LLVMValueRef,
    index: LLVMAttributeIndex,
    kind: c_uint,
  );
  func LLVMRemoveStringAttributeAtIndex(
    function: LLVMValueRef,
    index: LLVMAttributeIndex,
    key: *raw c_char,
    key_length: c_uint,
  );
  func LLVMAddCallSiteAttribute(
    call: LLVMValueRef,
    index: LLVMAttributeIndex,
    attribute: LLVMAttributeRef,
  );
  func LLVMGetCallSiteAttributeCount(
    call: LLVMValueRef,
    index: LLVMAttributeIndex,
  ) -> c_uint;
  func LLVMGetCallSiteAttributes(
    call: LLVMValueRef,
    index: LLVMAttributeIndex,
    attributes: *raw mut LLVMAttributeRef,
  );
  func LLVMGetCallSiteEnumAttribute(
    call: LLVMValueRef,
    index: LLVMAttributeIndex,
    kind: c_uint,
  ) -> LLVMAttributeRef;
  func LLVMGetCallSiteStringAttribute(
    call: LLVMValueRef,
    index: LLVMAttributeIndex,
    key: *raw c_char,
    key_length: c_uint,
  ) -> LLVMAttributeRef;
  func LLVMRemoveCallSiteEnumAttribute(
    call: LLVMValueRef,
    index: LLVMAttributeIndex,
    kind: c_uint,
  );
  func LLVMRemoveCallSiteStringAttribute(
    call: LLVMValueRef,
    index: LLVMAttributeIndex,
    key: *raw c_char,
    key_length: c_uint,
  );
  func LLVMGetInstructionOpcode(instruction: LLVMValueRef) -> LLVMOpcode;
  func LLVMGetNumArgOperands(instruction: LLVMValueRef) -> c_uint;
  func LLVMGetCalledFunctionType(call: LLVMValueRef) -> LLVMTypeRef;

  // llvm-c/Analysis.h
  func LLVMVerifyModule(
    module: LLVMModuleRef,
    action: LLVMVerifierFailureAction,
    out_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;
  func LLVMVerifyFunction(
    function: LLVMValueRef,
    action: LLVMVerifierFailureAction,
  ) -> LLVMBool;

  // llvm-c/BitWriter.h
  func LLVMWriteBitcodeToMemoryBuffer(
    module: LLVMModuleRef,
  ) -> LLVMMemoryBufferRef;

  // llvm-c/IRReader.h
  func LLVMParseIRInContext2(
    context: LLVMContextRef,
    buffer: LLVMMemoryBufferRef,
    out_module: *raw mut LLVMModuleRef,
    out_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;

  // llvm-c/BitReader.h
  func LLVMParseBitcodeInContext2(
    context: LLVMContextRef,
    buffer: LLVMMemoryBufferRef,
    out_module: *raw mut LLVMModuleRef,
  ) -> LLVMBool;

  // llvm-c/Linker.h
  func LLVMLinkModules2(
    destination: LLVMModuleRef,
    source: LLVMModuleRef,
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
