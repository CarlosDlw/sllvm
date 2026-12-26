//! LLVM 23.1 C declarations for debug-information construction and queries.
//!
//! Prototypes use the exact C parameter and return types from
//! `llvm-c/DebugInfo.h` and `llvm-c/Core.h`. The library link directive lives
//! in `ffi/core.sl`.

@cfg(feature("llvm_23_1"))
module ffi;

extern "c" {
  // llvm-c/DebugInfo.h — DIBuilder lifecycle
  func LLVMCreateDIBuilder(module: LLVMModuleRef) -> LLVMDIBuilderRef;
  func LLVMCreateDIBuilderDisallowUnresolved(
    module: LLVMModuleRef,
  ) -> LLVMDIBuilderRef;
  func LLVMDisposeDIBuilder(builder: LLVMDIBuilderRef);
  func LLVMDIBuilderFinalize(builder: LLVMDIBuilderRef);
  func LLVMDIBuilderFinalizeSubprogram(
    builder: LLVMDIBuilderRef,
    subprogram: LLVMMetadataRef,
  );

  // llvm-c/DebugInfo.h — files, compile units, scopes, and subprograms
  func LLVMDIBuilderCreateFile(
    builder: LLVMDIBuilderRef,
    filename: *raw c_char,
    filename_len: size_t,
    directory: *raw c_char,
    directory_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateFileWithChecksum(
    builder: LLVMDIBuilderRef,
    filename: *raw c_char,
    filename_len: size_t,
    directory: *raw c_char,
    directory_len: size_t,
    checksum_kind: LLVMChecksumKind,
    checksum: *raw c_char,
    checksum_len: size_t,
    source: *raw c_char,
    source_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateCompileUnit(
    builder: LLVMDIBuilderRef,
    language: LLVMDWARFSourceLanguage,
    file: LLVMMetadataRef,
    producer: *raw c_char,
    producer_len: size_t,
    is_optimized: LLVMBool,
    flags: *raw c_char,
    flags_len: size_t,
    runtime_version: c_uint,
    split_name: *raw c_char,
    split_name_len: size_t,
    emission_kind: LLVMDWARFEmissionKind,
    dwo_id: c_uint,
    split_debug_inlining: LLVMBool,
    debug_info_for_profiling: LLVMBool,
    sys_root: *raw c_char,
    sys_root_len: size_t,
    sdk: *raw c_char,
    sdk_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateModule(
    builder: LLVMDIBuilderRef,
    parent_scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    config_macros: *raw c_char,
    config_macros_len: size_t,
    include_path: *raw c_char,
    include_path_len: size_t,
    api_notes_file: *raw c_char,
    api_notes_file_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateNameSpace(
    builder: LLVMDIBuilderRef,
    parent_scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    export_symbols: LLVMBool,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateFunction(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    linkage_name: *raw c_char,
    linkage_name_len: size_t,
    file: LLVMMetadataRef,
    line_no: c_uint,
    ty: LLVMMetadataRef,
    is_local_to_unit: LLVMBool,
    is_definition: LLVMBool,
    scope_line: c_uint,
    flags: LLVMDIFlags,
    is_optimized: LLVMBool,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateLexicalBlock(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    file: LLVMMetadataRef,
    line: c_uint,
    column: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateLexicalBlockFile(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    file: LLVMMetadataRef,
    discriminator: c_uint,
  ) -> LLVMMetadataRef;

  // llvm-c/DebugInfo.h — imported entities
  func LLVMDIBuilderCreateImportedModuleFromNamespace(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    namespace: LLVMMetadataRef,
    file: LLVMMetadataRef,
    line: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateImportedModuleFromAlias(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    imported_entity: LLVMMetadataRef,
    file: LLVMMetadataRef,
    line: c_uint,
    elements: *raw mut LLVMMetadataRef,
    num_elements: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateImportedModuleFromModule(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    module: LLVMMetadataRef,
    file: LLVMMetadataRef,
    line: c_uint,
    elements: *raw mut LLVMMetadataRef,
    num_elements: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateImportedDeclaration(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    decl: LLVMMetadataRef,
    file: LLVMMetadataRef,
    line: c_uint,
    name: *raw c_char,
    name_len: size_t,
    elements: *raw mut LLVMMetadataRef,
    num_elements: c_uint,
  ) -> LLVMMetadataRef;

  // llvm-c/DebugInfo.h — locations, expressions, types, and variables
  func LLVMDIBuilderCreateDebugLocation(
    context: LLVMContextRef,
    line: c_uint,
    column: c_uint,
    scope: LLVMMetadataRef,
    inlined_at: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDILocationGetLine(location: LLVMMetadataRef) -> c_uint;
  func LLVMDILocationGetColumn(location: LLVMMetadataRef) -> c_uint;
  func LLVMDILocationGetScope(location: LLVMMetadataRef) -> LLVMMetadataRef;
  func LLVMDILocationGetInlinedAt(location: LLVMMetadataRef) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateExpression(
    builder: LLVMDIBuilderRef,
    addr: *raw mut u64,
    length: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateConstantValueExpression(
    builder: LLVMDIBuilderRef,
    value: u64,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateBasicType(
    builder: LLVMDIBuilderRef,
    name: *raw c_char,
    name_len: size_t,
    size_in_bits: u64,
    encoding: LLVMDWARFTypeEncoding,
    flags: LLVMDIFlags,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateSubroutineType(
    builder: LLVMDIBuilderRef,
    file: LLVMMetadataRef,
    parameter_types: *raw mut LLVMMetadataRef,
    num_parameter_types: c_uint,
    flags: LLVMDIFlags,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateGlobalVariableExpression(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    linkage: *raw c_char,
    linkage_len: size_t,
    file: LLVMMetadataRef,
    line_no: c_uint,
    ty: LLVMMetadataRef,
    local_to_unit: LLVMBool,
    expr: LLVMMetadataRef,
    decl: LLVMMetadataRef,
    align_in_bits: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateAutoVariable(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line_no: c_uint,
    ty: LLVMMetadataRef,
    always_preserve: LLVMBool,
    flags: LLVMDIFlags,
    align_in_bits: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateParameterVariable(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    arg_no: c_uint,
    file: LLVMMetadataRef,
    line_no: c_uint,
    ty: LLVMMetadataRef,
    always_preserve: LLVMBool,
    flags: LLVMDIFlags,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateLabel(
    builder: LLVMDIBuilderRef,
    context: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line_no: c_uint,
    always_preserve: LLVMBool,
  ) -> LLVMMetadataRef;

  // llvm-c/DebugInfo.h — debug records
  func LLVMDIBuilderInsertDeclareRecordBefore(
    builder: LLVMDIBuilderRef,
    storage: LLVMValueRef,
    var_info: LLVMMetadataRef,
    expr: LLVMMetadataRef,
    debug_loc: LLVMMetadataRef,
    instr: LLVMValueRef,
  ) -> LLVMDbgRecordRef;
  func LLVMDIBuilderInsertDeclareRecordAtEnd(
    builder: LLVMDIBuilderRef,
    storage: LLVMValueRef,
    var_info: LLVMMetadataRef,
    expr: LLVMMetadataRef,
    debug_loc: LLVMMetadataRef,
    block: LLVMBasicBlockRef,
  ) -> LLVMDbgRecordRef;
  func LLVMDIBuilderInsertDbgValueRecordBefore(
    builder: LLVMDIBuilderRef,
    value: LLVMValueRef,
    var_info: LLVMMetadataRef,
    expr: LLVMMetadataRef,
    debug_loc: LLVMMetadataRef,
    instr: LLVMValueRef,
  ) -> LLVMDbgRecordRef;
  func LLVMDIBuilderInsertDbgValueRecordAtEnd(
    builder: LLVMDIBuilderRef,
    value: LLVMValueRef,
    var_info: LLVMMetadataRef,
    expr: LLVMMetadataRef,
    debug_loc: LLVMMetadataRef,
    block: LLVMBasicBlockRef,
  ) -> LLVMDbgRecordRef;
  func LLVMDIBuilderInsertLabelBefore(
    builder: LLVMDIBuilderRef,
    label_info: LLVMMetadataRef,
    location: LLVMMetadataRef,
    insert_before: LLVMValueRef,
  ) -> LLVMDbgRecordRef;
  func LLVMDIBuilderInsertLabelAtEnd(
    builder: LLVMDIBuilderRef,
    label_info: LLVMMetadataRef,
    location: LLVMMetadataRef,
    insert_at_end: LLVMBasicBlockRef,
  ) -> LLVMDbgRecordRef;

  // llvm-c/DebugInfo.h — debug metadata queries
  func LLVMDIScopeGetFile(scope: LLVMMetadataRef) -> LLVMMetadataRef;
  func LLVMDIFileGetDirectory(
    file: LLVMMetadataRef,
    length: *raw mut c_uint,
  ) -> *raw c_char;
  func LLVMDIFileGetFilename(
    file: LLVMMetadataRef,
    length: *raw mut c_uint,
  ) -> *raw c_char;
  func LLVMDIFileGetSource(
    file: LLVMMetadataRef,
    length: *raw mut c_uint,
  ) -> *raw c_char;
  func LLVMDISubprogramGetLine(subprogram: LLVMMetadataRef) -> c_uint;
  func LLVMDIGlobalVariableExpressionGetVariable(
    expression: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIGlobalVariableExpressionGetExpression(
    expression: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIVariableGetFile(variable: LLVMMetadataRef) -> LLVMMetadataRef;
  func LLVMDIVariableGetScope(variable: LLVMMetadataRef) -> LLVMMetadataRef;
  func LLVMDIVariableGetLine(variable: LLVMMetadataRef) -> c_uint;
  func LLVMDITypeGetName(
    ty: LLVMMetadataRef,
    length: *raw mut size_t,
  ) -> *raw c_char;
  func LLVMDITypeGetSizeInBits(ty: LLVMMetadataRef) -> u64;
  func LLVMDITypeGetOffsetInBits(ty: LLVMMetadataRef) -> u64;
  func LLVMDITypeGetAlignInBits(ty: LLVMMetadataRef) -> u32;
  func LLVMDITypeGetLine(ty: LLVMMetadataRef) -> c_uint;
  func LLVMDITypeGetFlags(ty: LLVMMetadataRef) -> LLVMDIFlags;
  func LLVMGetDINodeTag(metadata: LLVMMetadataRef) -> u16;

  // llvm-c/DebugInfo.h — function and instruction debug attachment
  func LLVMGetSubprogram(function: LLVMValueRef) -> LLVMMetadataRef;
  func LLVMSetSubprogram(function: LLVMValueRef, subprogram: LLVMMetadataRef);
  func LLVMInstructionGetDebugLoc(instruction: LLVMValueRef) -> LLVMMetadataRef;
  func LLVMInstructionSetDebugLoc(
    instruction: LLVMValueRef,
    location: LLVMMetadataRef,
  );

  // llvm-c/Core.h — builder current debug location and debug format queries
  func LLVMGetCurrentDebugLocation2(builder: LLVMBuilderRef) -> LLVMMetadataRef;
  func LLVMSetCurrentDebugLocation2(
    builder: LLVMBuilderRef,
    location: LLVMMetadataRef,
  );
  func LLVMIsNewDbgInfoFormat(module: LLVMModuleRef) -> LLVMBool;
}
