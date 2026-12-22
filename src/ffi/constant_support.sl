//! Shared validation and byte-copy helpers for constant FFI wrappers.
//!
//! LLVM's C constant constructors assume their operands have already passed
//! C++ type preconditions. In this build those preconditions are not checked
//! and wrong kinds can build corrupt IR or abort. Every constructor therefore
//! validates ownership, kind, and operand relationships here before calling
//! LLVM.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

/// Maximum value that fits a C `unsigned int` count.
const MAX_CONSTANT_COUNT: usize = 4_294_967_295usize;

/// Returns the type of a live value after checking the handle.
internal func constant_value_type(value: LLVMValueRef) -> Result<LLVMTypeRef, Error> {
  raw_value_type(value)
}

/// Validates that `value` is a non-null LLVM constant.
internal func require_constant_value(value: LLVMValueRef) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !raw_value_is_constant(value) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a constant",
    ));
  }
  Result::Ok(())
}

/// Validates a type used to form a scalar or aggregate constant.
internal func require_constant_type(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<(), Error> {
  match require_type_context(ty, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_sized(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type must be sized to form a constant",
    ));
  }
  Result::Ok(())
}

/// Reports whether `ty` is any LLVM floating-point type.
internal func type_is_floating(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  let kind = type_kind(ty);
  kind == KIND_HALF
    || kind == KIND_BFLOAT
    || kind == KIND_FLOAT
    || kind == KIND_DOUBLE
    || kind == KIND_X86_FP80
    || kind == KIND_FP128
    || kind == KIND_PPC_FP128
}

/// Reports whether `ty` is a fixed or scalable vector of integers.
internal func type_is_integer_vector(ty: LLVMTypeRef) -> bool {
  if !type_is_vector(ty) {
    return false;
  }
  // The handle is a live vector type; LLVM returns its element type.
  let element = unsafe { LLVMGetElementType(ty) };
  type_is_integer(element)
}

/// Reports whether `ty` is an integer or a vector of integers.
internal func type_is_integer_or_integer_vector(ty: LLVMTypeRef) -> bool {
  type_is_integer(ty) || type_is_integer_vector(ty)
}

/// Reports whether `ty` is a pointer or a vector of pointers.
internal func type_is_pointer_vector(ty: LLVMTypeRef) -> bool {
  if !type_is_vector(ty) {
    return false;
  }
  // The handle is a live vector type; LLVM returns its element type.
  let element = unsafe { LLVMGetElementType(ty) };
  type_is_pointer(element)
}

/// Reports whether `ty` is a pointer or a vector of pointers.
internal func type_is_pointer_or_pointer_vector(ty: LLVMTypeRef) -> bool {
  type_is_pointer(ty) || type_is_pointer_vector(ty)
}

/// Reports whether `ty` is a fixed vector (not scalable).
internal func type_is_fixed_vector(ty: LLVMTypeRef) -> bool {
  !ty.is_null() && type_kind(ty) == KIND_VECTOR
}

/// Reports whether `ty` is a scalable vector.
internal func type_is_scalable_vector_type(ty: LLVMTypeRef) -> bool {
  !ty.is_null() && type_kind(ty) == KIND_SCALABLE_VECTOR
}

/// Returns the element type of a vector type.
internal func vector_element_type(ty: LLVMTypeRef) -> LLVMTypeRef {
  if !type_is_vector(ty) {
    return 0usize as LLVMTypeRef;
  }
  // The handle is a live vector type; LLVM returns its element type.
  unsafe { LLVMGetElementType(ty) }
}

/// Returns the vector length of a vector type, or zero for other types.
internal func vector_count(ty: LLVMTypeRef) -> u32 {
  if !type_is_vector(ty) {
    return 0u32;
  }
  // The handle is a live vector type; LLVM returns its element count.
  unsafe { LLVMGetVectorSize(ty) as u32 }
}

/// Reports whether two types have the same scalar-or-vector shape.
///
/// Two scalars match; two vectors match only when both are fixed or both are
/// scalable and have the same element count.
internal func vector_shapes_match(left: LLVMTypeRef, right: LLVMTypeRef) -> bool {
  let left_vector = type_is_vector(left);
  let right_vector = type_is_vector(right);
  if left_vector != right_vector {
    return false;
  }
  if !left_vector {
    return true;
  }
  if type_is_scalable_vector_type(left) != type_is_scalable_vector_type(right) {
    return false;
  }
  vector_count(left) == vector_count(right)
}

/// Copies exactly `length` bytes from `pointer` into an owned vector.
internal func copy_constant_bytes(
  pointer: *raw c_char,
  length: size_t,
) -> Result<Vec<u8>, Error> {
  let count = length as usize;
  let mut output = match Vec::<u8>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  if count == 0usize {
    return Result::Ok(output);
  }
  if pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The pointer covers exactly `count` readable bytes for this call.
  let bytes: *[u8] = unsafe {
    raw_view((pointer as *raw u8).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    output.push(bytes[index]);
    index += 1usize;
  }
  Result::Ok(output)
}

/// Validates that `value` is a constant in `context` and returns its type.
internal func require_constant_in_context(
  value: LLVMValueRef,
  context: LLVMContextRef,
) -> Result<LLVMTypeRef, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_value_context(value, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  constant_value_type(value)
}

/// Validates that `value` is a constant in `context` with the expected type.
internal func require_constant_of_type(
  value: LLVMValueRef,
  context: LLVMContextRef,
  expected: LLVMTypeRef,
) -> Result<(), Error> {
  let actual = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if actual as usize != expected as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant type does not match",
    ));
  }
  Result::Ok(())
}
