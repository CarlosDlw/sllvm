//! Internal LLVM verification wrappers.
//!
//! Module verification already returns an owned `OutMessage`. Function
//! verification returns only a status through `LLVMVerifyFunction`: with
//! `LLVMReturnStatusAction`, LLVM suppresses the verifier diagnostic stream
//! instead of sending it to the context handler. To preserve a useful message,
//! this wrapper calls `LLVMVerifyFunction` for the function status and, only on
//! failure, calls `LLVMVerifyModule` on the owning module to copy its verifier
//! message through `OutMessage`. Neither call invokes the context diagnostic
//! handler with `LLVMReturnStatusAction`, so caller diagnostics stay unchanged.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Verifies one function with LLVM's verifier.
///
/// Null handles return `NullHandle`. A valid function returns `Ok(())`; an
/// invalid function returns `VerifyFailed` with the copied module-verifier
/// message when one is produced. The caller's diagnostic handler, payload, and
/// buffered diagnostics stay unchanged.
internal func raw_verify_function(
  function: LLVMValueRef,
  context: LLVMContextRef,
) -> Result<(), Error> {
  if function.is_null() || context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // `LLVMReturnStatusAction` asks the verifier to return a status instead of
  // printing to stderr or aborting the process.
  let action: LLVMVerifierFailureAction = 2u32;
  let failed = unsafe { LLVMVerifyFunction(function, action) };
  if failed == 0 {
    return Result::Ok(());
  }
  // The function belongs to a live module; LLVM returns that owning module.
  let module = unsafe { LLVMGetGlobalParent(function) };
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::VerifyFailed));
  }
  let mut message = 0usize as *raw mut c_char;
  // `LLVMVerifyModule` with `LLVMReturnStatusAction` returns an owned message
  // on failure without invoking the context diagnostic handler.
  let module_failed = unsafe {
    LLVMVerifyModule(
      module,
      action,
      &mut message as *raw mut *raw mut c_char,
    )
  };
  if module_failed != 0 {
    if !message.is_null() {
      return Result::Err(error_from_llvm_message(
        message,
        ErrorKind::VerifyFailed,
      ));
    }
    return Result::Err(Error::new(ErrorKind::VerifyFailed));
  }
  if !message.is_null() {
    match take_llvm_message(message) {
      Result::Ok(_) => {}
      Result::Err(_) => {}
    }
  }
  Result::Err(Error::new(ErrorKind::VerifyFailed))
}
