//! Internal arithmetic constant-expression constructors and size constants.
//!
//! The C API accepts float, byte, pointer, and malformed types for arithmetic
//! constant expressions and emits invalid IR. These wrappers restrict the
//! operations to integer and integer-vector constants of one matching type.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func require_integer_constant_operand(
  value: LLVMValueRef,
  context: LLVMContextRef,
) -> Result<LLVMTypeRef, Error> {
  let ty = match require_constant_in_context(value, context) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_integer_or_integer_vector(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer constant expression requires an integer or integer-vector type",
    ));
  }
  Result::Ok(ty)
}

func raw_unary_integer_expression(
  context: LLVMContextRef,
  operand: LLVMValueRef,
  operation: u32,
) -> Result<LLVMValueRef, Error> {
  match require_integer_constant_operand(operand, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The operand is a validated integer constant; `operation` selects the
  // matching LLVM constant constructor.
  let raw = unsafe {
    if operation == 0u32 {
      LLVMConstNeg(operand)
    } else if operation == 1u32 {
      LLVMConstNSWNeg(operand)
    } else {
      LLVMConstNot(operand)
    }
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a negated integer constant expression.
internal func raw_const_neg(
  context: LLVMContextRef,
  operand: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_unary_integer_expression(context, operand, 0u32)
}

/// Creates a no-signed-wrap negated integer constant expression.
internal func raw_const_nsw_neg(
  context: LLVMContextRef,
  operand: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_unary_integer_expression(context, operand, 1u32)
}

/// Creates a bitwise-not integer constant expression.
internal func raw_const_not(
  context: LLVMContextRef,
  operand: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_unary_integer_expression(context, operand, 2u32)
}

func raw_binary_integer_expression(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  operation: u32,
) -> Result<LLVMValueRef, Error> {
  let lhs_type = match require_integer_constant_operand(lhs, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let rhs_type = match require_integer_constant_operand(rhs, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if lhs_type as usize != rhs_type as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer constant expression operands must have the same type",
    ));
  }
  // Both operands are validated integer constants of one type; `operation`
  // selects the matching LLVM constant constructor.
  let raw = unsafe {
    if operation == 0u32 {
      LLVMConstAdd(lhs, rhs)
    } else if operation == 1u32 {
      LLVMConstNSWAdd(lhs, rhs)
    } else if operation == 2u32 {
      LLVMConstNUWAdd(lhs, rhs)
    } else if operation == 3u32 {
      LLVMConstSub(lhs, rhs)
    } else if operation == 4u32 {
      LLVMConstNSWSub(lhs, rhs)
    } else if operation == 5u32 {
      LLVMConstNUWSub(lhs, rhs)
    } else {
      LLVMConstXor(lhs, rhs)
    }
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates an add integer constant expression.
internal func raw_const_add(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_binary_integer_expression(context, lhs, rhs, 0u32)
}

/// Creates a no-signed-wrap add integer constant expression.
internal func raw_const_nsw_add(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_binary_integer_expression(context, lhs, rhs, 1u32)
}

/// Creates a no-unsigned-wrap add integer constant expression.
internal func raw_const_nuw_add(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_binary_integer_expression(context, lhs, rhs, 2u32)
}

/// Creates a subtract integer constant expression.
internal func raw_const_sub(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_binary_integer_expression(context, lhs, rhs, 3u32)
}

/// Creates a no-signed-wrap subtract integer constant expression.
internal func raw_const_nsw_sub(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_binary_integer_expression(context, lhs, rhs, 4u32)
}

/// Creates a no-unsigned-wrap subtract integer constant expression.
internal func raw_const_nuw_sub(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_binary_integer_expression(context, lhs, rhs, 5u32)
}

/// Creates an xor integer constant expression.
internal func raw_const_xor(
  context: LLVMContextRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  raw_binary_integer_expression(context, lhs, rhs, 6u32)
}

/// Creates an `alignof` constant expression for a sized type.
internal func raw_const_align_of(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  match require_constant_type(context, ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is sized and context-owned, so LLVM can emit its alignof value.
  let raw = unsafe { LLVMAlignOf(ty) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a `sizeof` constant expression for a sized type.
internal func raw_const_size_of(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  match require_constant_type(context, ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is sized and context-owned, so LLVM can emit its sizeof value.
  let raw = unsafe { LLVMSizeOf(ty) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}
