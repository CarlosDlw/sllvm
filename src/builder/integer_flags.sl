//! Integer arithmetic builders with `nsw`, `nuw`, and `exact` flags.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use values::IntValue;

/// Rejects flags that the selected integer operation cannot carry.
func validate_integer_flags(
  flags: IntegerArithmeticFlags,
  operation: *str,
  allows_wrap: bool,
  allows_exact: bool,
) -> Result<(), Error> {
  if flags.has_nsw() && !allows_wrap {
    let message = format!("nsw flag is not valid for {}", operation);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  if flags.has_nuw() && !allows_wrap {
    let message = format!("nuw flag is not valid for {}", operation);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  if flags.has_exact() && !allows_exact {
    let message = format!("exact flag is not valid for {}", operation);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(())
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds an integer addition with `nsw` and `nuw` flags.
  ///
  /// `exact` is rejected with `ErrorKind::InvalidArgument` and
  /// `exact flag is not valid for add`; operand validation matches
  /// [`Builder::build_add`].
  public func build_add_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_integer_flags(flags, "add", true, false) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_add_flags(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
      flags.has_nsw(),
      flags.has_nuw(),
      flags.has_exact(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an integer subtraction with `nsw` and `nuw` flags.
  ///
  /// `exact` is rejected with `ErrorKind::InvalidArgument` and
  /// `exact flag is not valid for sub`.
  public func build_sub_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_integer_flags(flags, "sub", true, false) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_sub_flags(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
      flags.has_nsw(),
      flags.has_nuw(),
      flags.has_exact(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an integer multiplication with `nsw` and `nuw` flags.
  ///
  /// `exact` is rejected with `ErrorKind::InvalidArgument` and
  /// `exact flag is not valid for mul`.
  public func build_mul_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_integer_flags(flags, "mul", true, false) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_mul_flags(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
      flags.has_nsw(),
      flags.has_nuw(),
      flags.has_exact(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a signed integer division with the `exact` flag.
  ///
  /// `nsw` and `nuw` are rejected with `ErrorKind::InvalidArgument` and
  /// `nsw flag is not valid for sdiv` or `nuw flag is not valid for sdiv`.
  public func build_sdiv_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_integer_flags(flags, "sdiv", false, true) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_sdiv_flags(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
      flags.has_nsw(),
      flags.has_nuw(),
      flags.has_exact(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an unsigned integer division with the `exact` flag.
  ///
  /// `nsw` and `nuw` are rejected with `ErrorKind::InvalidArgument` and
  /// `nsw flag is not valid for udiv` or `nuw flag is not valid for udiv`.
  public func build_udiv_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_integer_flags(flags, "udiv", false, true) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_udiv_flags(
      self.raw_handle(),
      lhs.raw_handle(),
      rhs.raw_handle(),
      name,
      flags.has_nsw(),
      flags.has_nuw(),
      flags.has_exact(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
