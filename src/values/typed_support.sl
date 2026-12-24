//! Shared helpers for typed module-owned value handles.

module values;

use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;

/// Captures whether `raw` is instruction-scoped and its deletion epoch.
func typed_value_epoch<'m, 'ctx>(
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
) -> Result<(bool, u64), Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let code = match ffi::raw_value_kind(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let scoped = code == 25u32;
  let epoch: u64 = if scoped {
    owner.instruction_epoch()
  } else {
    0u64
  };
  Result::Ok((scoped, epoch))
}

/// Rejects a typed value handle whose backing instruction was deleted.
func typed_value_ensure_current<'m, 'ctx>(
  owner: *'m Module<'ctx>,
  scoped: bool,
  epoch: u64,
) -> Result<(), Error> {
  if scoped && epoch != owner.instruction_epoch() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is no longer valid",
    ));
  }
  Result::Ok(())
}
