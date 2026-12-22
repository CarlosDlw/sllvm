//! Scalar type constructors on [`Context`].
//!
//! These constructors create context-owned, context-uniqued LLVM scalar types:
//! integers of arbitrary width, `void`, floating-point formats, and byte
//! types. Invalid widths return typed errors before LLVM is called.

module types;

use context::Context;
use error::Error;
use std::result::Result;

impl Context {
  /// Returns the `void` type in this context.
  public func void_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_void_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the `i1` type in this context.
  public func int1_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(1u32)
  }

  /// Returns the `i8` type in this context.
  public func int8_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(8u32)
  }

  /// Returns the `i16` type in this context.
  public func int16_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(16u32)
  }

  /// Returns the `i32` type in this context.
  public func int32_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(32u32)
  }

  /// Returns the `i64` type in this context.
  public func int64_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(64u32)
  }

  /// Returns the `i128` type in this context.
  public func int128_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(128u32)
  }

  /// Returns an integer type of arbitrary width in this context.
  ///
  /// Valid widths are `1..=8388608` (`IntegerType::MAX_INT_BITS`). Width zero
  /// or a larger width returns `ErrorKind::InvalidArgument` before LLVM is
  /// called.
  public func int_type<'ctx>(
    self: *'ctx Context,
    bits: u32,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_integer_type(self.raw_handle(), bits) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns a byte type of arbitrary bit width in this context.
  ///
  /// Valid widths are `1..=8388608` (`ByteType::MAX_BYTE_BITS`). Width zero
  /// or a larger width returns `ErrorKind::InvalidArgument` with
  /// `byte bit width must be between 1 and 8388608` before LLVM is called.
  public func byte_type<'ctx>(
    self: *'ctx Context,
    bits: u32,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_byte_type(self.raw_handle(), bits) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the 16-bit half-precision floating-point type in this context.
  public func half_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_half_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the 16-bit brain floating-point type in this context.
  public func bfloat_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_bfloat_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the 32-bit floating-point type in this context.
  public func float_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_float_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the 64-bit floating-point type in this context.
  public func double_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_double_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the 80-bit x87 floating-point type in this context.
  public func x86_fp80_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_x86_fp80_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the 128-bit IEEE floating-point type in this context.
  public func fp128_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_fp128_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns the 128-bit PowerPC floating-point type in this context.
  public func ppc_fp128_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_ppc_fp128_type(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }
}
