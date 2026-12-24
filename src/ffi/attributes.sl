//! Internal LLVM attribute creation, inspection, and attachment wrappers.
//!
//! The public attribute layer validates locations, kinds, context ownership,
//! and call-site targets before these wrappers run. Every wrapper still
//! checks null handles and converts Seal strings through the shared C-string
//! helper, which rejects interior NUL bytes before LLVM sees them.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::ffi::CString;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// Maximum value that fits a C `unsigned int` length or count.
const MAX_ATTRIBUTE_COUNT: usize = 4_294_967_295usize;

func ensure_attribute(attribute: LLVMAttributeRef) -> Result<LLVMAttributeRef, Error> {
  if attribute.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(attribute)
}

/// Looks up an LLVM enum attribute kind by its exact name.
internal func raw_enum_attribute_kind_for_name(
  name: *str,
) -> Result<u32, Error> {
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let kind = unsafe {
    LLVMGetEnumAttributeKindForName(c_name.as_c_char_ptr(), c_name.len() as size_t)
  };
  Result::Ok(kind as u32)
}

/// Creates a context-owned enum attribute.
internal func raw_create_enum_attribute(
  context: LLVMContextRef,
  kind: u32,
  value: u64,
) -> Result<LLVMAttributeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if kind == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown enum attribute kind",
    ));
  }
  // The context is live and `kind` is a non-zero enum attribute kind.
  ensure_attribute(unsafe {
    LLVMCreateEnumAttribute(context, kind as c_uint, value)
  })
}

/// Creates a context-owned string attribute.
internal func raw_create_string_attribute(
  context: LLVMContextRef,
  key: *str,
  value: *str,
) -> Result<LLVMAttributeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let key_length = key.as_bytes().len();
  if key_length == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "string attribute key cannot be empty",
    ));
  }
  if key_length > MAX_ATTRIBUTE_COUNT || value.as_bytes().len() > MAX_ATTRIBUTE_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "string attribute key or value is too long",
    ));
  }
  let c_key = match to_c_string(key) {
    Result::Ok(copy) => copy,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_value = match to_c_string(value) {
    Result::Ok(copy) => copy,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context is live and both C-string buffers stay alive for the call.
  ensure_attribute(unsafe {
    LLVMCreateStringAttribute(
      context,
      c_key.as_c_char_ptr(),
      c_key.len() as c_uint,
      c_value.as_c_char_ptr(),
      c_value.len() as c_uint,
    )
  })
}

/// Reports whether an attribute is an enum attribute.
internal func raw_attribute_is_enum(attribute: LLVMAttributeRef) -> bool {
  if attribute.is_null() {
    return false;
  }
  // The attribute handle is live; LLVM returns a boolean status.
  unsafe { LLVMIsEnumAttribute(attribute) != 0 }
}

/// Reports whether an attribute is a string attribute.
internal func raw_attribute_is_string(attribute: LLVMAttributeRef) -> bool {
  if attribute.is_null() {
    return false;
  }
  // The attribute handle is live; LLVM returns a boolean status.
  unsafe { LLVMIsStringAttribute(attribute) != 0 }
}

/// Reports whether an attribute is a type attribute.
internal func raw_attribute_is_type(attribute: LLVMAttributeRef) -> bool {
  if attribute.is_null() {
    return false;
  }
  // The attribute handle is live; LLVM returns a boolean status.
  unsafe { LLVMIsTypeAttribute(attribute) != 0 }
}

/// Returns the numeric kind of an enum attribute.
internal func raw_attribute_enum_kind(
  attribute: LLVMAttributeRef,
) -> Result<u32, Error> {
  if attribute.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The attribute handle is live and is an enum attribute.
  Result::Ok(unsafe { LLVMGetEnumAttributeKind(attribute) as u32 })
}

/// Returns the integer value of an enum attribute.
internal func raw_attribute_enum_value(
  attribute: LLVMAttributeRef,
) -> Result<u64, Error> {
  if attribute.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The attribute handle is live and is an enum attribute.
  Result::Ok(unsafe { LLVMGetEnumAttributeValue(attribute) })
}

/// Copies the key of a string attribute.
internal func raw_attribute_string_key(
  attribute: LLVMAttributeRef,
) -> Result<String, Error> {
  if attribute.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut length: c_uint = 0u32;
  // The attribute handle is live and the out-parameter receives its length.
  let pointer = unsafe {
    LLVMGetStringAttributeKind(attribute, &mut length as *raw mut c_uint)
  };
  copy_c_string_length(pointer, length as size_t)
}

/// Copies the value of a string attribute.
internal func raw_attribute_string_value(
  attribute: LLVMAttributeRef,
) -> Result<String, Error> {
  if attribute.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut length: c_uint = 0u32;
  // The attribute handle is live and the out-parameter receives its length.
  let pointer = unsafe {
    LLVMGetStringAttributeValue(attribute, &mut length as *raw mut c_uint)
  };
  copy_c_string_length(pointer, length as size_t)
}

/// Prepares an NUL-free attribute key and its exact byte length.
func attribute_key_c_string(key: *str) -> Result<(CString, c_uint), Error> {
  let length = key.as_bytes().len();
  if length == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "string attribute key cannot be empty",
    ));
  }
  if length > MAX_ATTRIBUTE_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "string attribute key is too long",
    ));
  }
  let c_key = match to_c_string(key) {
    Result::Ok(copy) => copy,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok((c_key, c_key.len() as c_uint))
}

