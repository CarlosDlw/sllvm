//! Module parsing constructors for IR text and LLVM bitcode.
//!
//! Parsed modules borrow the supplied context, use the non-deprecated
//! context-aware LLVM readers, and never consume the input memory buffer.
//! Invalid IR or bitcode returns `InvalidArgument` with the copied parse
//! diagnostic; caller diagnostics stay untouched.

module modules;

use context::Context;
use error::Error;
use io::MemoryBuffer;
use io::validate_text_no_nul;
use std::result::Result;

impl<'ctx> Module<'ctx> {
  /// Parses textual LLVM IR into a new module associated with `context`.
  ///
  /// The IR text is copied into an internal memory buffer named
  /// `sllvm-parse-ir`; the parsed module identifier starts as that buffer name
  /// while the IR's `source_filename` is preserved when present. An interior
  /// zero byte in `ir` returns `ErrorKind::NulInString`; invalid IR returns
  /// `ErrorKind::InvalidArgument` with LLVM's copied parser message when one
  /// is available. Caller diagnostics stay unchanged.
  public func parse_ir(
    context: *'ctx Context,
    ir: *str,
  ) -> Result<Module<'ctx>, Error> {
    match validate_text_no_nul(ir) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let buffer = match MemoryBuffer::from_bytes(ir.as_bytes(), "sllvm-parse-ir") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Module::parse_ir_buffer(context, &buffer)
  }

  /// Parses textual LLVM IR read from `path` into a new module.
  ///
  /// An empty path returns `ErrorKind::InvalidArgument`; an interior zero byte
  /// returns `ErrorKind::NulInString`; an unreadable or missing file returns
  /// `ErrorKind::IoFailed`. The parsed module identifier starts as the file
  /// path used by LLVM's file-backed memory buffer. Invalid IR returns
  /// `ErrorKind::InvalidArgument` with the copied parse diagnostic; caller
  /// diagnostics stay unchanged.
  public func parse_ir_file(
    context: *'ctx Context,
    path: *str,
  ) -> Result<Module<'ctx>, Error> {
    let buffer = match MemoryBuffer::from_file(path) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Module::parse_ir_buffer(context, &buffer)
  }

  /// Parses textual LLVM IR from a borrowed [`MemoryBuffer`].
  ///
  /// The buffer is not consumed and only needs to stay live for this call.
  /// The parsed module identifier starts as the buffer name. Invalid IR
  /// returns `ErrorKind::InvalidArgument` with LLVM's copied parser message
  /// when one is available. Caller diagnostics stay unchanged.
  public func parse_ir_buffer(
    context: *'ctx Context,
    buffer: *MemoryBuffer,
  ) -> Result<Module<'ctx>, Error> {
    let raw = match ffi::raw_parse_ir_buffer(
      context.raw_handle(),
      buffer.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Module::from_owned_raw(context, raw)
  }

  /// Parses LLVM bitcode bytes into a new module associated with `context`.
  ///
  /// Arbitrary bytes, including empty input and embedded zero bytes, are
  /// copied into an internal memory buffer named `sllvm-parse-bitcode`; the
  /// parsed module identifier starts as that buffer name. Truncated or invalid
  /// bitcode returns `ErrorKind::InvalidArgument` with the captured LLVM
  /// diagnostic when one is available. Caller diagnostics stay unchanged.
  public func parse_bitcode(
    context: *'ctx Context,
    bytes: *[u8],
  ) -> Result<Module<'ctx>, Error> {
    let buffer = match MemoryBuffer::from_bytes(bytes, "sllvm-parse-bitcode") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Module::parse_bitcode_buffer(context, &buffer)
  }

  /// Parses LLVM bitcode read from `path` into a new module.
  ///
  /// An empty path returns `ErrorKind::InvalidArgument`; an interior zero byte
  /// returns `ErrorKind::NulInString`; an unreadable or missing file returns
  /// `ErrorKind::IoFailed`. The parsed module identifier starts as the file
  /// path used by LLVM's file-backed memory buffer. Invalid bitcode returns
  /// `ErrorKind::InvalidArgument` with the captured diagnostic when one is
  /// available. Caller diagnostics stay unchanged.
  public func parse_bitcode_file(
    context: *'ctx Context,
    path: *str,
  ) -> Result<Module<'ctx>, Error> {
    let buffer = match MemoryBuffer::from_file(path) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Module::parse_bitcode_buffer(context, &buffer)
  }

  /// Parses LLVM bitcode from a borrowed [`MemoryBuffer`].
  ///
  /// The buffer is not consumed and only needs to stay live for this call.
  /// The parsed module identifier starts as the buffer name. Invalid bitcode
  /// returns `ErrorKind::InvalidArgument` with the captured LLVM diagnostic
  /// when one is available. Caller diagnostics stay unchanged.
  public func parse_bitcode_buffer(
    context: *'ctx Context,
    buffer: *MemoryBuffer,
  ) -> Result<Module<'ctx>, Error> {
    let raw = match ffi::raw_parse_bitcode_buffer(
      context.raw_handle(),
      buffer.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Module::from_owned_raw(context, raw)
  }
}
