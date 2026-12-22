//! Integer arithmetic builders for [`Builder`].
//!
//! Operands must be integer values from the builder's module with the same
//! type. The builder must have a live insertion point and must not be
//! positioned at the end of a terminated basic block.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use values::IntValue;

func validate_binary_operands<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: IntValue<'m, 'ctx>,
  rhs: IntValue<'m, 'ctx>,
) -> Result<(), Error> {
  match ensure_insertable(builder.raw_handle(), builder.positioned_at_end()) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let module_handle = builder.raw_module_owner().raw_handle();
  if !same_module(module_handle, lhs.raw_owner_module().raw_handle())
    || !same_module(module_handle, rhs.raw_owner_module().raw_handle())
  {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  let lhs_type = match lhs.value_type() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let rhs_type = match rhs.value_type() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if lhs_type.raw_handle() as usize != rhs_type.raw_handle() as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer operands must have the same type",
    ));
  }
  Result::Ok(())
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds an integer addition.
  public func build_add<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_add(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an integer subtraction.
  public func build_sub<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_sub(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an integer multiplication.
  public func build_mul<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_mul(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a signed integer division.
  public func build_sdiv<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_sdiv(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an unsigned integer division.
  public func build_udiv<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_udiv(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a signed integer remainder.
  public func build_srem<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_srem(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an unsigned integer remainder.
  public func build_urem<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_urem(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
