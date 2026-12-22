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
/// C `LLVMGlobalAliasValueKind`, a global alias in a module.
const VALUE_KIND_GLOBAL_ALIAS: LLVMValueKind = 6u32;
/// C `LLVMGlobalIFuncValueKind`, a global IFunc in a module.
const VALUE_KIND_GLOBAL_IFUNC: LLVMValueKind = 7u32;
/// C `LLVMGlobalVariableValueKind`, a global variable in a module.
const VALUE_KIND_GLOBAL_VARIABLE: LLVMValueKind = 8u32;
/// C `LLVMInstructionValueKind`, an instruction result.
const VALUE_KIND_INSTRUCTION: LLVMValueKind = 25u32;
/// C `LLVMBlockAddressValueKind`, a basic-block address constant.
const VALUE_KIND_BLOCK_ADDRESS: u32 = 9u32;
/// C `LLVMConstantExprValueKind`, a constant expression.
const VALUE_KIND_CONSTANT_EXPR: u32 = 10u32;
/// C `LLVMConstantArrayValueKind`, a constant array.
const VALUE_KIND_CONSTANT_ARRAY: u32 = 11u32;
/// C `LLVMConstantStructValueKind`, a constant struct.
const VALUE_KIND_CONSTANT_STRUCT: u32 = 12u32;
/// C `LLVMConstantVectorValueKind`, a constant vector.
const VALUE_KIND_CONSTANT_VECTOR: u32 = 13u32;
/// C `LLVMUndefValueValueKind`, an undef constant.
const VALUE_KIND_UNDEF: u32 = 14u32;
/// C `LLVMConstantAggregateZeroValueKind`, an aggregate zero constant.
const VALUE_KIND_AGGREGATE_ZERO: u32 = 15u32;
/// C `LLVMConstantDataArrayValueKind`, a data array constant.
const VALUE_KIND_CONSTANT_DATA_ARRAY: u32 = 16u32;
/// C `LLVMConstantDataVectorValueKind`, a data vector constant.
const VALUE_KIND_CONSTANT_DATA_VECTOR: u32 = 17u32;
/// C `LLVMConstantIntValueKind`, an integer constant.
const VALUE_KIND_CONSTANT_INT: u32 = 18u32;
/// C `LLVMConstantByteValueKind`, a byte constant.
const VALUE_KIND_CONSTANT_BYTE: u32 = 19u32;
/// C `LLVMConstantFPValueKind`, a floating-point constant.
const VALUE_KIND_CONSTANT_FP: u32 = 20u32;
/// C `LLVMConstantPointerNullValueKind`, a pointer null constant.
const VALUE_KIND_POINTER_NULL: u32 = 21u32;
/// C `LLVMConstantTokenNoneValueKind`, a token none constant.
const VALUE_KIND_TOKEN_NONE: u32 = 22u32;
/// C `LLVMMetadataAsValueValueKind`, metadata viewed as a value.
const VALUE_KIND_METADATA_AS_VALUE: u32 = 23u32;
/// C `LLVMInlineAsmValueKind`, an inline assembly value.
const VALUE_KIND_INLINE_ASM: u32 = 24u32;
/// C `LLVMPoisonValueValueKind`, a poison constant.
const VALUE_KIND_POISON: u32 = 26u32;
/// C `LLVMConstantTargetNoneValueKind`, a target-extension none constant.
const VALUE_KIND_TARGET_NONE: u32 = 27u32;
/// C `LLVMConstantPtrAuthValueKind`, an authenticated pointer constant.
const VALUE_KIND_PTR_AUTH: u32 = 28u32;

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

/// Returns the `LLVMValueKind` code of a live value handle.
internal func raw_value_kind(value: LLVMValueRef) -> Result<u32, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The handle is live; LLVM returns its stable value-kind enum.
  Result::Ok(unsafe { LLVMGetValueKind(value) as u32 })
}

/// Returns the context that owns a live value handle.
internal func raw_value_context(
  value: LLVMValueRef,
) -> Result<LLVMContextRef, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The handle is live; LLVM returns its owning context.
  let context = unsafe { LLVMGetValueContext(value) };
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(context)
}

/// Verifies that `value` is non-null and belongs to `context`.
internal func require_value_context(
  value: LLVMValueRef,
  context: LLVMContextRef,
) -> Result<(), Error> {
  if value.is_null() || context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let owner = match raw_value_context(value) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if owner as usize != context as usize {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM context",
    ));
  }
  Result::Ok(())
}

/// Reports whether `value` is an LLVM constant.
internal func raw_value_is_constant(value: LLVMValueRef) -> bool {
  if value.is_null() {
    return false;
  }
  // The handle is live; LLVM checks the value subtype.
  let flag = unsafe { LLVMIsConstant(value) };
  flag != 0
}

/// Copies `LLVMPrintValueToString` output and disposes the LLVM allocation.
internal func raw_print_value_to_string(
  value: LLVMValueRef,
) -> Result<String, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The value is live; LLVM returns an owned C message that
  // `take_llvm_message` copies and disposes on every path.
  let message = unsafe { LLVMPrintValueToString(value) };
  take_llvm_message(message)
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
/// Parameters, basic blocks, functions, global values, and instructions can
/// be named. Constants and other value kinds are rejected so LLVM never
/// receives a name operation outside its precondition.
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
      || kind == VALUE_KIND_GLOBAL_ALIAS
      || kind == VALUE_KIND_GLOBAL_IFUNC
      || kind == VALUE_KIND_GLOBAL_VARIABLE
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
