//! Internal target lookup helpers used to prove FFI linkage and initialization.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// Resolves a target triple through the initialized LLVM target registry.
///
/// The returned handle is borrowed from LLVM's process-global registry and is
/// never disposed.
internal func target_from_triple(triple: *str) -> Result<LLVMTargetRef, Error> {
  let c_triple = match to_c_string(triple) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut target: LLVMTargetRef = 0usize as *raw mut LLVMOpaqueTarget;
  let mut message: *raw mut c_char = 0usize as *raw mut c_char;
  // All out-pointers are valid stack places. The message, when written, is
  // owned by LLVM and disposed by `error_from_llvm_message`.
  let status = unsafe {
    LLVMGetTargetFromTriple(
      c_triple.as_c_char_ptr(),
      &mut target as *raw mut LLVMTargetRef,
      &mut message as *raw mut *raw mut c_char,
    )
  };
  if status != 0 {
    if !message.is_null() {
      return Result::Err(error_from_llvm_message(
        message,
        ErrorKind::InvalidArgument,
      ));
    }
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown target triple",
    ));
  }
  if target.is_null() {
    if !message.is_null() {
      let _ = take_llvm_message(message);
    }
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(target)
}

/// Returns the LLVM target name for a live target handle.
internal func target_name(target: LLVMTargetRef) -> Result<String, Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let name = unsafe { LLVMGetTargetName(target) };
  copy_c_string(name)
}
