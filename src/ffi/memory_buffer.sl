//! Internal owning wrapper for an LLVM memory buffer.
//!
//! The wrapper releases its buffer with `LLVMDisposeMemoryBuffer` exactly once
//! on drop. Public memory-buffer types wrap this owner through `io`; all raw
//! buffer creation, inspection, copying, and disposal stay in this layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

/// Owns one `LLVMMemoryBufferRef` and copies or borrows bytes in and out.
internal struct RawMemoryBuffer {
  raw: LLVMMemoryBufferRef,
}

impl RawMemoryBuffer {
  /// Wraps a newly owned LLVM memory buffer without copying its bytes.
  ///
  /// A null handle returns `ErrorKind::NullHandle`. The returned owner
  /// disposes the LLVM buffer exactly once when dropped.
  internal func from_owned_llvm(
    raw: LLVMMemoryBufferRef,
  ) -> Result<RawMemoryBuffer, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    Result::Ok(RawMemoryBuffer { raw: raw })
  }

  /// Creates an LLVM memory buffer that owns a copy of `bytes`.
  ///
  /// `name` is a Seal string converted to a C string; an interior zero byte
  /// is rejected. The buffer copies the input, so `bytes` need not outlive the
  /// result.
  internal func from_bytes_copy(
    bytes: *[u8],
    name: *str,
  ) -> Result<RawMemoryBuffer, Error> {
    let c_name = match to_c_string(name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let data = (bytes as *raw [u8]).data() as *raw c_char;
    let length = bytes.len() as size_t;
    // The data pointer covers exactly `length` initialized bytes, and the name
    // stays alive in `c_name` for the call.
    let raw = unsafe {
      LLVMCreateMemoryBufferWithMemoryRangeCopy(
        data,
        length,
        c_name.as_c_char_ptr(),
      )
    };
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
    Result::Ok(RawMemoryBuffer { raw: raw })
  }

  /// Creates an LLVM memory buffer that owns the contents of `path`.
  ///
  /// An empty path returns `InvalidArgument`; an interior NUL returns
  /// `NulInString`. LLVM reads the file and returns `IoFailed` with its copied
  /// diagnostic message when the file cannot be read.
  internal func from_file(path: *str) -> Result<RawMemoryBuffer, Error> {
    if path.is_empty() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "path must not be empty",
      ));
    }
    let c_path = match to_c_string(path) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw = 0usize as LLVMMemoryBufferRef;
    let mut message = 0usize as *raw mut c_char;
    // The path buffer stays alive for the call; LLVM reads the file and
    // returns either an owned buffer or an owned diagnostic message.
    let failed = unsafe {
      LLVMCreateMemoryBufferWithContentsOfFile(
        c_path.as_c_char_ptr(),
        &mut raw as *raw mut LLVMMemoryBufferRef,
        &mut message as *raw mut *raw mut c_char,
      )
    };
    if failed != 0 {
      if !raw.is_null() {
        unsafe { LLVMDisposeMemoryBuffer(raw); }
      }
      if !message.is_null() {
        return Result::Err(error_from_llvm_message(
          message,
          ErrorKind::IoFailed,
        ));
      }
      let text = format!("failed to read file '{}'", path);
      return Result::Err(Error::with_message(ErrorKind::IoFailed, text.as_str()));
    }
    if !message.is_null() {
      match take_llvm_message(message) {
        Result::Ok(_) => {}
        Result::Err(_) => {}
      }
    }
    if raw.is_null() {
      let text = format!("failed to read file '{}': LLVM returned no buffer", path);
      return Result::Err(Error::with_message(ErrorKind::IoFailed, text.as_str()));
    }
    Result::Ok(RawMemoryBuffer { raw: raw })
  }

  /// Returns the private LLVM buffer handle for a synchronous reader call.
  internal func raw_handle(self: *RawMemoryBuffer) -> LLVMMemoryBufferRef {
    (*self).raw
  }

  /// Returns the number of bytes stored in the buffer.
  internal func len(self: *RawMemoryBuffer) -> usize {
    // The handle is non-null by construction and stays alive while `self` is
    // borrowed.
    unsafe { LLVMGetBufferSize((*self).raw) as usize }
  }

  /// Borrows the buffer contents as a byte slice.
  ///
  /// The returned view is valid while `self` is borrowed. An empty buffer
  /// returns an empty static slice; a non-empty buffer with a null start
  /// pointer returns `NullHandle` defensively.
  internal func view_bytes(self: *RawMemoryBuffer) -> Result<*[u8], Error> {
    let length = self.len();
    if length == 0usize {
      return Result::Ok("".as_bytes());
    }
    // The buffer handle is live, so its range is readable for `length` bytes.
    let start = unsafe { LLVMGetBufferStart((*self).raw) };
    if start.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    // The start pointer came from LLVM for this live buffer and covers exactly
    // `length` initialized bytes while `self` is borrowed.
    let bytes: *[u8] = unsafe {
      raw_view((start as *raw u8).with_len(length))
    };
    Result::Ok(bytes)
  }

  /// Copies the buffer contents into a Seal `Vec<u8>`.
  internal func copy_bytes(self: *RawMemoryBuffer) -> Result<Vec<u8>, Error> {
    let length = self.len();
    let mut output = match Vec::<u8>::try_with_capacity(length) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    if length == 0 {
      return Result::Ok(output);
    }
    // The buffer handle is live, so its range is readable for `length` bytes.
    let start = unsafe { LLVMGetBufferStart((*self).raw) };
    if start.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let mut index: usize = 0;
    // The allocation has capacity for `length` bytes, so every push below is
    // in capacity; the reads cover exactly the live buffer range.
    unsafe {
      while index < length {
        output.push(start.add(index).read() as u8);
        index += 1;
      }
    }
    Result::Ok(output)
  }

  /// Transfers ownership of the raw buffer and clears the wrapper.
  ///
  /// The caller receives the live handle and owns its disposal. A null handle
  /// is returned after a previous transfer without disposing.
  internal func take_raw(self: *mut RawMemoryBuffer) -> LLVMMemoryBufferRef {
    let raw = (*self).raw;
    (*self).raw = 0usize as LLVMMemoryBufferRef;
    raw
  }

  /// Disposes the owned LLVM buffer exactly once and clears the handle.
  internal func dispose(self: *mut RawMemoryBuffer) {
    if !(*self).raw.is_null() {
      raw_dispose_memory_buffer((*self).raw);
      (*self).raw = 0usize as LLVMMemoryBufferRef;
    }
  }
}

/// Disposes one live memory buffer. A null handle is ignored defensively.
internal func raw_dispose_memory_buffer(buffer: LLVMMemoryBufferRef) {
  if !buffer.is_null() {
    // The handle is owned by its wrapper and is disposed exactly once.
    unsafe { LLVMDisposeMemoryBuffer(buffer); }
  }
}

impl Drop for RawMemoryBuffer {
  func drop(self: *mut RawMemoryBuffer) {
    (*self).dispose();
  }
}
