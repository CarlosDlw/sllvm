//! Typed views of function parameters.

module values;

use error::Error;
use functions::Parameter;
use std::result::Result;

impl<'m, 'ctx> Parameter<'m, 'ctx> {
  /// Returns this parameter as a [`PointerValue`] when its type is a pointer.
  public func as_pointer_value(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    PointerValue::from_raw((*self).raw_handle(), (*self).raw_module(), (*self).raw_context_owner())
  }

  /// Returns this parameter as a [`StructValue`] when its type is a struct.
  public func as_struct_value(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<StructValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    StructValue::from_raw((*self).raw_handle(), (*self).raw_module(), (*self).raw_context_owner())
  }

  /// Returns this parameter as an [`ArrayValue`] when its type is an array.
  public func as_array_value(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<ArrayValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ArrayValue::from_raw((*self).raw_handle(), (*self).raw_module(), (*self).raw_context_owner())
  }

  /// Returns this parameter as a [`VectorValue`] when its type is a vector.
  public func as_vector_value(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<VectorValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    VectorValue::from_raw((*self).raw_handle(), (*self).raw_module(), (*self).raw_context_owner())
  }
}
