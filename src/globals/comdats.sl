//! Module comdat lookup-or-insert.

module globals;

use error::Error;
use modules::Module;
use std::result::Result;

impl<'ctx> Module<'ctx> {
  /// Returns the comdat named `name`, creating it when absent.
  ///
  /// Repeating the call with the same name returns the same comdat handle. An
  /// interior zero byte in `name` returns `ErrorKind::NulInString` before LLVM
  /// is called.
  public func comdat<'m>(
    self: *'m Module<'ctx>,
    name: *str,
  ) -> Result<Comdat<'m, 'ctx>, Error> {
    let raw = match ffi::raw_get_or_insert_comdat(self.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Comdat::from_raw(raw, self)
  }
}
