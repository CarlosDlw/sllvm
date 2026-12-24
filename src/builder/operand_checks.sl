//! Shared operand and option validation helpers for extended builder methods.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use types::Type;
use values::PointerValue;
use values::Value;

/// Validates a value's module ownership, liveness, and returns its raw handle
/// and raw type.
func require_value_operand<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: Value<'m, 'ctx>,
) -> Result<(ffi::LLVMValueRef, ffi::LLVMTypeRef), Error> {
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    value.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  let raw = match value.raw_handle() {
    Result::Ok(handle) => handle,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw_type = match ffi::raw_value_type(raw) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok((raw, raw_type))
}

/// Validates a value operand and requires a scalar or vector pointer type.
func require_pointer_operand<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: Value<'m, 'ctx>,
  message: *str,
) -> Result<(ffi::LLVMValueRef, ffi::LLVMTypeRef), Error> {
  let operand = match require_value_operand(builder, value) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !ffi::type_is_pointer_or_pointer_vector(operand.1) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  Result::Ok(operand)
}

/// Requires a scalar pointer value.
func require_scalar_pointer_operand<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: Value<'m, 'ctx>,
  message: *str,
) -> Result<ffi::LLVMValueRef, Error> {
  let operand = match require_value_operand(builder, value) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !ffi::type_is_pointer(operand.1) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  Result::Ok(operand.0)
}

/// Validates a borrowed pointer handle and returns its raw LLVM handle.
func require_pointer_handle<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  pointer: PointerValue<'m, 'ctx>,
) -> Result<ffi::LLVMValueRef, Error> {
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    pointer.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "pointer value belongs to a different LLVM module",
    ));
  }
  match pointer.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(pointer.raw_handle())
}

/// Requires an integer value operand.
func require_integer_operand<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: Value<'m, 'ctx>,
  message: *str,
) -> Result<(ffi::LLVMValueRef, ffi::LLVMTypeRef), Error> {
  let operand = match require_value_operand(builder, value) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !ffi::type_is_integer(operand.1) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  Result::Ok(operand)
}

/// Requires a context-owned, sized, first-class type.
func require_sized_type<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  ty: Type<'ctx>,
  message: *str,
) -> Result<ffi::LLVMTypeRef, Error> {
  match ffi::require_type_context(ty.raw_handle(), builder.raw_context_handle()) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !ffi::type_is_valid_function_param(ty.raw_handle()) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  Result::Ok(ty.raw_handle())
}

/// Validates an optional memory alignment in bytes.
///
/// Zero means unspecified; any other value must be a power of two.
func validate_memory_alignment(alignment: u32) -> Result<(), Error> {
  if alignment != 0u32 && (alignment & (alignment - 1u32)) != 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "alignment must be a power of two or zero",
    ));
  }
  Result::Ok(())
}

/// Requires a value to have the same type identity as `expected_type`.
func require_type_match(
  actual_type: ffi::LLVMTypeRef,
  expected_type: ffi::LLVMTypeRef,
  message: *str,
) -> Result<(), Error> {
  if actual_type as usize != expected_type as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  Result::Ok(())
}
