//! Internal LLVM target-machine emission wrappers.
//!
//! Emission uses `LLVMTargetMachineEmitToMemoryBuffer` only. The path-based
//! `LLVMTargetMachineEmitToFile` is never declared or called, so file output
//! can go through `io::write_file_atomic` after a successful in-memory
//! emission. Every failure disposes any returned buffer and owns or synthesizes
//! its diagnostic message.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

extern "c" {
  // llvm-c/TargetMachine.h — object and assembly emission
  func LLVMTargetMachineEmitToMemoryBuffer(
    target_machine: LLVMTargetMachineRef,
    module: LLVMModuleRef,
    codegen: LLVMCodeGenFileType,
    error_message: *raw mut *raw mut c_char,
    out_memory_buffer: *raw mut LLVMMemoryBufferRef,
  ) -> LLVMBool;
}

/// Validates a raw `LLVMCodeGenFileType` code.
///
/// Only `LLVMAssemblyFile` (0) and `LLVMObjectFile` (1) are accepted. Other
/// codes return `ErrorKind::InvalidArgument` with
/// `codegen file type code is not supported` before LLVM is called, because
/// LLVM's C switch silently falls back to object output.
internal func validate_codegen_file_type(code: u32) -> Result<(), Error> {
  if code > 1u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "codegen file type code is not supported",
    ));
  }
  Result::Ok(())
}

/// Maps an LLVM emission error message to a typed `EmitFailed` error.
///
/// A non-null LLVM-owned message is copied and disposed with
/// `LLVMDisposeMessage`. A null message synthesizes the stable text
/// `target machine emission failed`.
func target_emission_error(message: *raw mut c_char) -> Error {
  if message.is_null() {
    return Error::with_message(
      ErrorKind::EmitFailed,
      "target machine emission failed",
    );
  }
  error_from_llvm_message(message, ErrorKind::EmitFailed)
}

/// Builds the failure for one emission call, disposing any returned buffer.
///
/// LLVM owns the error message and transfers ownership to this function
/// through `target_emission_error`; the non-null out-buffer is defensively
/// disposed here so failed calls cannot leak an allocation.
func target_machine_emission_failure(
  out_buffer: LLVMMemoryBufferRef,
  error_message: *raw mut c_char,
) -> Error {
  if !out_buffer.is_null() {
    raw_dispose_memory_buffer(out_buffer);
  }
  target_emission_error(error_message)
}

/// Emits `module` for `target_machine` into a newly owned memory buffer.
///
/// A null machine or module returns `ErrorKind::NullHandle`. Raw file kinds
/// other than 0 or 1 return `ErrorKind::InvalidArgument` before LLVM is
/// called. On success, the returned `LLVMMemoryBufferRef` is owned by the
/// caller and must be wrapped with `MemoryBuffer` or disposed with
/// `LLVMDisposeMemoryBuffer`. On failure, any non-null output buffer is
/// disposed, the LLVM error message is copied and disposed, and the result is
/// `ErrorKind::EmitFailed` (with `target machine emission failed` when LLVM
/// supplies no message).
internal func raw_target_machine_emit_to_memory_buffer(
  target_machine: LLVMTargetMachineRef,
  module: LLVMModuleRef,
  code: u32,
) -> Result<LLVMMemoryBufferRef, Error> {
  if target_machine.is_null() || module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_codegen_file_type(code) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut error_message: *raw mut c_char = 0usize as *raw mut c_char;
  let mut out_buffer: LLVMMemoryBufferRef = 0usize as LLVMMemoryBufferRef;
  // The machine and module are live, and both out-pointers are valid stack
  // places. LLVM writes an owned buffer, an owned message, or both.
  let failed = unsafe {
    LLVMTargetMachineEmitToMemoryBuffer(
      target_machine,
      module,
      code as LLVMCodeGenFileType,
      &mut error_message as *raw mut *raw mut c_char,
      &mut out_buffer as *raw mut LLVMMemoryBufferRef,
    )
  };
  if failed != 0 {
    return Result::Err(target_machine_emission_failure(
      out_buffer,
      error_message,
    ));
  }
  if !error_message.is_null() {
    match take_llvm_message(error_message) {
      Result::Ok(_) => {}
      Result::Err(_) => {}
    }
  }
  if out_buffer.is_null() {
    return Result::Err(target_emission_error(
      0usize as *raw mut c_char,
    ));
  }
  Result::Ok(out_buffer)
}
