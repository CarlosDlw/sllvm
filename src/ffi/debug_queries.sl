//! Internal debug metadata queries, text extraction, operand access, debug
//! location attachment, and subprogram queries.
//!
//! The wrappers validate metadata kinds and value kinds before calling LLVM.
//! They complement the LLVM 23.1 C API, which exposes only a subset of debug
//! metadata getters; structured fields that have no C getter are read from
//! LLVM's printed metadata text by the public `debug` module.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// Copies an LLVM-returned string slice, treating a null pointer with zero
/// length as an empty string and rejecting a null pointer with nonzero length.
func debug_copy_returned_string(
  pointer: *raw c_char,
  length: size_t,
) -> Result<String, Error> {
  if pointer.is_null() {
    if length == 0usize {
      return Result::Ok(String::new());
    }
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  copy_c_string_length(pointer, length)
}

/// Returns the directory of a debug file.
internal func raw_di_file_directory(
  file: LLVMMetadataRef,
) -> Result<String, Error> {
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut length: c_uint = 0u32;
  // The file is live and is a DIFile.
  let pointer = unsafe {
    LLVMDIFileGetDirectory(file, &mut length as *raw mut c_uint)
  };
  debug_copy_returned_string(pointer, length as size_t)
}

/// Returns the filename of a debug file.
internal func raw_di_file_filename(
  file: LLVMMetadataRef,
) -> Result<String, Error> {
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut length: c_uint = 0u32;
  // The file is live and is a DIFile.
  let pointer = unsafe {
    LLVMDIFileGetFilename(file, &mut length as *raw mut c_uint)
  };
  debug_copy_returned_string(pointer, length as size_t)
}

/// Returns the embedded source text of a debug file.
internal func raw_di_file_source(
  file: LLVMMetadataRef,
) -> Result<String, Error> {
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut length: c_uint = 0u32;
  // The file is live and is a DIFile.
  let pointer = unsafe {
    LLVMDIFileGetSource(file, &mut length as *raw mut c_uint)
  };
  debug_copy_returned_string(pointer, length as size_t)
}

/// Returns the file associated with a debug scope, if any.
internal func raw_di_scope_file(
  scope: LLVMMetadataRef,
) -> Result<Option<LLVMMetadataRef>, Error> {
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The scope is live and is a debug scope.
  let file = unsafe { LLVMDIScopeGetFile(scope) };
  if file.is_null() {
    return Result::Ok(Option::None);
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(Option::Some(file))
}

/// Returns the number of metadata operands in a debug metadata node.
internal func raw_di_metadata_operand_count(
  context: LLVMContextRef,
  metadata: LLVMMetadataRef,
) -> Result<usize, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_metadata_handle(metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let value = match raw_metadata_as_value(context, metadata) {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if unsafe { LLVMIsAMDNode(value) }.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a node",
    ));
  }
  let count = unsafe { LLVMGetMDNodeNumOperands(value) } as usize;
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many metadata node operands",
    ));
  }
  Result::Ok(count)
}

/// Returns the DWARF tag of a debug metadata node.
internal func raw_di_node_tag(
  metadata: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_metadata_handle(metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle is live; non-DINode metadata yields tag zero.
  Result::Ok(unsafe { LLVMGetDINodeTag(metadata) as u32 })
}

/// Returns one metadata operand of a debug metadata node, or `Option::None`
/// when the operand is null.
internal func raw_di_metadata_operand(
  context: LLVMContextRef,
  metadata: LLVMMetadataRef,
  index: usize,
) -> Result<Option<LLVMMetadataRef>, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_metadata_handle(metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let value = match raw_metadata_as_value(context, metadata) {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The value is a metadata-as-value wrapper for a live metadata handle.
  if unsafe { LLVMIsAMDNode(value) }.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a node",
    ));
  }
  let count = unsafe { LLVMGetMDNodeNumOperands(value) } as usize;
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many metadata node operands",
    ));
  }
  if index >= count {
    let message = format!("metadata operand index {} is out of bounds", index);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  let mut operands = match Vec::<LLVMValueRef>::try_with_capacity(count) {
    Result::Ok(items) => items,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut cursor = 0usize;
  while cursor < count {
    operands.push(0usize as LLVMValueRef);
    cursor += 1usize;
  }
  if count > 0usize {
    // The node is live and the vector holds `count` slots.
    unsafe {
      LLVMGetMDNodeOperands(
        value,
        operands.as_mut_ptr() as *raw mut LLVMValueRef,
      );
    }
  }
  let operand = operands[index];
  if operand.is_null() {
    return Result::Ok(Option::None);
  }
  let kind = match raw_value_kind(operand) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 23u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata operand is not a metadata value",
    ));
  }
  let metadata_operand = match raw_value_as_metadata(operand) {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(Option::Some(metadata_operand))
}

