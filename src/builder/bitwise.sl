//! Integer shift and bitwise builders for [`Builder`].

module builder;

use error::Error;
use std::result::Result;
use values::IntValue;

func build_shl_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: IntValue<'m, 'ctx>,
  rhs: IntValue<'m, 'ctx>,
  name: *str,
  flags: IntegerArithmeticFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_integer_flags(flags, "shl", true, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_build_shl_flags(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.has_nsw(),
    flags.has_nuw(),
    flags.has_exact(),
  )
}

func build_lshr_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: IntValue<'m, 'ctx>,
  rhs: IntValue<'m, 'ctx>,
  name: *str,
  flags: IntegerArithmeticFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_integer_flags(flags, "lshr", false, true) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_build_lshr_flags(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.has_nsw(),
    flags.has_nuw(),
    flags.has_exact(),
  )
}

func build_ashr_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: IntValue<'m, 'ctx>,
  rhs: IntValue<'m, 'ctx>,
  name: *str,
  flags: IntegerArithmeticFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_integer_flags(flags, "ashr", false, true) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_build_ashr_flags(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.has_nsw(),
    flags.has_nuw(),
    flags.has_exact(),
  )
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds a shift left.
  public func build_shl<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let raw = match build_shl_value(
      self,
      lhs,
      rhs,
      name,
      IntegerArithmeticFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a shift left with `nsw` and `nuw` flags.
  ///
  /// `exact` is rejected with `ErrorKind::InvalidArgument` and
  /// `exact flag is not valid for shl`.
  public func build_shl_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let raw = match build_shl_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a logical shift right.
  public func build_lshr<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let raw = match build_lshr_value(
      self,
      lhs,
      rhs,
      name,
      IntegerArithmeticFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a logical shift right with the `exact` flag.
  ///
  /// `nsw` and `nuw` are rejected with `ErrorKind::InvalidArgument` and
  /// `nsw flag is not valid for lshr` or `nuw flag is not valid for lshr`.
  public func build_lshr_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let raw = match build_lshr_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an arithmetic shift right.
  public func build_ashr<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let raw = match build_ashr_value(
      self,
      lhs,
      rhs,
      name,
      IntegerArithmeticFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an arithmetic shift right with the `exact` flag.
  ///
  /// `nsw` and `nuw` are rejected with `ErrorKind::InvalidArgument` and
  /// `nsw flag is not valid for ashr` or `nuw flag is not valid for ashr`.
  public func build_ashr_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: IntValue<'m, 'ctx>,
    rhs: IntValue<'m, 'ctx>,
    name: *str,
    flags: IntegerArithmeticFlags,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let raw = match build_ashr_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a bitwise AND.
  public func build_and<'b>(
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
    let raw = match ffi::raw_build_and(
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

  /// Builds a bitwise OR.
  public func build_or<'b>(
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
    let raw = match ffi::raw_build_or(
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

  /// Builds a bitwise XOR.
  public func build_xor<'b>(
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
    let raw = match ffi::raw_build_xor(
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
