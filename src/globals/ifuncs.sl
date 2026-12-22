//! Module creation, lookup, and iteration for global IFuncs.

module globals;

use error::Error;
use modules::Module;
use std::result::Result;
use types::Type;
use values::FunctionValue;

impl<'ctx> Module<'ctx> {
  /// Creates a global IFunc named `name` in address space zero.
  public func add_ifunc<'m>(
    self: *'m Module<'ctx>,
    name: *str,
    value_type: Type<'ctx>,
    resolver: FunctionValue<'m, 'ctx>,
  ) -> Result<GlobalIFunc<'m, 'ctx>, Error> {
    self.add_ifunc_in_address_space(name, value_type, 0u32, resolver)
  }

  /// Creates a global IFunc named `name` in `address_space`.
  ///
  /// `value_type` must be a valid alias value type in this module's context;
  /// function types are allowed. `resolver` must be a function in this module
  /// returning a pointer in `address_space`.
  public func add_ifunc_in_address_space<'m>(
    self: *'m Module<'ctx>,
    name: *str,
    value_type: Type<'ctx>,
    address_space: u32,
    resolver: FunctionValue<'m, 'ctx>,
  ) -> Result<GlobalIFunc<'m, 'ctx>, Error> {
    let raw = match ffi::raw_add_ifunc(
      self.raw_handle(),
      name,
      value_type.raw_handle(),
      address_space,
      resolver.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    GlobalIFunc::from_raw(raw, self, self.raw_context_owner())
  }

  /// Looks up a global IFunc by exact name.
  public func named_ifunc<'m>(
    self: *'m Module<'ctx>,
    name: *str,
  ) -> Result<Option<GlobalIFunc<'m, 'ctx>>, Error> {
    let raw = match ffi::raw_named_ifunc(self.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match GlobalIFunc::from_raw(value, self, self.raw_context_owner()) {
          Result::Ok(ifunc) => Result::Ok(Option::Some(ifunc)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Returns the number of global IFuncs in this module.
  public func ifunc_count(self: *Module<'ctx>) -> usize {
    ffi::raw_ifunc_count(self.raw_handle())
  }

  /// Returns the global IFunc at `index`, or `Option::None` when out of range.
  public func ifunc_at<'m>(
    self: *'m Module<'ctx>,
    index: usize,
  ) -> Option<GlobalIFunc<'m, 'ctx>> {
    let raw = ffi::raw_ifunc_at(self.raw_handle(), index);
    if raw.is_null() {
      return Option::None;
    }
    match GlobalIFunc::from_raw(raw, self, self.raw_context_owner()) {
      Result::Ok(ifunc) => Option::Some(ifunc),
      Result::Err(_) => Option::None,
    }
  }
}