/// Returns the printed LLVM text of a metadata handle.
internal func raw_di_metadata_text(
  context: LLVMContextRef,
  metadata: LLVMMetadataRef,
) -> Result<String, Error> {
  let value = match raw_metadata_as_value(context, metadata) {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  raw_print_value_to_string(value)
}

/// Returns the source line of a subprogram.
internal func raw_di_subprogram_line(
  subprogram: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_di_kind(subprogram, DI_KIND_DI_SUBPROGRAM, "DISubprogram") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The subprogram is live and is a DISubprogram.
  Result::Ok(unsafe { LLVMDISubprogramGetLine(subprogram) as u32 })
}

/// Returns the line of a debug location.
internal func raw_di_location_line(
  location: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The location is live and is a DILocation.
  Result::Ok(unsafe { LLVMDILocationGetLine(location) as u32 })
}

/// Returns the column of a debug location.
internal func raw_di_location_column(
  location: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The location is live and is a DILocation.
  Result::Ok(unsafe { LLVMDILocationGetColumn(location) as u32 })
}

/// Returns the local scope of a debug location.
internal func raw_di_location_scope(
  location: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The location is live and is a DILocation.
  let scope = unsafe { LLVMDILocationGetScope(location) };
  if scope.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_di_local_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(scope)
}

/// Returns the inlined-at location of a debug location, if present.
internal func raw_di_location_inlined_at(
  location: LLVMMetadataRef,
) -> Result<Option<LLVMMetadataRef>, Error> {
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The location is live and is a DILocation.
  let inlined_at = unsafe { LLVMDILocationGetInlinedAt(location) };
  if inlined_at.is_null() {
    return Result::Ok(Option::None);
  }
  match require_di_kind(inlined_at, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(Option::Some(inlined_at))
}

/// Requires a local or global variable metadata handle.
func require_di_variable(variable: LLVMMetadataRef) -> Result<(), Error> {
  let kind = match require_di_metadata_kind(variable) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != DI_KIND_DI_LOCAL_VARIABLE && kind != DI_KIND_DI_GLOBAL_VARIABLE {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a DIVariable",
    ));
  }
  Result::Ok(())
}

/// Returns the file of a debug variable, if present.
internal func raw_di_variable_file(
  variable: LLVMMetadataRef,
) -> Result<Option<LLVMMetadataRef>, Error> {
  match require_di_variable(variable) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The variable is live and is a DIVariable.
  let file = unsafe { LLVMDIVariableGetFile(variable) };
  if file.is_null() {
    return Result::Ok(Option::None);
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(Option::Some(file))
}

/// Returns the scope of a debug variable.
internal func raw_di_variable_scope(
  variable: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_variable(variable) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The variable is live and is a DIVariable.
  let scope = unsafe { LLVMDIVariableGetScope(variable) };
  if scope.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(scope)
}

/// Returns the source line of a debug variable.
internal func raw_di_variable_line(
  variable: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_di_variable(variable) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The variable is live and is a DIVariable.
  Result::Ok(unsafe { LLVMDIVariableGetLine(variable) as u32 })
}

/// Returns the variable inside a global variable expression.
internal func raw_di_global_variable_expression_variable(
  expression: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_kind(
    expression,
    DI_KIND_DI_GLOBAL_VARIABLE_EXPRESSION,
    "DIGlobalVariableExpression",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The expression is live and is a DIGlobalVariableExpression.
  let variable = unsafe {
    LLVMDIGlobalVariableExpressionGetVariable(expression)
  };
  if variable.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_di_kind(variable, DI_KIND_DI_GLOBAL_VARIABLE, "DIGlobalVariable") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(variable)
}

/// Returns the expression inside a global variable expression.
internal func raw_di_global_variable_expression_expression(
  expression: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_kind(
    expression,
    DI_KIND_DI_GLOBAL_VARIABLE_EXPRESSION,
    "DIGlobalVariableExpression",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The expression is live and is a DIGlobalVariableExpression.
  let inner = unsafe {
    LLVMDIGlobalVariableExpressionGetExpression(expression)
  };
  if inner.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_di_kind(inner, DI_KIND_DI_EXPRESSION, "DIExpression") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(inner)
}

/// Returns the name of a debug type.
internal func raw_di_type_name(
  ty: LLVMMetadataRef,
) -> Result<String, Error> {
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut length: size_t = 0usize;
  // The type is live and is a debug type.
  let pointer = unsafe {
    LLVMDITypeGetName(ty, &mut length as *raw mut size_t)
  };
  debug_copy_returned_string(pointer, length)
}

/// Returns the size of a debug type in bits.
internal func raw_di_type_size_in_bits(
  ty: LLVMMetadataRef,
) -> Result<u64, Error> {
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is live and is a debug type.
  Result::Ok(unsafe { LLVMDITypeGetSizeInBits(ty) })
}

/// Returns the offset of a debug type in bits.
internal func raw_di_type_offset_in_bits(
  ty: LLVMMetadataRef,
) -> Result<u64, Error> {
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is live and is a debug type.
  Result::Ok(unsafe { LLVMDITypeGetOffsetInBits(ty) })
}

/// Returns the alignment of a debug type in bits.
internal func raw_di_type_align_in_bits(
  ty: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is live and is a debug type.
  Result::Ok(unsafe { LLVMDITypeGetAlignInBits(ty) })
}

/// Returns the source line of a debug type.
internal func raw_di_type_line(
  ty: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is live and is a debug type.
  Result::Ok(unsafe { LLVMDITypeGetLine(ty) as u32 })
}

/// Returns the flags of a debug type.
internal func raw_di_type_flags(
  ty: LLVMMetadataRef,
) -> Result<u32, Error> {
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is live and is a debug type.
  Result::Ok(unsafe { LLVMDITypeGetFlags(ty) as u32 })
}

/// Returns the debug subprogram attached to a function, if any.
internal func raw_di_get_subprogram(
  function: LLVMValueRef,
) -> Result<Option<LLVMMetadataRef>, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(function) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_FUNCTION {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a function",
    ));
  }
  // The value is live and is an LLVM function.
  let subprogram = unsafe { LLVMGetSubprogram(function) };
  if subprogram.is_null() {
    return Result::Ok(Option::None);
  }
  match require_di_kind(subprogram, DI_KIND_DI_SUBPROGRAM, "DISubprogram") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(Option::Some(subprogram))
}

