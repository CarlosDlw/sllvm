//! Special and target-specific type constructors on [`Context`].
//!
//! These types are context-owned and context-uniqued like every other LLVM
//! type. They are not sized values, but callers can classify and inspect them
//! through [`Type`](super::Type) queries.

module types;

use context::Context;
use error::Error;
use std::result::Result;

impl Context {
  /// Returns the `label` type in this context.
  public func label_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_label_type(self.raw_handle()) {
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

  /// Returns the `metadata` type in this context.
  public func metadata_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_metadata_type(self.raw_handle()) {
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

  /// Returns the `token` type in this context.
  public func token_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_token_type(self.raw_handle()) {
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

  /// Returns the X86 AMX tile type in this context.
  public func x86_amx_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_x86_amx_type(self.raw_handle()) {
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
