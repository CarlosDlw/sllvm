//! Internal owning wrapper for an LLVM memory buffer.
//!
//! The wrapper releases its buffer with `LLVMDisposeMemoryBuffer` exactly once
//! on drop. Public memory-buffer types arrive with the module I/O phase; this
//! owner provides the FFI conversion and disposal baseline for this phase.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

/// Owns one `LLVMMemoryBufferRef` and copies bytes in and out.
struct RawMemoryBuffer {
  raw: LLVMMemoryBufferRef,
}

impl RawMemoryBuffer {
  /// Creates an LLVM memory buffer that owns a copy of `bytes`.
  ///
  /// `name` is a Seal string converted to a C string; an interior zero byte
  /// is rejected. The buffer copies the input, so `bytes` need not outlive the
  /// result.
  func from_bytes_copy(bytes: *[u8], name: *str) -> Result<RawMemoryBuffer, Error> {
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

  /// Returns the number of bytes stored in the buffer.
  func len(self: *RawMemoryBuffer) -> usize {
    // The handle is non-null by construction and stays alive while `self` is
    // borrowed.
    unsafe { LLVMGetBufferSize((*self).raw) as usize }
  }

  /// Copies the buffer contents into a Seal `Vec<u8>`.
  func copy_bytes(self: *RawMemoryBuffer) -> Result<Vec<u8>, Error> {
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
}

impl Drop for RawMemoryBuffer {
  func drop(self: *mut RawMemoryBuffer) {
    // The handle is non-null and owned by this wrapper; disposal happens once.
    if !(*self).raw.is_null() {
      unsafe {
        LLVMDisposeMemoryBuffer((*self).raw);
      }
      (*self).raw = 0usize as LLVMMemoryBufferRef;
    }
  }
}
