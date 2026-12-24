//! Floating-point arithmetic builders for [`Builder`].
//!
//! Operands must be floating-point values from the builder's module with the
//! same type. Fast-math variants validate flags before LLVM is called.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use types::Type;
use values::FloatValue;

func validate_float_binary_operands<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: FloatValue<'m, 'ctx>,
  rhs: FloatValue<'m, 'ctx>,
) -> Result<(), Error> {
  match builder.ensure_insertable() {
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
      "floating operands must have the same type",
    ));
  }
  Result::Ok(())
}

func build_fadd_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: FloatValue<'m, 'ctx>,
  rhs: FloatValue<'m, 'ctx>,
  name: *str,
  flags: FastMathFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_float_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw = match ffi::raw_build_fadd(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.bits(),
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(raw)
}

func build_fsub_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: FloatValue<'m, 'ctx>,
  rhs: FloatValue<'m, 'ctx>,
  name: *str,
  flags: FastMathFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_float_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw = match ffi::raw_build_fsub(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.bits(),
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(raw)
}

func build_fmul_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: FloatValue<'m, 'ctx>,
  rhs: FloatValue<'m, 'ctx>,
  name: *str,
  flags: FastMathFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_float_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw = match ffi::raw_build_fmul(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.bits(),
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(raw)
}

func build_fdiv_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: FloatValue<'m, 'ctx>,
  rhs: FloatValue<'m, 'ctx>,
  name: *str,
  flags: FastMathFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_float_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw = match ffi::raw_build_fdiv(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.bits(),
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(raw)
}

func build_frem_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  lhs: FloatValue<'m, 'ctx>,
  rhs: FloatValue<'m, 'ctx>,
  name: *str,
  flags: FastMathFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_float_binary_operands(builder, lhs, rhs) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw = match ffi::raw_build_frem(
    builder.raw_handle(),
    lhs.raw_handle(),
    rhs.raw_handle(),
    name,
    flags.bits(),
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(raw)
}

func build_fneg_value<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: FloatValue<'m, 'ctx>,
  name: *str,
  flags: FastMathFlags,
) -> Result<ffi::LLVMValueRef, Error> {
  match builder.ensure_insertable() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    value.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  match value.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw = match ffi::raw_build_fneg(
    builder.raw_handle(),
    value.raw_handle(),
    name,
    flags.bits(),
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(raw)
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Creates a floating-point constant in the builder's context.
  ///
  /// `float_type` must be a floating-point type in the builder's context; a
  /// foreign context returns `ErrorKind::WrongOwner`, and another type
  /// returns `ErrorKind::InvalidArgument` with
  /// `type is not a floating-point type`.
  public func float_constant<'b>(
    self: *'b Builder<'m, 'ctx>,
    float_type: Type<'ctx>,
    value: f64,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match ffi::raw_const_real(
      self.raw_context_handle(),
      float_type.raw_handle(),
      value,
    ) {
      Result::Ok(constant) => constant,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point addition.
  public func build_fadd<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fadd_value(
      self,
      lhs,
      rhs,
      name,
      FastMathFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point addition with fast-math flags.
  public func build_fadd_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
    flags: FastMathFlags,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fadd_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point subtraction.
  public func build_fsub<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fsub_value(
      self,
      lhs,
      rhs,
      name,
      FastMathFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point subtraction with fast-math flags.
  public func build_fsub_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
    flags: FastMathFlags,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fsub_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point multiplication.
  public func build_fmul<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fmul_value(
      self,
      lhs,
      rhs,
      name,
      FastMathFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point multiplication with fast-math flags.
  public func build_fmul_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
    flags: FastMathFlags,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fmul_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point division.
  public func build_fdiv<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fdiv_value(
      self,
      lhs,
      rhs,
      name,
      FastMathFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point division with fast-math flags.
  public func build_fdiv_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
    flags: FastMathFlags,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fdiv_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point remainder.
  public func build_frem<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_frem_value(
      self,
      lhs,
      rhs,
      name,
      FastMathFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point remainder with fast-math flags.
  public func build_frem_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
    flags: FastMathFlags,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_frem_value(self, lhs, rhs, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point negation.
  public func build_fneg<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fneg_value(
      self,
      value,
      name,
      FastMathFlags::none(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point negation with fast-math flags.
  public func build_fneg_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: FloatValue<'m, 'ctx>,
    name: *str,
    flags: FastMathFlags,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match build_fneg_value(self, value, name, flags) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
