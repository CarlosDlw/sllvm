//! Internal extended integer arithmetic and flag wrappers.
//!
//! Public builder methods validate operand types and flag applicability before
//! these wrappers run. Every wrapper still checks null handles, rejects flag
//! combinations LLVM cannot set on the chosen opcode, and applies flags before
//! returning the built instruction.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

const INTEGER_OP_ADD: u32 = 0u32;
const INTEGER_OP_SUB: u32 = 1u32;
const INTEGER_OP_MUL: u32 = 2u32;
const INTEGER_OP_SDIV: u32 = 3u32;
const INTEGER_OP_UDIV: u32 = 4u32;
const INTEGER_OP_SHL: u32 = 5u32;
const INTEGER_OP_LSHR: u32 = 6u32;
const INTEGER_OP_ASHR: u32 = 7u32;
const INTEGER_OP_AND: u32 = 8u32;
const INTEGER_OP_OR: u32 = 9u32;
const INTEGER_OP_XOR: u32 = 10u32;

/// Sets validated flags on a freshly built integer instruction.
func apply_integer_flags(
  instruction: LLVMValueRef,
  nsw: bool,
  nuw: bool,
  exact: bool,
) {
  if nuw {
    unsafe { LLVMSetNUW(instruction, 1 as LLVMBool); }
  }
  if nsw {
    unsafe { LLVMSetNSW(instruction, 1 as LLVMBool); }
  }
  if exact {
    unsafe { LLVMSetExact(instruction, 1 as LLVMBool); }
  }
}

/// Builds an integer instruction with validated flag applicability.
internal func raw_build_integer_operation(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  operation: u32,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || lhs.is_null() || rhs.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let allows_wrap = operation == INTEGER_OP_ADD
    || operation == INTEGER_OP_SUB
    || operation == INTEGER_OP_MUL
    || operation == INTEGER_OP_SHL;
  let allows_exact = operation == INTEGER_OP_SDIV
    || operation == INTEGER_OP_UDIV
    || operation == INTEGER_OP_LSHR
    || operation == INTEGER_OP_ASHR;
  if (nsw || nuw) && !allows_wrap {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "no-wrap flag is not valid for this operation",
    ));
  }
  if exact && !allows_exact {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "exact flag is not valid for this operation",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned with validated operands; the name buffer stays
  // alive for the call. Flag setters run only on opcodes that accept them.
  let value = if operation == INTEGER_OP_ADD {
    unsafe { LLVMBuildAdd(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_SUB {
    unsafe { LLVMBuildSub(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_MUL {
    unsafe { LLVMBuildMul(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_SDIV {
    unsafe { LLVMBuildSDiv(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_UDIV {
    unsafe { LLVMBuildUDiv(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_SHL {
    unsafe { LLVMBuildShl(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_LSHR {
    unsafe { LLVMBuildLShr(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_ASHR {
    unsafe { LLVMBuildAShr(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_AND {
    unsafe { LLVMBuildAnd(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_OR {
    unsafe { LLVMBuildOr(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if operation == INTEGER_OP_XOR {
    unsafe { LLVMBuildXor(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else {
    // Invariant: `raw_build_integer_operation` is internal and every caller
    // passes one of the eleven `INTEGER_OP_*` constants handled above.
    panic("unknown integer builder operation")
  };
  let instruction = match ensure_built_value(value) {
    Result::Ok(built) => built,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  apply_integer_flags(instruction, nsw, nuw, exact);
  Result::Ok(instruction)
}

/// Builds an integer add with nsw, nuw, and exact flags.
internal func raw_build_add_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_ADD, nsw, nuw, exact,
  )
}

/// Builds an integer subtract with nsw, nuw, and exact flags.
internal func raw_build_sub_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_SUB, nsw, nuw, exact,
  )
}

/// Builds an integer multiply with nsw, nuw, and exact flags.
internal func raw_build_mul_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_MUL, nsw, nuw, exact,
  )
}

/// Builds a signed integer divide with flags.
internal func raw_build_sdiv_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_SDIV, nsw, nuw, exact,
  )
}

/// Builds an unsigned integer divide with flags.
internal func raw_build_udiv_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_UDIV, nsw, nuw, exact,
  )
}

/// Builds a shift left with flags.
internal func raw_build_shl_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_SHL, nsw, nuw, exact,
  )
}

/// Builds a logical shift right with flags.
internal func raw_build_lshr_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_LSHR, nsw, nuw, exact,
  )
}

/// Builds an arithmetic shift right with flags.
internal func raw_build_ashr_flags(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  nsw: bool,
  nuw: bool,
  exact: bool,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_ASHR, nsw, nuw, exact,
  )
}

/// Builds a bitwise and.
internal func raw_build_and(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_AND, false, false, false,
  )
}

/// Builds a bitwise or.
internal func raw_build_or(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_OR, false, false, false,
  )
}

/// Builds a bitwise xor.
internal func raw_build_xor(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_integer_operation(
    builder, lhs, rhs, name, INTEGER_OP_XOR, false, false, false,
  )
}
