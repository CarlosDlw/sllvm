//! Internal LLVM instruction-builder wrappers.
//!
//! The public `Builder` validates insertion points, ownership, operand types,
//! and terminator rules before these wrappers run. Every raw wrapper still
//! checks null handles and converts Seal names through the shared C-string
//! helper, which rejects interior NUL bytes before LLVM sees them.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Binary arithmetic operations supported by this builder slice.
const BINARY_ADD: u32 = 0u32;
const BINARY_SUB: u32 = 1u32;
const BINARY_MUL: u32 = 2u32;
const BINARY_SDIV: u32 = 3u32;
const BINARY_UDIV: u32 = 4u32;
const BINARY_SREM: u32 = 5u32;
const BINARY_UREM: u32 = 6u32;

func ensure_built_value(value: LLVMValueRef) -> Result<LLVMValueRef, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(value)
}

/// Creates an instruction builder bound to `context`.
internal func raw_create_builder(
  context: LLVMContextRef,
) -> Result<LLVMBuilderRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live; LLVM returns an owned builder handle or null.
  let builder = unsafe { LLVMCreateBuilderInContext(context) };
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(builder)
}

/// Disposes a live builder; null is ignored defensively.
internal func raw_dispose_builder(builder: LLVMBuilderRef) {
  if !builder.is_null() {
    // The public wrapper owns the builder and disposes it once.
    unsafe { LLVMDisposeBuilder(builder); }
  }
}

/// Positions `builder` at the end of `block`.
internal func raw_position_builder_at_end(
  builder: LLVMBuilderRef,
  block: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if builder.is_null() || block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both handles are live and belong to the same module/context.
  unsafe { LLVMPositionBuilderAtEnd(builder, block); }
  Result::Ok(())
}

/// Positions `builder` immediately before `instruction`.
internal func raw_position_builder_before(
  builder: LLVMBuilderRef,
  instruction: LLVMValueRef,
) -> Result<(), Error> {
  if builder.is_null() || instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both handles are live and the instruction belongs to the builder's module.
  unsafe { LLVMPositionBuilderBefore(builder, instruction); }
  Result::Ok(())
}

/// Clears the insertion point of `builder`.
internal func raw_clear_insertion_position(
  builder: LLVMBuilderRef,
) -> Result<(), Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder handle is live; clearing an already clear position is safe.
  unsafe { LLVMClearInsertionPosition(builder); }
  Result::Ok(())
}

/// Returns the current insertion block, or null when unpositioned.
internal func raw_builder_insert_block(
  builder: LLVMBuilderRef,
) -> LLVMBasicBlockRef {
  if builder.is_null() {
    return 0usize as LLVMBasicBlockRef;
  }
  // The builder handle is live; LLVM returns null when no position is set.
  unsafe { LLVMGetInsertBlock(builder) }
}

/// Builds a `ret void` terminator.
internal func raw_build_ret_void(
  builder: LLVMBuilderRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is live and has a validated insertion position.
  ensure_built_value(unsafe { LLVMBuildRetVoid(builder) })
}

/// Builds a `ret value` terminator.
internal func raw_build_ret(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is live with a validated position and the value belongs to
  // the builder's context.
  ensure_built_value(unsafe { LLVMBuildRet(builder, value) })
}

/// Builds an unconditional branch to `destination`.
internal func raw_build_br(
  builder: LLVMBuilderRef,
  destination: LLVMBasicBlockRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || destination.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is live with a validated position and the destination block
  // belongs to the same function.
  ensure_built_value(unsafe { LLVMBuildBr(builder, destination) })
}

/// Builds a conditional branch on `condition`.
internal func raw_build_cond_br(
  builder: LLVMBuilderRef,
  condition: LLVMValueRef,
  then_block: LLVMBasicBlockRef,
  else_block: LLVMBasicBlockRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || condition.is_null()
    || then_block.is_null()
    || else_block.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is live with a validated position; the condition is i1 and
  // both destination blocks belong to the same function.
  ensure_built_value(unsafe {
    LLVMBuildCondBr(builder, condition, then_block, else_block)
  })
}

/// Builds an `unreachable` terminator.
internal func raw_build_unreachable(
  builder: LLVMBuilderRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is live and has a validated insertion position.
  ensure_built_value(unsafe { LLVMBuildUnreachable(builder) })
}

/// Builds a call instruction with already validated argument handles.
internal func raw_build_call(
  builder: LLVMBuilderRef,
  function_type: LLVMTypeRef,
  callee: LLVMValueRef,
  arguments: *raw mut LLVMValueRef,
  argument_count: usize,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || function_type.is_null()
    || callee.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if argument_count != 0usize && arguments.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "call argument array is null",
    ));
  }
  if argument_count > 4_294_967_295usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many call arguments",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder, function type, callee, and every argument are live and
  // belong to the builder's context; `c_name` stays alive for the call.
  ensure_built_value(unsafe {
    LLVMBuildCall2(
      builder,
      function_type,
      callee,
      arguments,
      argument_count as c_uint,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds one of the supported integer binary arithmetic instructions.
internal func raw_build_binary(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
  kind: u32,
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
  // The builder has a validated position, both operands are live integers of
  // the same type, and `c_name` stays alive for the call.
  let value = if kind == BINARY_ADD {
    unsafe { LLVMBuildAdd(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if kind == BINARY_SUB {
    unsafe { LLVMBuildSub(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if kind == BINARY_MUL {
    unsafe { LLVMBuildMul(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if kind == BINARY_SDIV {
    unsafe { LLVMBuildSDiv(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if kind == BINARY_UDIV {
    unsafe { LLVMBuildUDiv(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if kind == BINARY_SREM {
    unsafe { LLVMBuildSRem(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else if kind == BINARY_UREM {
    unsafe { LLVMBuildURem(builder, lhs, rhs, c_name.as_c_char_ptr()) }
  } else {
    // Invariant: `raw_build_binary` is internal and every caller passes one of
    // the seven `BINARY_*` constants handled above.
    panic("unknown binary builder operation")
  };
  ensure_built_value(value)
}

/// Builds an integer addition.
internal func raw_build_add(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_binary(builder, lhs, rhs, name, BINARY_ADD)
}

/// Builds an integer subtraction.
internal func raw_build_sub(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_binary(builder, lhs, rhs, name, BINARY_SUB)
}

/// Builds an integer multiplication.
internal func raw_build_mul(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_binary(builder, lhs, rhs, name, BINARY_MUL)
}

/// Builds a signed integer division.
internal func raw_build_sdiv(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_binary(builder, lhs, rhs, name, BINARY_SDIV)
}

/// Builds an unsigned integer division.
internal func raw_build_udiv(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_binary(builder, lhs, rhs, name, BINARY_UDIV)
}

/// Builds a signed integer remainder.
internal func raw_build_srem(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_binary(builder, lhs, rhs, name, BINARY_SREM)
}

/// Builds an unsigned integer remainder.
internal func raw_build_urem(
  builder: LLVMBuilderRef,
  lhs: LLVMValueRef,
  rhs: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_binary(builder, lhs, rhs, name, BINARY_UREM)
}
