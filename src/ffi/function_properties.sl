//! Internal LLVM function property wrappers.
//!
//! Shared global-value properties live in `ffi/global_values.sl`; this file
//! covers calling convention, garbage-collector name, and personality.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// Requires a live LLVM function handle.
func require_function(function: LLVMValueRef) -> Result<(), Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(function) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 5u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a function",
    ));
  }
  Result::Ok(())
}

/// Returns the calling-convention code of `function`.
internal func raw_get_calling_convention(
  function: LLVMValueRef,
) -> Result<u32, Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The function is live; LLVM returns its raw calling-convention code.
  Result::Ok(unsafe { LLVMGetFunctionCallConv(function) as u32 })
}

/// Sets the calling-convention code of `function`.
internal func raw_set_calling_convention(
  function: LLVMValueRef,
  code: u32,
) -> Result<(), Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The function is live and the public enum validated the code.
  unsafe { LLVMSetFunctionCallConv(function, code as c_uint); }
  Result::Ok(())
}

/// Returns the GC strategy name of `function`, or an empty string.
internal func raw_get_gc_name(function: LLVMValueRef) -> Result<String, Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The function is live; LLVM returns a borrowed string or null.
  let pointer = unsafe { LLVMGetGC(function) };
  copy_optional_c_string(pointer)
}

/// Sets the GC strategy name of `function`; an empty string clears it.
internal func raw_set_gc_name(
  function: LLVMValueRef,
  name: *str,
) -> Result<(), Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The function is live and the name buffer stays alive for the call.
  unsafe { LLVMSetGC(function, c_name.as_c_char_ptr()); }
  Result::Ok(())
}

/// Reports whether `function` has a personality function.
internal func raw_has_personality(function: LLVMValueRef) -> Result<bool, Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The function is live; any non-zero status means a personality is set.
  let flag = unsafe { LLVMHasPersonalityFn(function) };
  Result::Ok(flag != 0)
}

/// Returns the personality function of `function`, or `Option::None`.
internal func raw_get_personality(
  function: LLVMValueRef,
) -> Result<Option<LLVMValueRef>, Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // LLVMGetPersonalityFn returns a non-null placeholder after clearing, so
  // consult LLVMHasPersonalityFn to distinguish a cleared personality.
  let has_personality = unsafe { LLVMHasPersonalityFn(function) };
  if has_personality == 0 {
    return Result::Ok(Option::None);
  }
  let personality = unsafe { LLVMGetPersonalityFn(function) };
  if personality.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(personality))
}

/// Sets the personality function of `function`.
internal func raw_set_personality(
  function: LLVMValueRef,
  personality: LLVMValueRef,
) -> Result<(), Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if personality.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_function(personality) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if raw_function_is_declaration(function) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "function declaration cannot have a personality",
    ));
  }
  match require_value_context(personality, raw_value_context(function)?) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Both functions are live and belong to the same context.
  unsafe { LLVMSetPersonalityFn(function, personality); }
  Result::Ok(())
}

/// Clears the personality function of `function`.
internal func raw_clear_personality(
  function: LLVMValueRef,
) -> Result<(), Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Passing null clears the personality in LLVM's C API.
  unsafe { LLVMSetPersonalityFn(function, 0usize as LLVMValueRef); }
  Result::Ok(())
}
