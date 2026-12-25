//! Module IR and bitcode output methods.
//!
//! All file output goes through `io::write_file_atomic`; bitcode is produced in
//! an owned memory buffer first so LLVM's path-based writer is never used.

module modules;

use error::Error;
use io::MemoryBuffer;
use io::write_file_atomic;
use std::result::Result;

impl<'ctx> Module<'ctx> {
  /// Writes this module's textual LLVM IR to `path` atomically.
  ///
  /// Printing and allocation failures return their typed errors without
  /// touching `path`. File failures return `ErrorKind::IoFailed` with the path
  /// and operating-system message; an existing destination is preserved when
  /// the write fails. An empty path returns `InvalidArgument` and an interior
  /// NUL returns `NulInString`. The module is not verified implicitly; call
  /// `verify()` first when the output must be valid IR.
  public func write_ir_to_file(self: *Module<'ctx>, path: *str) -> Result<(), Error> {
    let ir = match self.print_to_string() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    write_file_atomic(path, ir.as_bytes())
  }

  /// Writes this module's bitcode into a newly owned [`MemoryBuffer`].
  ///
  /// The bitcode buffer is independent of the module and stays valid after the
  /// module is dropped. LLVM returning no buffer returns `ErrorKind::EmitFailed`.
  public func write_bitcode_to_memory_buffer(
    self: *Module<'ctx>,
  ) -> Result<MemoryBuffer, Error> {
    let raw = match ffi::raw_write_bitcode_to_memory_buffer(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(MemoryBuffer::from_raw(raw))
  }

  /// Writes this module's bitcode to `path` atomically.
  ///
  /// Bitcode is generated in memory, copied to a Seal byte vector, then written
  /// through `io::write_file_atomic`. Failures return the same typed errors as
  /// `write_ir_to_file`; an existing destination is preserved when the write
  /// fails. The module is not verified implicitly.
  public func write_bitcode_to_file(
    self: *Module<'ctx>,
    path: *str,
  ) -> Result<(), Error> {
    let buffer = match self.write_bitcode_to_memory_buffer() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let bytes = match buffer.to_vec() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    write_file_atomic(path, bytes.as_slice())
  }
}
