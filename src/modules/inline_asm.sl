//! Module-level inline assembly accessors.
//!
//! Module inline assembly is a single module-level text block. The getter
//! returns an owned copy; setters reject interior NUL bytes before LLVM.

module modules;

use error::Error;
use io::validate_text_no_nul;
use std::result::Result;
use std::string::String;

impl<'ctx> Module<'ctx> {
  /// Returns this module's inline assembly as an owned `String`.
  ///
  /// An empty inline assembly returns an empty string. LLVM may normalize
  /// non-empty inline assembly with a trailing newline; the returned text is
  /// LLVM's stored text. Invalid UTF-8 returned by LLVM becomes
  /// `ErrorKind::InvalidUtf8`.
  public func inline_asm(self: *Module<'ctx>) -> Result<String, Error> {
    ffi::raw_get_module_inline_asm(self.raw_handle())
  }

  /// Replaces this module's inline assembly with `text`.
  ///
  /// An interior zero byte returns `ErrorKind::NulInString`; an empty string
  /// clears the inline assembly. LLVM may normalize non-empty text with a
  /// trailing newline. The previous inline assembly stays unchanged on error.
  public func set_inline_asm(
    self: *mut Module<'ctx>,
    text: *str,
  ) -> Result<(), Error> {
    match validate_text_no_nul(text) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_module_inline_asm(self.raw_handle(), text)
  }

  /// Appends `text` to this module's inline assembly.
  ///
  /// An interior zero byte returns `ErrorKind::NulInString`; empty text is a
  /// no-op. LLVM may normalize appended non-empty text with a separating or
  /// trailing newline. The previous inline assembly stays unchanged on error.
  public func append_inline_asm(
    self: *mut Module<'ctx>,
    text: *str,
  ) -> Result<(), Error> {
    match validate_text_no_nul(text) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_append_module_inline_asm(self.raw_handle(), text)
  }
}
