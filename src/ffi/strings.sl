//! Safe internal conversions across the Seal/C string and LLVM error boundary.
//!
//! Every LLVM-owned message is wrapped in an `OwnedMessage` as soon as it is
//! received, so it is disposed by the matching LLVM disposer on success and on
//! every error path. Seal strings are copied into `CString` buffers only after
//! rejecting an interior zero byte; C never frees a Seal allocation.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::ffi::CStr;
use std::ffi::CString;
use std::ffi::CStringError;
use std::result::Result;
use std::str::Utf8Error;
use std::str::from_utf8_checked;
use std::string::String;

/// The LLVM disposer that owns a returned C message.
enum MessageDisposer {
  /// `LLVMDisposeMessage`, used by core and target APIs.
  DisposeMessage,
  /// `LLVMDisposeErrorMessage`, used by `LLVMGetErrorMessage`.
  DisposeErrorMessage,
}

impl Copy for MessageDisposer {}

/// Owns one LLVM-allocated C message and disposes it exactly once.
struct OwnedMessage {
  pointer: *raw mut c_char,
  disposer: MessageDisposer,
}

impl Drop for OwnedMessage {
  func drop(self: *mut OwnedMessage) {
    if !(*self).pointer.is_null() {
      unsafe {
        match (*self).disposer {
          MessageDisposer::DisposeMessage => {
            LLVMDisposeMessage((*self).pointer);
          }
          MessageDisposer::DisposeErrorMessage => {
            LLVMDisposeErrorMessage((*self).pointer);
          }
        }
      }
    }
  }
}

/// Copies a NUL-terminated C string into a Seal `String`.
///
/// The C string is borrowed: this function does not dispose `pointer`.
///
/// # Safety
///
/// `pointer` must be a readable NUL-terminated C string for the duration of
/// the call. A null pointer is rejected before it is dereferenced.
internal func copy_c_string(pointer: *raw c_char) -> Result<String, Error> {
  if pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_string = unsafe { CStr::from_ptr(pointer as *raw u8) };
  match c_string.to_str() {
    Result::Ok(text) => match String::from_str(text) {
      Result::Ok(copy) => Result::Ok(copy),
      Result::Err(_) => Result::Err(Error::new(ErrorKind::AllocationFailed)),
    },
    Result::Err(error) => Result::Err(utf8_error(error)),
  }
}

/// Copies `length` bytes of a C string into a Seal `String`.
///
/// The C string is borrowed: this function does not dispose `pointer`. The
/// exact byte length is honored, so the copied string may contain embedded
/// NUL bytes. A null pointer is rejected with `NullHandle`; invalid UTF-8
/// returns `InvalidUtf8` with the first invalid byte position.
///
/// # Safety
///
/// `pointer` must be a readable buffer of `length` initialized bytes for the
/// duration of the call.
internal func copy_c_string_length(
  pointer: *raw c_char,
  length: size_t,
) -> Result<String, Error> {
  if pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let count = length as usize;
  // The pointer covers exactly `count` readable bytes and stays live for the
  // duration of this call.
  let bytes: *[u8] = unsafe { raw_view((pointer as *raw u8).with_len(count)) };
  match from_utf8_checked(bytes) {
    Result::Ok(text) => match String::from_str(text) {
      Result::Ok(copy) => Result::Ok(copy),
      Result::Err(_) => Result::Err(Error::new(ErrorKind::AllocationFailed)),
    },
    Result::Err(error) => Result::Err(utf8_error(error)),
  }
}

/// Converts a validated Seal string into a NUL-terminated C string.
///
/// An interior zero byte is `NulInString`; an allocation failure is
/// `AllocationFailed`. The returned `CString` owns a Seal allocation and must
/// stay alive for every C call that borrows its pointer.
internal func to_c_string(value: *str) -> Result<CString, Error> {
  match CString::try_new(value) {
    Result::Ok(text) => Result::Ok(text),
    Result::Err(error) => match error {
      CStringError::InteriorNul(nul) => {
        let message = format!(
          "interior zero byte at position {}",
          nul.position() as usize,
        );
        Result::Err(Error::with_message(ErrorKind::NulInString, message.as_str()))
      }
      CStringError::Allocation(_) => {
        Result::Err(Error::new(ErrorKind::AllocationFailed))
      }
    },
  }
}

