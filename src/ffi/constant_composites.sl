//! Internal composite, pointer-authentication, and block-address constants.
//!
//! LLVM's C composite constructors accept mismatched field and element types
//! without checking them. The wrappers validate counts, contexts, and exact
//! element types before calling LLVM so malformed constants never reach the
//! verifier or code generator.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

internal func validate_constant_values(
  context: LLVMContextRef,
  values: *raw mut LLVMValueRef,
  count: usize,
) -> Result<(), Error> {
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many constant elements",
    ));
  }
  if count == 0usize {
    return Result::Ok(());
  }
  if values.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant value array is null",
    ));
  }
  let slice: *[LLVMValueRef] = unsafe {
    raw_view((values as *raw LLVMValueRef).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    let value = slice[index];
    match require_constant_in_context(value, context) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    index += 1usize;
  }
  Result::Ok(())
}

/// Creates an anonymous literal struct constant from constant fields.
internal func raw_const_struct_literal(
  context: LLVMContextRef,
  values: *raw mut LLVMValueRef,
  count: usize,
  packed: bool,
) -> Result<LLVMValueRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_constant_values(context, values, count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_values: *raw mut LLVMValueRef = if count == 0usize {
    0usize as *raw mut LLVMValueRef
  } else {
    values
  };
  let flag: LLVMBool = if packed { 1 } else { 0 };
  // The context is live and every field is a validated constant.
  let raw = unsafe {
    LLVMConstStructInContext(context, raw_values, count as c_uint, flag)
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a constant of an existing non-opaque struct type.
internal func raw_const_named_struct(
  context: LLVMContextRef,
  struct_type: LLVMTypeRef,
  values: *raw mut LLVMValueRef,
  count: usize,
) -> Result<LLVMValueRef, Error> {
  match require_type_context(struct_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_struct(struct_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  let opaque = unsafe { LLVMIsOpaqueStruct(struct_type) };
  if opaque != 0 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "struct type is opaque",
    ));
  }
  let field_count = unsafe {
    LLVMCountStructElementTypes(struct_type) as usize
  };
  if count != field_count {
    let message = format!(
      "struct constant requires {} elements",
      field_count,
    );
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  match validate_constant_values(context, values, count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count > 0usize {
    let slice: *[LLVMValueRef] = unsafe {
      raw_view((values as *raw LLVMValueRef).with_len(count))
    };
    let mut index = 0usize;
    while index < count {
      let field_type = unsafe {
        LLVMStructGetTypeAtIndex(struct_type, index as c_uint)
      };
      let value_type = match constant_value_type(slice[index]) {
        Result::Ok(ty) => ty,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if value_type as usize != field_type as usize {
        let message = format!(
          "struct constant element type at index {} does not match",
          index,
        );
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          message.as_str(),
        ));
      }
      index += 1usize;
    }
  }
  let raw_values: *raw mut LLVMValueRef = if count == 0usize {
    0usize as *raw mut LLVMValueRef
  } else {
    values
  };
  // The non-opaque struct, context, and every field are validated.
  let raw = unsafe {
    LLVMConstNamedStruct(struct_type, raw_values, count as c_uint)
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates an array constant with `element_type` and constant elements.
internal func raw_const_array(
  context: LLVMContextRef,
  element_type: LLVMTypeRef,
  values: *raw mut LLVMValueRef,
  count: usize,
) -> Result<LLVMValueRef, Error> {
  match require_type_context(element_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_valid_array_element(element_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "array element type must be sized",
    ));
  }
  match validate_constant_values(context, values, count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count > 0usize {
    let slice: *[LLVMValueRef] = unsafe {
      raw_view((values as *raw LLVMValueRef).with_len(count))
    };
    let mut index = 0usize;
    while index < count {
      match require_constant_of_type(slice[index], context, element_type) {
        Result::Ok(_) => {}
        Result::Err(_) => {
          let message = format!(
            "array constant element type at index {} does not match",
            index,
          );
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            message.as_str(),
          ));
        }
      }
      index += 1usize;
    }
  }
  let raw_values: *raw mut LLVMValueRef = if count == 0usize {
    0usize as *raw mut LLVMValueRef
  } else {
    values
  };
  // The element type and every element are validated constants.
  let raw = unsafe {
    LLVMConstArray2(element_type, raw_values, count as u64)
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a fixed vector constant from scalar constant elements.
internal func raw_const_vector(
  context: LLVMContextRef,
  values: *raw mut LLVMValueRef,
  count: usize,
) -> Result<LLVMValueRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if count == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "vector constant requires at least one element",
    ));
  }
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many vector constant elements",
    ));
  }
  match validate_constant_values(context, values, count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let slice: *[LLVMValueRef] = unsafe {
    raw_view((values as *raw LLVMValueRef).with_len(count))
  };
  let first_type = match constant_value_type(slice[0]) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_valid_vector_element(first_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "vector element type must be an integer, floating-point, pointer, or byte type",
    ));
  }
  let mut index = 1usize;
  while index < count {
    let element_type = match constant_value_type(slice[index]) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if element_type as usize != first_type as usize {
      let message = format!(
        "vector constant element type at index {} does not match",
        index,
      );
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    index += 1usize;
  }
  // Every element is validated and shares one valid vector element type.
  let raw = unsafe {
    LLVMConstVector(values, count as c_uint)
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

func require_ptrauth_integer_constant(
  value: LLVMValueRef,
  context: LLVMContextRef,
  required_width: u32,
  error_message: *str,
) -> Result<(), Error> {
  match require_constant_in_context(value, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_INT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      error_message,
    ));
  }
  let ty = match constant_value_type(value) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let width = match raw_integer_bit_width(ty) {
    Result::Ok(bits) => bits,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if width != required_width {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      error_message,
    ));
  }
  Result::Ok(())
}

