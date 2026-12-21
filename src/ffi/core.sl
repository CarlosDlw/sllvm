//! LLVM 23.1 C declarations for version, errors, strings, buffers, and targets.
//!
//! This file is the version-specific baseline selected by the default
//! `llvm_23_1` package feature. Prototypes use the exact C parameter names and
//! types from the LLVM 23.1 headers; the link directive requests the host
//! `libLLVM` shared library.

@cfg(feature("llvm_23_1"))
module ffi;

extern "c" {
  link "LLVM";

  // llvm-c/Core.h
  func LLVMContextCreate() -> LLVMContextRef;
  func LLVMContextDispose(context: LLVMContextRef);
  func LLVMContextSetDiagnosticHandler(
    context: LLVMContextRef,
    handler: LLVMDiagnosticHandler,
    diagnostic_context: *raw mut c_void,
  );
  func LLVMContextGetDiagnosticHandler(
    context: LLVMContextRef,
  ) -> LLVMDiagnosticHandler;
  func LLVMContextGetDiagnosticContext(
    context: LLVMContextRef,
  ) -> *raw mut c_void;
  func LLVMContextSetDiscardValueNames(
    context: LLVMContextRef,
    discard: LLVMBool,
  );
  func LLVMContextShouldDiscardValueNames(context: LLVMContextRef) -> LLVMBool;
  func LLVMGetDiagInfoDescription(
    info: LLVMDiagnosticInfoRef,
  ) -> *raw mut c_char;
  func LLVMGetDiagInfoSeverity(
    info: LLVMDiagnosticInfoRef,
  ) -> LLVMDiagnosticSeverity;

  func LLVMGetVersion(
    major: *raw mut c_uint,
    minor: *raw mut c_uint,
    patch: *raw mut c_uint,
  );
  func LLVMCreateMessage(message: *raw c_char) -> *raw mut c_char;
  func LLVMDisposeMessage(message: *raw mut c_char);
  func LLVMGetBufferStart(buffer: LLVMMemoryBufferRef) -> *raw c_char;
  func LLVMGetBufferSize(buffer: LLVMMemoryBufferRef) -> size_t;
  func LLVMDisposeMemoryBuffer(buffer: LLVMMemoryBufferRef);
  func LLVMCreateMemoryBufferWithMemoryRangeCopy(
    input: *raw c_char,
    length: size_t,
    buffer_name: *raw c_char,
  ) -> LLVMMemoryBufferRef;

  // llvm-c/Error.h
  func LLVMGetErrorMessage(error: LLVMErrorRef) -> *raw mut c_char;
  func LLVMDisposeErrorMessage(message: *raw mut c_char);
  func LLVMConsumeError(error: LLVMErrorRef);
  func LLVMCreateStringError(message: *raw c_char) -> LLVMErrorRef;

  // llvm-c/TargetMachine.h
  func LLVMGetTargetFromTriple(
    triple: *raw c_char,
    target: *raw mut LLVMTargetRef,
    error_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;
  func LLVMGetTargetName(target: LLVMTargetRef) -> *raw c_char;
  func LLVMGetTargetDescription(target: LLVMTargetRef) -> *raw c_char;
}