/// Copies an LLVM message and disposes it with `LLVMDisposeMessage`.
internal func take_llvm_message(pointer: *raw mut c_char) -> Result<String, Error> {
  take_owned_message(pointer, MessageDisposer::DisposeMessage)
}

/// Copies an LLVM error message and disposes it with
/// `LLVMDisposeErrorMessage`.
internal func take_llvm_error_message(
  pointer: *raw mut c_char,
) -> Result<String, Error> {
  take_owned_message(pointer, MessageDisposer::DisposeErrorMessage)
}

/// Consumes an owned LLVM error and converts it to a Seal `Error`.
///
/// A null error reference means the LLVM operation succeeded, so calling this
/// with a null reference is a misuse and returns `NullHandle`. A non-null
/// reference is always consumed, including when its message is not valid
/// UTF-8.
internal func error_from_llvm_ref(reference: LLVMErrorRef) -> Error {
  if reference.is_null() {
    return Error::new(ErrorKind::NullHandle);
  }
  let message = unsafe { LLVMGetErrorMessage(reference) };
  match take_llvm_error_message(message) {
    Result::Ok(text) => Error::from_string(ErrorKind::LlvmMessage, text),
    Result::Err(error) => error,
  }
}

/// Consumes an owned JIT error and converts it to a typed Seal `Error`.
///
/// The error kind is `JitDuplicateSymbol` when LLVM's diagnostic reports a
/// duplicate definition, and `fallback_kind` otherwise. The LLVM error is
/// always consumed, including when its text is invalid UTF-8.
internal func error_from_jit_ref(
  reference: LLVMErrorRef,
  fallback_kind: ErrorKind,
) -> Error {
  if reference.is_null() {
    return Error::new(ErrorKind::NullHandle);
  }
  let message = unsafe { LLVMGetErrorMessage(reference) };
  match take_llvm_error_message(message) {
    Result::Ok(text) => {
      let kind = if jit_message_indicates_duplicate(text.as_str()) {
        ErrorKind::JitDuplicateSymbol
      } else {
        fallback_kind
      };
      Error::from_string(kind, text)
    }
    Result::Err(error) => error,
  }
}

/// Reports whether an LLVM JIT diagnostic describes a duplicate definition.
func jit_message_indicates_duplicate(message: *str) -> bool {
  message.contains("uplicate")
    || message.contains("already defined")
    || message.contains("already exists")
    || message.contains("redefinition")
}

/// Copies and disposes an LLVM message produced by an OutMessage parameter and
/// wraps it in an `Error` of `kind`.
internal func error_from_llvm_message(
  message: *raw mut c_char,
  kind: ErrorKind,
) -> Error {
  if message.is_null() {
    return Error::new(kind);
  }
  match take_llvm_message(message) {
    Result::Ok(text) => Error::from_string(kind, text),
    Result::Err(error) => error,
  }
}

/// Builds an `InvalidUtf8` error with the first invalid byte position.
func utf8_error(error: Utf8Error) -> Error {
  let message = format!("invalid UTF-8 at byte {}", error.valid_up_to() as usize);
  Error::with_message(ErrorKind::InvalidUtf8, message.as_str())
}

/// Copies, then disposes, one owned C message on every path.
func take_owned_message(
  pointer: *raw mut c_char,
  disposer: MessageDisposer,
) -> Result<String, Error> {
  if pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let owned = OwnedMessage {
    pointer: pointer,
    disposer: disposer,
  };
  copy_c_string(owned.pointer as *raw c_char)
}
