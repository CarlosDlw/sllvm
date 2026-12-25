//! Internal LLVM module inline-assembly wrappers.
//!
//! Module inline assembly is module-level text, not a value-level inline
//! assembly expression. Setters reject interior NUL bytes before C conversion;
//! the getter copies the borrowed LLVM string into an owned Seal `String`.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// Copies the module inline assembly into an owned `String`.
///
/// A null module returns `NullHandle`. An empty module inline assembly returns
/// an empty string even when LLVM returns a null pointer for a zero length.
internal func raw_get_module_inline_asm(
  module: LLVMModuleRef,
) -> Result<String, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut length: size_t = 0usize;
  // The module is live; LLVM returns a borrowed string with the exact length.
  let pointer = unsafe {
    LLVMGetModuleInlineAsm(module, &mut length as *raw mut size_t)
  };
  if length == 0usize {
    return Result::Ok(String::new());
  }
  copy_c_string_length(pointer, length)
}

/// Replaces the module inline assembly with `text`.
///
/// An interior zero byte returns `NulInString`; an empty string clears the
/// inline assembly. LLVM may normalize non-empty text with a trailing newline.
internal func raw_set_module_inline_asm(
  module: LLVMModuleRef,
  text: *str,
) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_text = match to_c_string(text) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the validated buffer stays alive for the call.
  unsafe {
    LLVMSetModuleInlineAsm2(
      module,
      c_text.as_c_char_ptr(),
      c_text.len() as size_t,
    );
  }
  Result::Ok(())
}

/// Appends `text` to the module inline assembly.
///
/// An interior zero byte returns `NulInString`. Empty text is a no-op and does
/// not reach LLVM, so it cannot introduce a newline.
internal func raw_append_module_inline_asm(
  module: LLVMModuleRef,
  text: *str,
) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_text = match to_c_string(text) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if text.is_empty() {
    return Result::Ok(());
  }
  // The module is live and the validated buffer stays alive for the call.
  unsafe {
    LLVMAppendModuleInlineAsm(
      module,
      c_text.as_c_char_ptr(),
      c_text.len() as size_t,
    );
  }
  Result::Ok(())
}
