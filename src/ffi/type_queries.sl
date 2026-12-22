//! Internal LLVM type query wrappers.
//!
//! Each wrapper validates the handle and type kind before calling an LLVM
//! query that assumes a specific type category. Invalid kinds return a typed
//! `InvalidArgument` error instead of reaching an LLVM assertion.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Returns the bit width of an integer type.
internal func raw_integer_bit_width(
  ty: LLVMTypeRef,
) -> Result<u32, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_integer(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not an integer type",
    ));
  }
  // The handle is a live integer type; LLVM returns its bit width.
  let width = unsafe { LLVMGetIntTypeWidth(ty) as u32 };
  Result::Ok(width)
}

/// Returns the bit width of a byte type.
internal func raw_byte_bit_width(ty: LLVMTypeRef) -> Result<u32, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_byte(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a byte type",
    ));
  }
  // The handle is a live byte type; LLVM returns its bit width.
  let width = unsafe { LLVMGetByteTypeWidth(ty) as u32 };
  Result::Ok(width)
}

/// Returns the address space of a pointer type.
internal func raw_pointer_address_space(
  ty: LLVMTypeRef,
) -> Result<u32, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_pointer(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a pointer type",
    ));
  }
  // The handle is a live pointer type; LLVM returns its address space.
  let address_space = unsafe { LLVMGetPointerAddressSpace(ty) as u32 };
  Result::Ok(address_space)
}

/// Returns the element type of an array, fixed vector, or scalable vector.
internal func raw_element_type(ty: LLVMTypeRef) -> Result<LLVMTypeRef, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_sequential(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not an array or vector type",
    ));
  }
  // The handle is a live array or vector type; LLVM returns its element type.
  let element = unsafe { LLVMGetElementType(ty) };
  if element.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(element)
}

/// Returns the element count of an array type.
internal func raw_array_length(ty: LLVMTypeRef) -> Result<u64, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_array(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not an array type",
    ));
  }
  // The handle is a live array type; LLVM returns its 64-bit length.
  let length = unsafe { LLVMGetArrayLength2(ty) };
  Result::Ok(length)
}

/// Returns the element count of a fixed or scalable vector type.
internal func raw_vector_length(ty: LLVMTypeRef) -> Result<u32, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_vector(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a vector type",
    ));
  }
  // The handle is a live vector type; LLVM returns its element count.
  let length = unsafe { LLVMGetVectorSize(ty) as u32 };
  Result::Ok(length)
}

/// Returns the return type of a function type.
internal func raw_function_type_return_type(
  function_type: LLVMTypeRef,
) -> Result<LLVMTypeRef, Error> {
  if function_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_function(function_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a function type",
    ));
  }
  // The handle is a live function type; LLVM returns its return type.
  let return_type = unsafe { LLVMGetReturnType(function_type) };
  if return_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(return_type)
}