/// Attaches a debug subprogram to a function.
internal func raw_di_set_subprogram(
  function: LLVMValueRef,
  subprogram: LLVMMetadataRef,
) -> Result<(), Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(function) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_FUNCTION {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a function",
    ));
  }
  match require_di_kind(subprogram, DI_KIND_DI_SUBPROGRAM, "DISubprogram") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Both the function and subprogram are live and validated.
  unsafe { LLVMSetSubprogram(function, subprogram); }
  Result::Ok(())
}

/// Returns the debug location of an instruction, if any.
internal func raw_di_instruction_debug_location(
  instruction: LLVMValueRef,
) -> Result<Option<LLVMMetadataRef>, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(instruction) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_INSTRUCTION {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not an instruction",
    ));
  }
  // The instruction is live and is an LLVM instruction.
  let location = unsafe { LLVMInstructionGetDebugLoc(instruction) };
  if location.is_null() {
    return Result::Ok(Option::None);
  }
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(Option::Some(location))
}

/// Sets or clears the debug location of an instruction.
internal func raw_di_instruction_set_debug_location(
  instruction: LLVMValueRef,
  location: LLVMMetadataRef,
) -> Result<(), Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(instruction) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_INSTRUCTION {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not an instruction",
    ));
  }
  match require_di_location_or_null(location) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The instruction is live and the location is a DILocation or null.
  unsafe { LLVMInstructionSetDebugLoc(instruction, location); }
  Result::Ok(())
}

/// Returns the current debug location of a builder, if any.
internal func raw_di_builder_current_location(
  builder: LLVMBuilderRef,
) -> Result<Option<LLVMMetadataRef>, Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is live.
  let location = unsafe { LLVMGetCurrentDebugLocation2(builder) };
  if location.is_null() {
    return Result::Ok(Option::None);
  }
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(Option::Some(location))
}

/// Sets or clears the current debug location of a builder.
internal func raw_di_builder_set_location(
  builder: LLVMBuilderRef,
  location: LLVMMetadataRef,
) -> Result<(), Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_di_location_or_null(location) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The builder is live and the location is a DILocation or null.
  unsafe { LLVMSetCurrentDebugLocation2(builder, location); }
  Result::Ok(())
}

/// Reports whether a module has at least one debug compile unit.
internal func raw_module_has_compile_unit(
  module: LLVMModuleRef,
) -> Result<bool, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let node = match raw_named_metadata(module, "llvm.dbg.cu") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match node {
    Option::None => Result::Ok(false),
    Option::Some(found) => {
      let count = match raw_named_metadata_node_operand_count(module, found) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      Result::Ok(count > 0usize)
    }
  }
}

/// Reports whether a module uses LLVM's new debug-info record format.
internal func raw_module_is_new_dbg_info_format(
  module: LLVMModuleRef,
) -> Result<bool, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live.
  Result::Ok(unsafe { LLVMIsNewDbgInfoFormat(module) } != 0)
}
