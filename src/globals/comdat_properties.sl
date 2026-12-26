//! Comdat selection-kind accessors.

module globals;

use enums::ComdatSelectionKind;
use error::Error;
use std::result::Result;

impl<'m, 'ctx> Comdat<'m, 'ctx> {
  /// Returns the selection kind of this comdat.
  public func selection_kind(
    self: *Comdat<'m, 'ctx>,
  ) -> Result<ComdatSelectionKind, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_get_comdat_selection_kind((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(ComdatSelectionKind::from_code(code))
  }

  /// Sets the selection kind of this comdat.
  public func set_selection_kind(
    self: *Comdat<'m, 'ctx>,
    kind: ComdatSelectionKind,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match kind.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_set_comdat_selection_kind((*self).raw, code)
  }
}