/// Creates a pointer-authentication constant with validated operand types.
internal func raw_const_pointer_auth(
  context: LLVMContextRef,
  ptr: LLVMValueRef,
  key: LLVMValueRef,
  discriminator: LLVMValueRef,
  address_discriminator: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  let ptr_type = match require_constant_in_context(ptr, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_pointer(ptr_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ptrauth pointer must have pointer type",
    ));
  }
  match require_ptrauth_integer_constant(
    key,
    context,
    32u32,
    "ptrauth key must be an i32 integer constant",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_ptrauth_integer_constant(
    discriminator,
    context,
    64u32,
    "ptrauth discriminator must be an i64 integer constant",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let addr_type = match require_constant_in_context(address_discriminator, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_pointer(addr_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ptrauth address discriminator must have pointer type",
    ));
  }
  // Every operand has the exact type required by ConstantPtrAuth::get.
  let raw = unsafe {
    LLVMConstantPtrAuth(ptr, key, discriminator, address_discriminator)
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a block-address constant for `block` owned by `function`.
internal func raw_block_address_constant(
  function: LLVMValueRef,
  block: LLVMBasicBlockRef,
) -> Result<LLVMValueRef, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let function_kind = match raw_value_kind(function) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if function_kind != 5u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a function",
    ));
  }
  let parent = match raw_block_parent_function(block) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if parent as usize != function as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "basic block does not belong to function",
    ));
  }
  // Both handles are live and the block belongs to the function.
  let raw = unsafe { LLVMBlockAddress(function, block) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

func require_block_address(value: LLVMValueRef) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_BLOCK_ADDRESS {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a block address",
    ));
  }
  Result::Ok(())
}

/// Returns the function associated with a block-address constant.
internal func raw_block_address_function(
  value: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  match require_block_address(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live block-address constant.
  let function = unsafe { LLVMGetBlockAddressFunction(value) };
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(function)
}

/// Returns the basic block associated with a block-address constant.
internal func raw_block_address_basic_block(
  value: LLVMValueRef,
) -> Result<LLVMBasicBlockRef, Error> {
  match require_block_address(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live block-address constant.
  let block = unsafe { LLVMGetBlockAddressBasicBlock(value) };
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(block)
}
