//! Shared validation for metadata names and keys.
//!
//! LLVM metadata kind names and named-metadata names use the IR spelling
//! without the leading `!`. Empty names and keys are rejected before LLVM is
//! called, and interior zero bytes are rejected by `to_c_string`.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::ffi::CString;
use std::result::Result;

/// Validates a metadata name or key and converts it to a C string.
///
/// `label` names the value in the diagnostic message. The name must be
/// non-empty and must not start with `!`; embedded NUL bytes return
/// `ErrorKind::NulInString`.
func metadata_name_c_string(value: *str, label: *str) -> Result<CString, Error> {
  let bytes = value.as_bytes();
  if bytes.len() == 0usize {
    let message = format!("{} must not be empty", label);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  if bytes[0] == 33u8 {
    let message = format!("{} must not start with '!'", label);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  to_c_string(value)
}
