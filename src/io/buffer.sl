//! Owned LLVM memory buffers for the public `io` module.

module io;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

/// Validates that `value` has no interior zero byte before text reaches LLVM.
///
/// An interior zero byte returns `NulInString` with the byte offset, matching
/// the FFI string conversion error. Empty values are accepted.
internal func validate_text_no_nul(value: *str) -> Result<(), Error> {
  let bytes = value.as_bytes();
  let mut index = 0usize;
  while index < bytes.len() {
    if bytes[index] == 0u8 {
      let message = format!("interior zero byte at position {}", index);
      return Result::Err(Error::with_message(ErrorKind::NulInString, message.as_str()));
    }
    index += 1usize;
  }
  Result::Ok(())
}

/// Validates a required text argument before it reaches LLVM or the OS.
///
/// An empty value returns `InvalidArgument` with `empty_message`. An interior
/// zero byte returns `NulInString` with the byte offset, matching the FFI
/// string conversion error.
internal func validate_required_text(
  value: *str,
  empty_message: *str,
) -> Result<(), Error> {
  if value.is_empty() {
    return Result::Err(Error::with_message(ErrorKind::InvalidArgument, empty_message));
  }
  validate_text_no_nul(value)
}

/// Owns one LLVM memory buffer and copies or borrows its bytes.
///
/// The buffer is independent of any LLVM context or module. It is disposed
/// exactly once when dropped through its private `RawMemoryBuffer` owner.
public struct MemoryBuffer {
  raw: ffi::RawMemoryBuffer,
}

impl MemoryBuffer {
  /// Creates a memory buffer that owns a copy of `bytes`.
  ///
  /// `name` is a non-empty buffer name; an empty name returns
  /// `ErrorKind::InvalidArgument` and an interior zero byte returns
  /// `ErrorKind::NulInString`. An allocation failure returns
  /// `ErrorKind::AllocationFailed`. The input bytes need not outlive the
  /// buffer.
  public func from_bytes(
    bytes: *[u8],
    name: *str,
  ) -> Result<MemoryBuffer, Error> {
    match validate_required_text(name, "buffer name must not be empty") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::RawMemoryBuffer::from_bytes_copy(bytes, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(MemoryBuffer { raw: raw })
  }

  /// Creates a memory buffer by reading the file at `path`.
  ///
  /// An empty path returns `ErrorKind::InvalidArgument`, an interior zero byte
  /// returns `ErrorKind::NulInString`, and a missing or unreadable file returns
  /// `ErrorKind::IoFailed` with LLVM's copied diagnostic when available.
  public func from_file(path: *str) -> Result<MemoryBuffer, Error> {
    match validate_required_text(path, "path must not be empty") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::RawMemoryBuffer::from_file(path) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(MemoryBuffer { raw: raw })
  }

  /// Wraps an already owned raw buffer for internal module output methods.
  internal func from_raw(raw: ffi::RawMemoryBuffer) -> MemoryBuffer {
    MemoryBuffer { raw: raw }
  }

  /// Wraps a newly owned LLVM memory buffer without copying its bytes.
  ///
  /// A null handle returns `ErrorKind::NullHandle`. The returned buffer
  /// disposes the LLVM allocation exactly once when dropped.
  internal func from_owned_raw(
    raw: ffi::LLVMMemoryBufferRef,
  ) -> Result<MemoryBuffer, Error> {
    let owned = match ffi::RawMemoryBuffer::from_owned_llvm(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(MemoryBuffer { raw: owned })
  }

  /// Returns the private LLVM buffer handle for synchronous module parsers.
  internal func raw_handle(self: *MemoryBuffer) -> ffi::LLVMMemoryBufferRef {
    (*self).raw.raw_handle()
  }

  /// Transfers buffer ownership to a consuming LLVM operation.
  ///
  /// The wrapper is cleared so its drop will not dispose the buffer. The caller
  /// must consume the returned handle exactly once.
  internal func take_raw(self: *mut MemoryBuffer) -> ffi::LLVMMemoryBufferRef {
    (*self).raw.take_raw()
  }

  /// Returns the number of bytes stored in the buffer.
  public func len(self: *MemoryBuffer) -> usize {
    (*self).raw.len()
  }

  /// Reports whether the buffer stores zero bytes.
  public func is_empty(self: *MemoryBuffer) -> bool {
    self.len() == 0usize
  }

  /// Borrows the buffer contents as a byte slice.
  ///
  /// The returned slice stays valid while this buffer is borrowed. An empty
  /// buffer returns an empty slice; a defensive null start pointer on a
  /// non-empty buffer returns `ErrorKind::NullHandle`.
  public func bytes(self: *MemoryBuffer) -> Result<*[u8], Error> {
    (*self).raw.view_bytes()
  }

  /// Copies the buffer contents into a new owned `Vec<u8>`.
  ///
  /// An allocation failure returns `ErrorKind::AllocationFailed`; the buffer
  /// contents are unchanged.
  public func to_vec(self: *MemoryBuffer) -> Result<Vec<u8>, Error> {
    (*self).raw.copy_bytes()
  }
}

impl Drop for MemoryBuffer {
  func drop(self: *mut MemoryBuffer) {
    (*self).raw.dispose();
  }
}
