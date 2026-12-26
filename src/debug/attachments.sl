//! Subprogram attachment to LLVM functions.

module debug;

use error::Error;
use functions::Function;
use std::result::Result;

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Returns the debug subprogram attached to this function, if any.
  public func subprogram(
    self: *Function<'m, 'ctx>,
  ) -> Result<Option<DISubprogram<'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_get_subprogram(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(Option::None),
      Option::Some(found) => {
        let owner_module = self.raw_module();
        let node = match debug_node_from_raw(
          found,
          self.raw_context_owner(),
          owner_module.raw_handle(),
          17u32,
          "DISubprogram",
        ) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(DISubprogram::from_node(
          node,
          self.raw_context_owner(),
        )))
      }
    }
  }

  /// Attaches a debug subprogram to this function.
  ///
  /// A subprogram from another context or module returns
  /// `ErrorKind::WrongOwner` before LLVM is called.
  public func set_subprogram(
    self: *Function<'m, 'ctx>,
    subprogram: DISubprogram<'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let owner_module = self.raw_module();
    match subprogram.node.require_for_module(
      self.raw_context_owner(),
      owner_module.raw_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_di_set_subprogram(self.raw_handle(), subprogram.node.raw_handle())
  }
}
