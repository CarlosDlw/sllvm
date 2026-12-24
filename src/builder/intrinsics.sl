//! Memory intrinsic builders for [`Builder`].
//!
//! Operand types and alignments are validated before LLVM is called.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use values::InstructionValue;
use values::IntValue;
use values::PointerValue;

func require_intrinsic_length<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  length: IntValue<'m, 'ctx>,
) -> Result<ffi::LLVMValueRef, Error> {
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    length.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  let ty = match length.value_type() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !ffi::type_is_integer(ty.raw_handle()) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "memory intrinsic length must be an integer",
    ));
  }
  Result::Ok(length.raw_handle())
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds an `llvm.memset` intrinsic call.
  ///
  /// `pointer` must be a scalar pointer. `value` must be an i8 integer.
  /// `length` must be an integer. `alignment` zero omits the explicit
  /// alignment; any other value must be a power of two.
  public func build_memset<'b>(
    self: *'b Builder<'m, 'ctx>,
    pointer: PointerValue<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
    length: IntValue<'m, 'ctx>,
    alignment: u32,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_pointer = match require_pointer_handle(self, pointer) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !same_module(
      self.raw_module_owner().raw_handle(),
      value.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    let value_type = match value.value_type() {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let value_width = match ffi::raw_integer_bit_width(value_type.raw_handle()) {
      Result::Ok(bits) => bits,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if value_width != 8u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "memset value must be an i8 integer",
      ));
    }
    let raw_length = match require_intrinsic_length(self, length) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_memory_alignment(alignment) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_memset(
      self.raw_handle(),
      raw_pointer,
      value.raw_handle(),
      raw_length,
      alignment,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `llvm.memcpy` intrinsic call.
  ///
  /// Both pointers must be scalar pointers in the builder's module, `size`
  /// must be an integer, and each alignment must be zero or a power of two.
  public func build_memcpy<'b>(
    self: *'b Builder<'m, 'ctx>,
    destination: PointerValue<'m, 'ctx>,
    destination_alignment: u32,
    source: PointerValue<'m, 'ctx>,
    source_alignment: u32,
    size: IntValue<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_destination = match require_pointer_handle(self, destination) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_source = match require_pointer_handle(self, source) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_size = match require_intrinsic_length(self, size) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_memory_alignment(destination_alignment) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_memory_alignment(source_alignment) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_memcpy(
      self.raw_handle(),
      raw_destination,
      destination_alignment,
      raw_source,
      source_alignment,
      raw_size,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `llvm.memmove` intrinsic call.
  ///
  /// Validation matches [`Builder::build_memcpy`].
  public func build_memmove<'b>(
    self: *'b Builder<'m, 'ctx>,
    destination: PointerValue<'m, 'ctx>,
    destination_alignment: u32,
    source: PointerValue<'m, 'ctx>,
    source_alignment: u32,
    size: IntValue<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_destination = match require_pointer_handle(self, destination) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_source = match require_pointer_handle(self, source) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_size = match require_intrinsic_length(self, size) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_memory_alignment(destination_alignment) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_memory_alignment(source_alignment) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_memmove(
      self.raw_handle(),
      raw_destination,
      destination_alignment,
      raw_source,
      source_alignment,
      raw_size,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
