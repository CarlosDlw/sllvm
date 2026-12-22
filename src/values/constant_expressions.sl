//! Constant-expression operations on [`ConstantValue`].
//!
//! Each method validates operand kinds, matching types, vector shapes, and
//! cast preconditions in the FFI layer before calling LLVM. Invalid operands
//! return typed errors instead of invalid constant expressions.

module values;

use error::Error;
use std::result::Result;
use std::vec::Vec;
use types::Type;

func expression_from_raw<'ctx>(
  raw: ffi::LLVMValueRef,
  context: *'ctx context::Context,
) -> Result<ConstantValue<'ctx>, Error> {
  ConstantValue::from_raw(raw, context)
}

impl<'ctx> ConstantValue<'ctx> {
  /// Returns the arithmetic negation of this integer constant.
  public func neg(self: *ConstantValue<'ctx>) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_neg((*self).context.raw_handle(), (*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns the no-signed-wrap negation of this integer constant.
  public func nsw_neg(
    self: *ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_nsw_neg((*self).context.raw_handle(), (*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns the bitwise complement of this integer constant.
  public func not(self: *ConstantValue<'ctx>) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_not((*self).context.raw_handle(), (*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  func binary_integer_expression(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
    operation: u32,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let context = (*self).context.raw_handle();
    let raw = match operation {
      0u32 => ffi::raw_const_add(context, (*self).raw, other.raw),
      1u32 => ffi::raw_const_nsw_add(context, (*self).raw, other.raw),
      2u32 => ffi::raw_const_nuw_add(context, (*self).raw, other.raw),
      3u32 => ffi::raw_const_sub(context, (*self).raw, other.raw),
      4u32 => ffi::raw_const_nsw_sub(context, (*self).raw, other.raw),
      5u32 => ffi::raw_const_nuw_sub(context, (*self).raw, other.raw),
      _ => ffi::raw_const_xor(context, (*self).raw, other.raw),
    };
    let value = match raw {
      Result::Ok(raw_value) => raw_value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(value, (*self).context)
  }

  /// Returns the sum of two integer constants of the same type.
  public func add(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.binary_integer_expression(other, 0u32)
  }

  /// Returns the no-signed-wrap sum of two integer constants.
  public func nsw_add(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.binary_integer_expression(other, 1u32)
  }

  /// Returns the no-unsigned-wrap sum of two integer constants.
  public func nuw_add(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.binary_integer_expression(other, 2u32)
  }

  /// Returns the difference of two integer constants of the same type.
  public func sub(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.binary_integer_expression(other, 3u32)
  }

  /// Returns the no-signed-wrap difference of two integer constants.
  public func nsw_sub(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.binary_integer_expression(other, 4u32)
  }

  /// Returns the no-unsigned-wrap difference of two integer constants.
  public func nuw_sub(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.binary_integer_expression(other, 5u32)
  }

  /// Returns the bitwise exclusive-or of two integer constants.
  public func xor(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.binary_integer_expression(other, 6u32)
  }

  /// Returns a truncation of this integer constant to `destination`.
  public func trunc(
    self: *ConstantValue<'ctx>,
    destination: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_trunc(
      (*self).context.raw_handle(),
      (*self).raw,
      destination.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns a pointer-to-integer cast of this pointer constant.
  public func ptr_to_int(
    self: *ConstantValue<'ctx>,
    destination: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_ptr_to_int(
      (*self).context.raw_handle(),
      (*self).raw,
      destination.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns an integer-to-pointer cast of this integer constant.
  public func int_to_ptr(
    self: *ConstantValue<'ctx>,
    destination: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_int_to_ptr(
      (*self).context.raw_handle(),
      (*self).raw,
      destination.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns a bit cast of this constant to `destination`.
  public func bit_cast(
    self: *ConstantValue<'ctx>,
    destination: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_bit_cast(
      (*self).context.raw_handle(),
      (*self).raw,
      destination.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns an address-space cast of this pointer constant.
  public func addr_space_cast(
    self: *ConstantValue<'ctx>,
    destination: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_addr_space_cast(
      (*self).context.raw_handle(),
      (*self).raw,
      destination.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns a trunc or bit cast selected from the types.
  public func trunc_or_bit_cast(
    self: *ConstantValue<'ctx>,
    destination: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_trunc_or_bit_cast(
      (*self).context.raw_handle(),
      (*self).raw,
      destination.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns a pointer cast of this pointer constant.
  public func pointer_cast(
    self: *ConstantValue<'ctx>,
    destination: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_pointer_cast(
      (*self).context.raw_handle(),
      (*self).raw,
      destination.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  func gep_with_flags_impl(
    self: *ConstantValue<'ctx>,
    source_type: Type<'ctx>,
    indices: *[ConstantValue<'ctx>],
    flags: GEPNoWrapFlags,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let count = indices.len();
    let mut raw_indices = match Vec::<ffi::LLVMValueRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(error::ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      raw_indices.push(indices[index].raw);
      index += 1usize;
    }
    let raw = match ffi::raw_const_gep(
      (*self).context.raw_handle(),
      source_type.raw_handle(),
      (*self).raw,
      raw_indices.as_mut_ptr(),
      count,
      flags.bits(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns a GEP constant expression with no no-wrap flags.
  public func gep(
    self: *ConstantValue<'ctx>,
    source_type: Type<'ctx>,
    indices: *[ConstantValue<'ctx>],
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.gep_with_flags_impl(source_type, indices, GEPNoWrapFlags::none())
  }

  /// Returns an in-bounds GEP constant expression.
  public func in_bounds_gep(
    self: *ConstantValue<'ctx>,
    source_type: Type<'ctx>,
    indices: *[ConstantValue<'ctx>],
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.gep_with_flags_impl(source_type, indices, GEPNoWrapFlags::in_bounds())
  }

  /// Returns a GEP constant expression with explicit no-wrap flags.
  public func gep_with_flags(
    self: *ConstantValue<'ctx>,
    source_type: Type<'ctx>,
    indices: *[ConstantValue<'ctx>],
    flags: GEPNoWrapFlags,
  ) -> Result<ConstantValue<'ctx>, Error> {
    self.gep_with_flags_impl(source_type, indices, flags)
  }

  /// Returns an extractelement constant expression.
  public func extract_element(
    self: *ConstantValue<'ctx>,
    index: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_extract_element(
      (*self).context.raw_handle(),
      (*self).raw,
      index.raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns an insertelement constant expression.
  public func insert_element(
    self: *ConstantValue<'ctx>,
    element: ConstantValue<'ctx>,
    index: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_insert_element(
      (*self).context.raw_handle(),
      (*self).raw,
      element.raw,
      index.raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }

  /// Returns a shufflevector constant expression.
  public func shuffle_vector(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
    mask: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_shuffle_vector(
      (*self).context.raw_handle(),
      (*self).raw,
      other.raw,
      mask.raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    expression_from_raw(raw, (*self).context)
  }
}
