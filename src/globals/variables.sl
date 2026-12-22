//! Module creation, lookup, and iteration for global variables.

module globals;

use error::Error;
use modules::Module;
use std::result::Result;
use types::Type;

impl<'ctx> Module<'ctx> {
  /// Creates a global variable named `name` in address space zero.
  public func add_global<'m>(
    self: *'m Module<'ctx>,
    name: *str,
    value_type: Type<'ctx>,
  ) -> Result<GlobalVariable<'m, 'ctx>, Error> {
    self.add_global_in_address_space(name, value_type, 0u32)
  }

  /// Creates a global variable named `name` in `address_space`.
  ///
  /// `value_type` must belong to this module's context and be a valid global
  /// variable type; void, function, label, metadata, token, and x86_amx return
  /// `ErrorKind::InvalidArgument` with
  /// `type is not a valid global variable type`. A foreign context type
  /// returns `ErrorKind::WrongOwner`. An interior zero byte in `name` returns
  /// `ErrorKind::NulInString`.
  public func add_global_in_address_space<'m>(
    self: *'m Module<'ctx>,
    name: *str,
    value_type: Type<'ctx>,
    address_space: u32,
  ) -> Result<GlobalVariable<'m, 'ctx>, Error> {
    let raw = match ffi::raw_add_global(
      self.raw_handle(),
      value_type.raw_handle(),
      name,
      address_space,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    GlobalVariable::from_raw(raw, self, self.raw_context_owner())
  }

  /// Looks up a global variable by exact name.
  public func named_global<'m>(
    self: *'m Module<'ctx>,
    name: *str,
  ) -> Result<Option<GlobalVariable<'m, 'ctx>>, Error> {
    let raw = match ffi::raw_named_global(self.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match GlobalVariable::from_raw(value, self, self.raw_context_owner()) {
          Result::Ok(global) => Result::Ok(Option::Some(global)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Returns the number of global variables in this module.
  public func global_count(self: *Module<'ctx>) -> usize {
    ffi::raw_global_count(self.raw_handle())
  }

  /// Returns the global variable at `index`, or `Option::None` when out of
  /// range.
  public func global_at<'m>(
    self: *'m Module<'ctx>,
    index: usize,
  ) -> Option<GlobalVariable<'m, 'ctx>> {
    let raw = ffi::raw_global_at(self.raw_handle(), index);
    if raw.is_null() {
      return Option::None;
    }
    match GlobalVariable::from_raw(raw, self, self.raw_context_owner()) {
      Result::Ok(global) => Option::Some(global),
      Result::Err(_) => Option::None,
    }
  }
}
