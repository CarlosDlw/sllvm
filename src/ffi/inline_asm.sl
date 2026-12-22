//! Internal inline-assembly value constructors and queries.
//!
//! Inline assembly values are context-owned values with value kind
//! `LLVMInlineAsmValueKind`. Every query checks the kind first because LLVM
//! casts unchecked to `InlineAsm`; the constructor validates the function
//! type, dialect, and strings before calling LLVM.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

func require_inline_asm(value: LLVMValueRef) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_INLINE_ASM {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not an inline assembly value",
    ));
  }
  Result::Ok(())
}

/// Creates an inline-assembly value in `context`.
internal func raw_get_inline_asm(
  context: LLVMContextRef,
  function_type: LLVMTypeRef,
  asm_string: *str,
  constraints: *str,
  has_side_effects: bool,
  is_align_stack: bool,
  dialect: u32,
  can_throw: bool,
) -> Result<LLVMValueRef, Error> {
  match require_type_context(function_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_function(function_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "inline assembly type must be a function type",
    ));
  }
  if dialect > 1u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "inline assembly dialect must be 0 (ATT) or 1 (Intel)",
    ));
  }
  let c_asm = match to_c_string(asm_string) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_constraints = match to_c_string(constraints) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let side_effects: LLVMBool = if has_side_effects { 1 } else { 0 };
  let align_stack: LLVMBool = if is_align_stack { 1 } else { 0 };
  let unwind: LLVMBool = if can_throw { 1 } else { 0 };
  // The function type is a live function type, the dialect is valid, and
  // both owned C strings stay alive for the call.
  let raw = unsafe {
    LLVMGetInlineAsm(
      function_type,
      c_asm.as_c_char_ptr(),
      c_asm.len() as size_t,
      c_constraints.as_c_char_ptr(),
      c_constraints.len() as size_t,
      side_effects,
      align_stack,
      dialect as LLVMInlineAsmDialect,
      unwind,
    )
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

func copy_inline_asm_text(
  pointer: *raw c_char,
  length: size_t,
) -> Result<String, Error> {
  if pointer.is_null() {
    if length as usize == 0usize {
      return Result::Ok(String::new());
    }
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  copy_c_string_length(pointer, length)
}

/// Returns the assembly template text of an inline-assembly value.
internal func raw_inline_asm_string(
  value: LLVMValueRef,
) -> Result<String, Error> {
  match require_inline_asm(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut length: size_t = 0usize;
  // The value is a live inline-assembly value.
  let pointer = unsafe {
    LLVMGetInlineAsmAsmString(value, &mut length as *raw mut size_t)
  };
  copy_inline_asm_text(pointer, length)
}

/// Returns the constraint text of an inline-assembly value.
internal func raw_inline_asm_constraints(
  value: LLVMValueRef,
) -> Result<String, Error> {
  match require_inline_asm(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut length: size_t = 0usize;
  // The value is a live inline-assembly value.
  let pointer = unsafe {
    LLVMGetInlineAsmConstraintString(value, &mut length as *raw mut size_t)
  };
  copy_inline_asm_text(pointer, length)
}

/// Returns the dialect code of an inline-assembly value.
internal func raw_inline_asm_dialect(value: LLVMValueRef) -> Result<u32, Error> {
  match require_inline_asm(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live inline-assembly value.
  Result::Ok(unsafe { LLVMGetInlineAsmDialect(value) as u32 })
}

/// Returns the function type of an inline-assembly value.
internal func raw_inline_asm_function_type(
  value: LLVMValueRef,
) -> Result<LLVMTypeRef, Error> {
  match require_inline_asm(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live inline-assembly value.
  let ty = unsafe { LLVMGetInlineAsmFunctionType(value) };
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(ty)
}

/// Reports whether the inline-assembly value has side effects.
internal func raw_inline_asm_has_side_effects(
  value: LLVMValueRef,
) -> Result<bool, Error> {
  match require_inline_asm(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let flag = unsafe { LLVMGetInlineAsmHasSideEffects(value) };
  Result::Ok(flag != 0)
}

/// Reports whether the inline-assembly value needs an aligned stack.
internal func raw_inline_asm_needs_aligned_stack(
  value: LLVMValueRef,
) -> Result<bool, Error> {
  match require_inline_asm(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let flag = unsafe { LLVMGetInlineAsmNeedsAlignedStack(value) };
  Result::Ok(flag != 0)
}

/// Reports whether the inline-assembly value can unwind.
internal func raw_inline_asm_can_unwind(
  value: LLVMValueRef,
) -> Result<bool, Error> {
  match require_inline_asm(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let flag = unsafe { LLVMGetInlineAsmCanUnwind(value) };
  Result::Ok(flag != 0)
}
