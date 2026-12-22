//! Typed conversions from the generic [`Value`] handle to global handles.

module globals;

use error::Error;
use std::result::Result;
use values::Value;

impl<'m, 'ctx> Value<'m, 'ctx> {
  /// Converts this value to a [`GlobalVariable`] when its kind is a global
  /// variable.
  public func to_global_variable(
    self: *Value<'m, 'ctx>,
  ) -> Result<GlobalVariable<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    GlobalVariable::from_raw(
      raw,
      self.raw_owner_module(),
      self.raw_context_owner(),
    )
  }

  /// Converts this value to a [`GlobalAlias`] when its kind is a global alias.
  public func to_global_alias(
    self: *Value<'m, 'ctx>,
  ) -> Result<GlobalAlias<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    GlobalAlias::from_raw(
      raw,
      self.raw_owner_module(),
      self.raw_context_owner(),
    )
  }

  /// Converts this value to a [`GlobalIFunc`] when its kind is a global IFunc.
  public func to_global_ifunc(
    self: *Value<'m, 'ctx>,
  ) -> Result<GlobalIFunc<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    GlobalIFunc::from_raw(
      raw,
      self.raw_owner_module(),
      self.raw_context_owner(),
    )
  }
}
