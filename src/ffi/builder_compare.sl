//! Internal integer and floating-point comparison wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Builds an integer comparison with a validated predicate code.
internal func raw_build_icmp(
  builder: LLVMBuilderRef,
  predicate: u32,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || lhs.is_null() || rhs.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if predicate < 32u32 || predicate > 41u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown integer comparison predicate",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and both integer operands match in type.
  ensure_built_value(unsafe {
    LLVMBuildICmp(
      builder,
      predicate as LLVMIntPredicate,
      lhs,
      rhs,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds a floating-point comparison with a validated predicate code.
internal func raw_build_fcmp(
  builder: LLVMBuilderRef,
  predicate: u32,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || lhs.is_null() || rhs.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if predicate > 15u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown floating-point comparison predicate",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and both floating operands match in type.
  ensure_built_value(unsafe {
    LLVMBuildFCmp(
      builder,
      predicate as LLVMRealPredicate,
      lhs,
      rhs,
      c_name.as_c_char_ptr(),
    )
  })
}