/// Adds an attribute to a function, return slot, or parameter slot.
internal func raw_function_add_attribute(
  function: LLVMValueRef,
  index: u32,
  attribute: LLVMAttributeRef,
) -> Result<(), Error> {
  if function.is_null() || attribute.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both handles are live and the public layer validated the index.
  unsafe {
    LLVMAddAttributeAtIndex(function, index as LLVMAttributeIndex, attribute);
  }
  Result::Ok(())
}

/// Returns the attribute count at one function attribute index.
internal func raw_function_attribute_count(
  function: LLVMValueRef,
  index: u32,
) -> Result<usize, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The function is live and the index was validated by the public layer.
  let count = unsafe {
    LLVMGetAttributeCountAtIndex(function, index as LLVMAttributeIndex)
  };
  Result::Ok(count as usize)
}

/// Returns the attribute at `offset` in one function attribute slot.
internal func raw_function_attribute_at(
  function: LLVMValueRef,
  index: u32,
  offset: usize,
) -> Result<Option<LLVMAttributeRef>, Error> {
  let count = match raw_function_attribute_count(function, index) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if offset >= count {
    return Result::Ok(Option::None);
  }
  let mut slots = match Vec::<LLVMAttributeRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut position = 0usize;
  while position < count {
    slots.push(0usize as LLVMAttributeRef);
    position += 1usize;
  }
  // The function is live, `slots` has room for every attribute, and LLVM
  // writes exactly `count` borrowed attribute handles.
  unsafe {
    LLVMGetAttributesAtIndex(
      function,
      index as LLVMAttributeIndex,
      slots.as_mut_ptr(),
    );
  }
  Result::Ok(Option::Some(slots[offset]))
}

/// Looks up an enum attribute in a function attribute slot.
internal func raw_function_enum_attribute(
  function: LLVMValueRef,
  index: u32,
  kind: u32,
) -> Result<Option<LLVMAttributeRef>, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if kind == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown enum attribute kind",
    ));
  }
  // The function is live and `kind` is a non-zero enum attribute kind.
  let attribute = unsafe {
    LLVMGetEnumAttributeAtIndex(
      function,
      index as LLVMAttributeIndex,
      kind as c_uint,
    )
  };
  if attribute.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(attribute))
}

/// Looks up a string attribute in a function attribute slot.
internal func raw_function_string_attribute(
  function: LLVMValueRef,
  index: u32,
  key: *str,
) -> Result<Option<LLVMAttributeRef>, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let prepared = match attribute_key_c_string(key) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_key = prepared.0;
  let key_length = prepared.1;
  // The function and key buffer are live; the length is exact.
  let attribute = unsafe {
    LLVMGetStringAttributeAtIndex(
      function,
      index as LLVMAttributeIndex,
      c_key.as_c_char_ptr(),
      key_length,
    )
  };
  if attribute.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(attribute))
}

/// Removes an enum attribute from a function attribute slot.
internal func raw_function_remove_enum_attribute(
  function: LLVMValueRef,
  index: u32,
  kind: u32,
) -> Result<(), Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if kind == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown enum attribute kind",
    ));
  }
  // The function is live and the public layer validated the index.
  unsafe {
    LLVMRemoveEnumAttributeAtIndex(
      function,
      index as LLVMAttributeIndex,
      kind as c_uint,
    );
  }
  Result::Ok(())
}

/// Removes a string attribute from a function attribute slot.
internal func raw_function_remove_string_attribute(
  function: LLVMValueRef,
  index: u32,
  key: *str,
) -> Result<(), Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let prepared = match attribute_key_c_string(key) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_key = prepared.0;
  let key_length = prepared.1;
  // The function and key buffer are live; the length is exact.
  unsafe {
    LLVMRemoveStringAttributeAtIndex(
      function,
      index as LLVMAttributeIndex,
      c_key.as_c_char_ptr(),
      key_length,
    );
  }
  Result::Ok(())
}

/// Adds an attribute to a call, invoke, or callbr call-site slot.
internal func raw_call_site_add_attribute(
  call: LLVMValueRef,
  index: u32,
  attribute: LLVMAttributeRef,
) -> Result<(), Error> {
  if call.is_null() || attribute.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both handles are live and the public layer validated the call site.
  unsafe {
    LLVMAddCallSiteAttribute(call, index as LLVMAttributeIndex, attribute);
  }
  Result::Ok(())
}

/// Returns the attribute count at one call-site attribute index.
internal func raw_call_site_attribute_count(
  call: LLVMValueRef,
  index: u32,
) -> Result<usize, Error> {
  if call.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The call instruction is live and the index was validated.
  let count = unsafe {
    LLVMGetCallSiteAttributeCount(call, index as LLVMAttributeIndex)
  };
  Result::Ok(count as usize)
}

