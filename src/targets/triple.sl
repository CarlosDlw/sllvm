//! Host triple, triple normalization, and host CPU queries.
//!
//! Every helper runs the runtime version check and full target initialization
//! before calling LLVM. LLVM-owned result strings are copied into owned Seal
//! `String` values and disposed with `LLVMDisposeMessage` on every path.

module targets;

use error::Error;
use std::result::Result;
use std::string::String;

/// Returns LLVM's default target triple for the host.
///
/// The string is an owned copy; the LLVM-allocated buffer is disposed before
/// return. Invalid UTF-8 returns `ErrorKind::InvalidUtf8`.
public func host_triple() -> Result<String, Error> {
  match ensure_initialized() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_default_target_triple()
}

/// Normalizes `triple` with LLVM's target triple normalizer.
///
/// Triple syntax is validated by LLVM itself. An interior zero byte returns
/// `ErrorKind::NulInString`. An empty input is normalized by LLVM to
/// `unknown`. The result is an owned copy; the LLVM-allocated buffer is
/// disposed before return. Invalid UTF-8 returns `ErrorKind::InvalidUtf8`.
public func normalize_triple(triple: *str) -> Result<String, Error> {
  match ensure_initialized() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_normalize_target_triple(triple)
}

/// Returns LLVM's host CPU name.
///
/// An empty string is returned as LLVM reports it. The result is an owned
/// copy; the LLVM-allocated buffer is disposed before return. Invalid UTF-8
/// returns `ErrorKind::InvalidUtf8`.
public func host_cpu_name() -> Result<String, Error> {
  match ensure_initialized() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_host_cpu_name()
}

/// Returns LLVM's host CPU feature string.
///
/// An empty string is returned as LLVM reports it. The result is an owned
/// copy; the LLVM-allocated buffer is disposed before return. Invalid UTF-8
/// returns `ErrorKind::InvalidUtf8`.
public func host_cpu_features() -> Result<String, Error> {
  match ensure_initialized() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_host_cpu_features()
}
