//! Internal LLVM module-output wrappers.
//!
//! Bitcode is written through `LLVMWriteBitcodeToMemoryBuffer`, never through
//! the path-based writer. The resulting owned buffer is wrapped in
//! `RawMemoryBuffer` so callers copy or write its bytes atomically and release
//! the LLVM allocation exactly once.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Writes `module` bitcode into a newly owned memory buffer.
///
/// A null module returns `NullHandle`. LLVM returning a null buffer returns
/// `EmitFailed` because no buffer can be produced for this module.
internal func raw_write_bitcode_to_memory_buffer(
  module: LLVMModuleRef,
) -> Result<RawMemoryBuffer, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live; LLVM returns a newly owned memory buffer or null.
  let raw = unsafe { LLVMWriteBitcodeToMemoryBuffer(module) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::EmitFailed));
  }
  Result::Ok(RawMemoryBuffer { raw: raw })
}
