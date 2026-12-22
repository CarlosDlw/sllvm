//! Module creation, lookup, and iteration for global aliases.

module globals;

use error::Error;
use modules::Module;
use std::result::Result;
use types::Type;
use values::Value;

impl<'ctx> Module<'ctx> {
  /// Creates a global alias named `name` in address space zero.
  public func add_alias<'m>(
    self: *'m Module<'ctx>,
    name: *str,
    value_type: Type<'ctx>,
    aliasee: Value<'m, 'ctx>,
  ) -> Result<GlobalAlias<'m, 'ctx>, Error> {
    self.add_alias_in_address_space(name, value_type, 0u32, aliasee)
  }

  /// Creates a global alias named `name` in `address_space`.
  ///
  /// `value_type` must be a valid alias value type in this module's context;
  /// function types are allowed. `aliasee` must be a constant pointer in
  /// `address_space`; a module-owned target must belong to this module.
  public func add_alias_in_address_space<'m>(
    self: *'m Module<'ctx>,
    name: *str,
    value_type: Type<'ctx>,
    address_space: u32,
    aliasee: Value<'m, 'ctx>,
  ) -> Result<GlobalAlias<'m, 'ctx>, Error> {
    let raw_aliasee = match aliasee.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_add_alias(
      self.raw_handle(),
      value_type.raw_handle(),
      address_space,
      raw_aliasee,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    GlobalAlias::from_raw(raw, self, self.raw_context_owner())
  }

  /// Looks up a global alias by exact name.
  public func named_alias<'m>(
    self: *'m Module<'ctx>,
    name: *str,
  ) -> Result<Option<GlobalAlias<'m, 'ctx>>, Error> {
    let raw = match ffi::raw_named_alias(self.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match GlobalAlias::from_raw(value, self, self.raw_context_owner()) {
          Result::Ok(alias) => Result::Ok(Option::Some(alias)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Returns the number of global aliases in this module.
  public func alias_count(self: *Module<'ctx>) -> usize {
    ffi::raw_alias_count(self.raw_handle())
  }

  /// Returns the global alias at `index`, or `Option::None` when out of range.
  public func alias_at<'m>(
    self: *'m Module<'ctx>,
    index: usize,
  ) -> Option<GlobalAlias<'m, 'ctx>> {
    let raw = ffi::raw_alias_at(self.raw_handle(), index);
    if raw.is_null() {
      return Option::None;
    }
    match GlobalAlias::from_raw(raw, self, self.raw_context_owner()) {
      Result::Ok(alias) => Option::Some(alias),
      Result::Err(_) => Option::None,
    }
  }
}
