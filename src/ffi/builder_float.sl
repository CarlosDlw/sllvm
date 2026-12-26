//! Internal floating-point arithmetic and fast-math wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

const FLOAT_OP_ADD: u32 = 0u32;
const FLOAT_OP_SUB: u32 = 1u32;
const FLOAT_OP_MUL: u32 = 2u32;
const FLOAT_OP_DIV: u32 = 3u32;
const FLOAT_OP_REM: u32 = 4u32;

/// Applies non-empty fast-math flags to a floating-point instruction.
func apply_fast_math_flags(
  instruction: LLVMValueRef,
  flags: u32,
) -> Result<(), Error> {
  if flags == 0u32 {
    return Result::Ok(());
  }
  // The instruction is live and produced by a floating-point builder.
  let can_use = unsafe { LLVMCanValueUseFastMathFlags(instruction) };
  if can_use == 0 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "instruction does not support fast-math flags",
    ));
  }
  unsafe {
    LLVMSetFastMathFlags(instruction, flags as LLVMFastMathFlags);
  }
  Result::Ok(())
}

/// Builds a floating-point binary arithmetic instruction with flags.
internal func raw_build_float_binary(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  operation: u32,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || lhs.is_null() || rhs.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned with validated floating operands; the name
  // buffer stays alive for the call.
  let value = if operation == FLOAT_OP_ADD {
    unsafe { LLVMBuildFAdd(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == FLOAT_OP_SUB {
    unsafe { LLVMBuildFSub(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == FLOAT_OP_MUL {
    unsafe { LLVMBuildFMul(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == FLOAT_OP_DIV {
    unsafe { LLVMBuildFDiv(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == FLOAT_OP_REM {
    unsafe { LLVMBuildFRem(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else {
    // Invariant: `raw_build_float_binary` is internal and every caller passes
    // one of the five `FLOAT_OP_*` constants handled above.
    panic("unknown floating-point builder operation")
  };
  let instruction = match ensure_built_value(value) {
    Result::Ok(built) => built,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match apply_fast_math_flags(instruction, flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(instruction)
}

/// Builds a floating-point addition.
internal func raw_build_fadd(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  raw_build_float_binary(builder, lhs, rhs, name, FLOAT_OP_ADD, flags)
}

/// Builds a floating-point subtraction.
internal func raw_build_fsub(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  raw_build_float_binary(builder, lhs, rhs, name, FLOAT_OP_SUB, flags)
}

/// Builds a floating-point multiplication.
internal func raw_build_fmul(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  raw_build_float_binary(builder, lhs, rhs, name, FLOAT_OP_MUL, flags)
}

/// Builds a floating-point division.
internal func raw_build_fdiv(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  raw_build_float_binary(builder, lhs, rhs, name, FLOAT_OP_DIV, flags)
}

/// Builds a floating-point remainder.
internal func raw_build_frem(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  raw_build_float_binary(builder, lhs, rhs, name, FLOAT_OP_REM, flags)
}

/// Builds a floating-point negation with flags.
internal func raw_build_fneg(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  name: *str,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(copy) => copy,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and `value` is a floating-point value.
  let built = unsafe { LLVMBuildFNeg(builder, value, c_name.as_c_char_ptr()) };
  let instruction = match ensure_built_value(built) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match apply_fast_math_flags(instruction, flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(instruction)
}