/// Returns the attribute at `offset` in one call-site attribute slot.
internal func raw_call_site_attribute_at(
  call: LLVMValueRef,
  index: u32,
  offset: usize,
) -> Result<Option<LLVMAttributeRef>, Error> {
  let count = match raw_call_site_attribute_count(call, index) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if offset >= count {
    return Result::Ok(Option::None);
  }
  let mut slots = match Vec::<LLVMAttributeRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut position = 0usize;
  while position < count {
    slots.push(0usize as LLVMAttributeRef);
    position += 1usize;
  }
  // The call instruction is live and `slots` has room for every attribute.
  unsafe {
    LLVMGetCallSiteAttributes(
      call,
      index as LLVMAttributeIndex,
      slots.as_mut_ptr(),
    );
  }
  Result::Ok(Option::Some(slots[offset]))
}

/// Looks up an enum attribute in a call-site attribute slot.
internal func raw_call_site_enum_attribute(
  call: LLVMValueRef,
  index: u32,
  kind: u32,
) -> Result<Option<LLVMAttributeRef>, Error> {
  if call.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if kind == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown enum attribute kind",
    ));
  }
  // The call instruction is live and `kind` is non-zero.
  let attribute = unsafe {
    LLVMGetCallSiteEnumAttribute(
      call,
      index as LLVMAttributeIndex,
      kind as c_uint,
    )
  };
  if attribute.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(attribute))
}

/// Looks up a string attribute in a call-site attribute slot.
internal func raw_call_site_string_attribute(
  call: LLVMValueRef,
  index: u32,
  key: *str,
) -> Result<Option<LLVMAttributeRef>, Error> {
  if call.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let prepared = match attribute_key_c_string(key) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_key = prepared.0;
  let key_length = prepared.1;
  // The call instruction and key buffer are live; the length is exact.
  let attribute = unsafe {
    LLVMGetCallSiteStringAttribute(
      call,
      index as LLVMAttributeIndex,
      c_key.as_c_char_ptr(),
      key_length,
    )
  };
  if attribute.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(attribute))
}

/// Removes an enum attribute from a call-site attribute slot.
internal func raw_call_site_remove_enum_attribute(
  call: LLVMValueRef,
  index: u32,
  kind: u32,
) -> Result<(), Error> {
  if call.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if kind == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown enum attribute kind",
    ));
  }
  // The call instruction is live and the public layer validated the index.
  unsafe {
    LLVMRemoveCallSiteEnumAttribute(
      call,
      index as LLVMAttributeIndex,
      kind as c_uint,
    );
  }
  Result::Ok(())
}

/// Removes a string attribute from a call-site attribute slot.
internal func raw_call_site_remove_string_attribute(
  call: LLVMValueRef,
  index: u32,
  key: *str,
) -> Result<(), Error> {
  if call.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let prepared = match attribute_key_c_string(key) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_key = prepared.0;
  let key_length = prepared.1;
  // The call instruction and key buffer are live; the length is exact.
  unsafe {
    LLVMRemoveCallSiteStringAttribute(
      call,
      index as LLVMAttributeIndex,
      c_key.as_c_char_ptr(),
      key_length,
    );
  }
  Result::Ok(())
}

/// Returns the parent function of a function parameter.
internal func raw_parameter_parent(
  parameter: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  if parameter.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The parameter is live and belongs to a function.
  let parent = unsafe { LLVMGetParamParent(parameter) };
  if parent.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a function parameter",
    ));
  }
  Result::Ok(parent)
}

/// Returns the zero-based index of a function parameter.
internal func raw_parameter_index(
  parameter: LLVMValueRef,
) -> Result<(LLVMValueRef, usize), Error> {
  let parent = match raw_parameter_parent(parameter) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let count = raw_function_param_count(parent);
  let mut index = 0usize;
  while index < count {
    let candidate = match raw_function_param(parent, index as u32) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if candidate as usize == parameter as usize {
      return Result::Ok((parent, index));
    }
    index += 1usize;
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "parameter does not belong to its parent function",
  ))
}

/// Returns the numeric opcode of an instruction.
internal func raw_instruction_opcode(
  instruction: LLVMValueRef,
) -> Result<u32, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The instruction is live; LLVM returns its opcode enum.
  Result::Ok(unsafe { LLVMGetInstructionOpcode(instruction) as u32 })
}

/// Returns the number of call arguments for a call-site instruction.
internal func raw_call_site_arg_count(
  call: LLVMValueRef,
) -> Result<usize, Error> {
  if call.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The call instruction is live; LLVM returns the argument count.
  Result::Ok(unsafe { LLVMGetNumArgOperands(call) } as usize)
}

/// Returns the called function type of a call-site instruction.
internal func raw_call_site_called_function_type(
  call: LLVMValueRef,
) -> Result<LLVMTypeRef, Error> {
  if call.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The call instruction is live and has a function type.
  let ty = unsafe { LLVMGetCalledFunctionType(call) };
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(ty)
}
