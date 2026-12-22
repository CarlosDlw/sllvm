//! Internal LLVM value-kind and integer-constant wrappers.
//!
//! These helpers validate raw handles and integer type kinds before calling
//! LLVM. Typed public wrappers own the lifetime and module-ownership checks.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// C `LLVMArgumentValueKind`, an incoming function parameter.
const VALUE_KIND_ARGUMENT: LLVMValueKind = 0u32;
/// C `LLVMBasicBlockValueKind`, a basic block viewed as a value.
const VALUE_KIND_BASIC_BLOCK: LLVMValueKind = 1u32;
/// C `LLVMFunctionValueKind`, a function in a module.
const VALUE_KIND_FUNCTION: LLVMValueKind = 5u32;
/// C `LLVMInstructionValueKind`, an instruction result.
const VALUE_KIND_INSTRUCTION: LLVMValueKind = 25u32;

/// Creates an integer constant of `integer_type` from `bits`.
///
/// `sign_extend` selects LLVM's sign-extension rule for widths above 64 bits;
/// for narrower widths LLVM keeps the low bits of `bits`.
internal func raw_int_constant(
  integer_type: LLVMTypeRef,
  bits: u64,
  sign_extend: bool,
) -> Result<LLVMValueRef, Error> {
  if integer_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_integer(integer_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not an integer type",
    ));
  }
  let flag: LLVMBool = if sign_extend { 1 } else { 0 };
  // The integer type is live and belongs to a live context; `bits` is the
  // exact 64-bit payload LLVM accepts.
  let value = unsafe { LLVMConstInt(integer_type, bits, flag) };
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(value)
}

/// Reports whether `value` is an LLVM function parameter (argument).
internal func raw_value_is_argument(value: LLVMValueRef) -> bool {
  if value.is_null() {
    return false;
  }
  // The value handle is live; LLVM returns its stable value-kind enum.
  let kind = unsafe { LLVMGetValueKind(value) };
  kind == VALUE_KIND_ARGUMENT
}

/// Reports whether `value` can carry an LLVM value name.
///
/// Parameters, basic blocks, functions, and instructions can be named.
/// Constants and other value kinds are rejected so LLVM never receives a
/// name operation outside its precondition.
internal func raw_value_supports_name(
  value: LLVMValueRef,
) -> Result<bool, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The value handle is live; LLVM returns its stable value-kind enum.
  let kind = unsafe { LLVMGetValueKind(value) };
  Result::Ok(
    kind == VALUE_KIND_ARGUMENT
      || kind == VALUE_KIND_BASIC_BLOCK
      || kind == VALUE_KIND_FUNCTION
      || kind == VALUE_KIND_INSTRUCTION,
  )
}

/// Reports whether `value` is an LLVM instruction.
internal func raw_value_is_instruction(value: LLVMValueRef) -> bool {
  if value.is_null() {
    return false;
  }
  // The value handle is live; LLVM returns null for non-instructions.
  let instruction = unsafe { LLVMIsAInstruction(value) };
  !instruction.is_null()
}

/// Returns the basic block that contains `instruction`.
internal func raw_instruction_parent(
  instruction: LLVMValueRef,
) -> Result<LLVMBasicBlockRef, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !raw_value_is_instruction(instruction) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not an instruction",
    ));
  }
  // The instruction is live; LLVM returns its parent block or null when it is
  // not attached to a block.
  let parent = unsafe { LLVMGetInstructionParent(instruction) };
  if parent.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "instruction is not attached to a basic block",
    ));
  }
  Result::Ok(parent)
}
