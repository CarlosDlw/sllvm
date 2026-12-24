//! Borrowed handles to LLVM floating-point values.
//!
//! [`FloatValue`] mirrors [`IntValue`]: it is a `Copy` handle tied to the
//! module region and may refer to a floating-point constant, parameter, or
//! instruction result. Instruction results are rejected after their block is
//! deleted.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// A borrowed handle to an LLVM floating-point value.
public struct FloatValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  instruction_scoped: bool,
  epoch: u64,
}

impl<'m, 'ctx> Copy for FloatValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for FloatValue<'m, 'ctx> {
  func clone(self: *FloatValue<'m, 'ctx>) -> FloatValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> FloatValue<'m, 'ctx> {
  /// Wraps a live floating-point value handle after checking its type kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let raw_type = match ffi::raw_value_type(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_floating(raw_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a floating-point value",
      ));
    }
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let scoped = code == 25u32;
    let epoch: u64 = if scoped { owner.instruction_epoch() } else { 0u64 };
    Result::Ok(FloatValue {
      raw: raw,
      owner: owner,
      context: context,
      instruction_scoped: scoped,
      epoch: epoch,
    })
  }

  /// Rejects a handle whose backing instruction was deleted.
  internal func ensure_current(
    self: *FloatValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).instruction_scoped
      && (*self).epoch != (*self).owner.instruction_epoch()
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle for internal builder operations.
  internal func raw_handle(self: *FloatValue<'m, 'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this value.
  internal func raw_owner_module(
    self: *FloatValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns this value as a generic [`Value`] handle.
  public func to_value(
    self: *FloatValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the floating-point type of this value in the owning context.
  public func value_type(
    self: *FloatValue<'m, 'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Returns the value name as an owned `String`.
  ///
  /// Constants and unnamed instructions return an empty string.
  public func name(self: *FloatValue<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the value name with `name`.
  ///
  /// Only floating-point values backed by a function parameter or an
  /// instruction result can be named. A floating-point constant returns
  /// `ErrorKind::InvalidArgument` with
  /// `floating-point constant cannot be named` before LLVM is called. An
  /// interior zero byte returns `ErrorKind::NulInString`; an empty string
  /// clears the name.
  public func set_name(
    self: *FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::raw_value_is_instruction((*self).raw)
      && !ffi::raw_value_is_argument((*self).raw)
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "floating-point constant cannot be named",
      ));
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Reports whether both handles name the same LLVM value.
  public func is_same(
    self: *FloatValue<'m, 'ctx>,
    other: FloatValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
