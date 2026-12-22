//! Internal LLVM module creation, disposal, metadata, and validation wrappers.
//!
//! Modules are owned by the public `Module` wrapper and disposed exactly once
//! on drop. Metadata getters copy LLVM strings into Seal-owned `String`
//! values; setters reject interior NUL bytes before calling LLVM. Data layout
//! strings are validated through LLVM's IR parser in an isolated temporary
//! context because LLVM's C setter aborts the process on malformed layouts.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// Creates a module named `name` in `context`.
internal func raw_create_module(
  context: LLVMContextRef,
  name: *str,
) -> Result<LLVMModuleRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context is live and the name stays alive in `c_name` for the call.
  let module = unsafe {
    LLVMModuleCreateWithNameInContext(c_name.as_c_char_ptr(), context)
  };
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(module)
}

/// Disposes a live module. A null handle is ignored defensively.
internal func raw_dispose_module(module: LLVMModuleRef) {
  if !module.is_null() {
    // The handle is owned by the public wrapper and is disposed once.
    unsafe { LLVMDisposeModule(module); }
  }
}

/// Returns the context that owns `module`.
internal func raw_module_context(
  module: LLVMModuleRef,
) -> Result<LLVMContextRef, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module handle is live; LLVM returns its owning context handle.
  let context = unsafe { LLVMGetModuleContext(module) };
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(context)
}

/// Copies the module identifier into a Seal `String`.
internal func raw_get_module_identifier(
  module: LLVMModuleRef,
) -> Result<String, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut length: size_t = 0usize;
  // The module is live and the out-parameter receives the exact byte length.
  let pointer = unsafe {
    LLVMGetModuleIdentifier(module, &mut length as *raw mut size_t)
  };
  copy_c_string_length(pointer, length)
}

/// Sets the module identifier from `identifier`.
internal func raw_set_module_identifier(
  module: LLVMModuleRef,
  identifier: *str,
) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_identifier = match to_c_string(identifier) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the identifier buffer stays alive for the call.
  unsafe {
    LLVMSetModuleIdentifier(
      module,
      c_identifier.as_c_char_ptr(),
      c_identifier.len() as size_t,
    );
  }
  Result::Ok(())
}

/// Copies the module source filename into a Seal `String`.
internal func raw_get_source_filename(
  module: LLVMModuleRef,
) -> Result<String, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut length: size_t = 0usize;
  // The module is live and the out-parameter receives the exact byte length.
  let pointer = unsafe {
    LLVMGetSourceFileName(module, &mut length as *raw mut size_t)
  };
  copy_c_string_length(pointer, length)
}

/// Sets the module source filename from `name`.
internal func raw_set_source_filename(
  module: LLVMModuleRef,
  name: *str,
) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the name buffer stays alive for the call.
  unsafe {
    LLVMSetSourceFileName(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    );
  }
  Result::Ok(())
}

/// Copies the target triple into a Seal `String`.
internal func raw_get_target(module: LLVMModuleRef) -> Result<String, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live; LLVM returns a borrowed NUL-terminated triple string.
  let pointer = unsafe { LLVMGetTarget(module) };
  copy_c_string(pointer)
}

/// Sets the target triple from `triple`.
internal func raw_set_target(
  module: LLVMModuleRef,
  triple: *str,
) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_triple = match to_c_string(triple) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the triple buffer stays alive for the call.
  unsafe { LLVMSetTarget(module, c_triple.as_c_char_ptr()); }
  Result::Ok(())
}

/// Copies the data layout string into a Seal `String`.
internal func raw_get_data_layout(
  module: LLVMModuleRef,
) -> Result<String, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live; LLVM returns a borrowed NUL-terminated layout string.
  let pointer = unsafe { LLVMGetDataLayoutStr(module) };
  copy_c_string(pointer)
}

/// Sets the data layout after validating it with LLVM's own parser.
///
/// LLVM's `LLVMSetDataLayout` aborts the process on malformed input. The
/// layout is therefore parsed first in an isolated temporary context, and
/// LLVM's error text is copied into an `InvalidArgument` error on failure.
internal func raw_set_data_layout(
  module: LLVMModuleRef,
  layout: *str,
) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_layout = match to_c_string(layout) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_data_layout(layout) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The layout is validated and the module is live; the buffer stays alive
  // for the call.
  unsafe { LLVMSetDataLayout(module, c_layout.as_c_char_ptr()); }
  Result::Ok(())
}

/// Verifies `module` with LLVM's verifier and returns a typed failure.
internal func raw_verify_module(module: LLVMModuleRef) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // `LLVMReturnStatusAction` asks the verifier to return a status and an
  // owned message instead of printing to stderr or aborting the process.
  let action: LLVMVerifierFailureAction = 2u32;
  let mut message = 0usize as *raw mut c_char;
  // The module is live and the out-parameter receives an owned message on
  // failure; the caller's context diagnostics stay untouched.
  let failed = unsafe {
    LLVMVerifyModule(
      module,
      action,
      &mut message as *raw mut *raw mut c_char,
    )
  };
  if failed != 0 {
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
  Result::Ok(())
}

/// Copies `LLVMPrintModuleToString` output and disposes the LLVM allocation.
internal func raw_print_module_to_string(
  module: LLVMModuleRef,
) -> Result<String, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live; LLVM returns an owned message that
  // `take_llvm_message` copies and disposes on every path.
  let message = unsafe { LLVMPrintModuleToString(module) };
  take_llvm_message(message)
}

/// Validates a data layout string by parsing a temporary IR module.
///
/// Characters that could terminate or escape the IR string literal are
/// rejected before building the temporary text. The parse runs in a fresh
/// context, so the caller's context and diagnostics are untouched.
internal func validate_data_layout(layout: *str) -> Result<(), Error> {
  let source = layout.as_bytes();
  let mut index = 0usize;
  while index < source.len() {
    let byte = source[index];
    if byte < 0x20u8 || byte > 0x7eu8 || byte == 0x22u8 || byte == 0x5cu8 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "data layout must contain printable ASCII characters without quotes or backslashes",
      ));
    }
    index += 1usize;
  }
  let mut ir = match String::try_with_capacity(
    source.len().saturating_add(32usize),
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  match ir.try_push_str("target datalayout = \"") {
    Result::Ok(_) => {}
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  }
  match ir.try_push_str(layout) {
    Result::Ok(_) => {}
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  }
  match ir.try_push_str("\"\n") {
    Result::Ok(_) => {}
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  }
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let buffer_name = match to_c_string("sllvm-data-layout") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      raw_dispose_context(context);
      return Result::Err(error);
    }
  };
  let ir_bytes = ir.as_bytes();
  let data = (ir_bytes as *raw [u8]).data() as *raw c_char;
  let length = ir.len() as size_t;
  // The IR text buffer and name stay alive for the copy into LLVM.
  let buffer = unsafe {
    LLVMCreateMemoryBufferWithMemoryRangeCopy(
      data,
      length,
      buffer_name.as_c_char_ptr(),
    )
  };
  if buffer.is_null() {
    raw_dispose_context(context);
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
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
  unsafe { LLVMDisposeMemoryBuffer(buffer); }
  raw_dispose_module(parsed);
  raw_dispose_context(context);
  if failed != 0 {
    if !message.is_null() {
      return Result::Err(error_from_llvm_message(
        message,
        ErrorKind::InvalidArgument,
      ));
    }
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid data layout",
    ));
  }
  if !message.is_null() {
    match take_llvm_message(message) {
      Result::Ok(_) => {}
      Result::Err(_) => {}
    }
  }
  Result::Ok(())
}
