//! Internal LLVM module parsing wrappers.
//!
//! Both readers use the non-deprecated context-aware C APIs and never consume
//! the caller's memory buffer. Parsing captures LLVM diagnostics in a private
//! scoped sink so the caller's diagnostic handler, payload, and buffered
//! diagnostics stay unchanged. Parse failures return `InvalidArgument` with
//! the copied LLVM diagnostic when one is available.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Parses LLVM IR text from `buffer` into a newly owned module.
///
/// Null handles return `NullHandle`. The buffer is not consumed; on failure the
/// returned error is `InvalidArgument` with LLVM's copied diagnostic when one
/// is produced.
internal func raw_parse_ir_buffer(
  context: LLVMContextRef,
  buffer: LLVMMemoryBufferRef,
) -> Result<LLVMModuleRef, Error> {
  if context.is_null() || buffer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut capture = match DiagnosticCapture::start(context) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut parsed = 0usize as LLVMModuleRef;
  let mut message = 0usize as *raw mut c_char;
  // The context, buffer, and out-parameters are live; LLVM parses without
  // consuming the buffer and returns either a module or an owned message.
  let failed = unsafe {
    LLVMParseIRInContext2(
      context,
      buffer,
      &mut parsed as *raw mut LLVMModuleRef,
      &mut message as *raw mut *raw mut c_char,
    )
  };
  let captured = capture.finish();
  if failed != 0 {
    if !parsed.is_null() {
      raw_dispose_module(parsed);
    }
    if !message.is_null() {
      return Result::Err(error_from_llvm_message(
        message,
        ErrorKind::InvalidArgument,
      ));
    }
    match captured {
      Option::Some(text) => {
        return Result::Err(Error::from_string(ErrorKind::InvalidArgument, text));
      }
      Option::None => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "invalid IR",
        ));
      }
    }
  }
  if !message.is_null() {
    match take_llvm_message(message) {
      Result::Ok(_) => {}
      Result::Err(_) => {}
    }
  }
  if parsed.is_null() {
    match captured {
      Option::Some(text) => {
        return Result::Err(Error::from_string(ErrorKind::InvalidArgument, text));
      }
      Option::None => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "parser returned no module",
        ));
      }
    }
  }
  Result::Ok(parsed)
}

/// Parses LLVM bitcode from `buffer` into a newly owned module.
///
/// Null handles return `NullHandle`. The buffer is not consumed; on failure the
/// returned error is `InvalidArgument` with the captured LLVM diagnostic when
/// one is produced.
internal func raw_parse_bitcode_buffer(
  context: LLVMContextRef,
  buffer: LLVMMemoryBufferRef,
) -> Result<LLVMModuleRef, Error> {
  if context.is_null() || buffer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut capture = match DiagnosticCapture::start(context) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut parsed = 0usize as LLVMModuleRef;
  // The context, buffer, and out-parameter are live; LLVM reads the bitcode
  // without consuming the buffer and emits diagnostics through the context
  // handler, which is redirected to the private capture sink.
  let failed = unsafe {
    LLVMParseBitcodeInContext2(
      context,
      buffer,
      &mut parsed as *raw mut LLVMModuleRef,
    )
  };
  let captured = capture.finish();
  if failed != 0 {
    if !parsed.is_null() {
      raw_dispose_module(parsed);
    }
    match captured {
      Option::Some(text) => {
        return Result::Err(Error::from_string(ErrorKind::InvalidArgument, text));
      }
      Option::None => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "invalid bitcode",
        ));
      }
    }
  }
  if parsed.is_null() {
    match captured {
      Option::Some(text) => {
        return Result::Err(Error::from_string(ErrorKind::InvalidArgument, text));
      }
      Option::None => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "parser returned no module",
        ));
      }
    }
  }
  Result::Ok(parsed)
}
