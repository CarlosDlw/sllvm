//! Integer and floating-point comparison builders for [`Builder`].

module builder;

use enums::IntPredicate;
use enums::RealPredicate;
use error::Error;
use std::result::Result;
use values::FloatValue;
use values::IntValue;

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds an integer comparison with `predicate`.
  ///
  /// Operands must be integers from the builder's module with the same type.
  /// An `Unknown` predicate returns `ErrorKind::InvalidArgument` with
  /// `unknown integer comparison predicate`.
  public func build_icmp<'b>(
    self: *'b Builder<'m, 'ctx>,
    predicate: IntPredicate,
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
    let code = match predicate.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_icmp(
      self.raw_handle(),
      code,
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

  /// Builds a floating-point comparison with `predicate`.
  ///
  /// Operands must be floating-point values from the builder's module with
  /// the same type. An `Unknown` predicate returns `ErrorKind::InvalidArgument`
  /// with `unknown floating-point comparison predicate`. The result is an
  /// `i1` integer value.
  public func build_fcmp<'b>(
    self: *'b Builder<'m, 'ctx>,
    predicate: RealPredicate,
    lhs: FloatValue<'m, 'ctx>,
    rhs: FloatValue<'m, 'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match validate_float_binary_operands(self, lhs, rhs) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match predicate.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_fcmp(
      self.raw_handle(),
      code,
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
