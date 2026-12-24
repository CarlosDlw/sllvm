//! GEP builders for [`Builder`].
//!
//! Every method validates the source type, base pointer, full index walk, and
//! vector shapes before LLVM is called.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;
use types::Type;
use values::GEPNoWrapFlags;
use values::PointerValue;
use values::Value;

const VALUE_KIND_CONSTANT_INT: u32 = 18u32;

/// Validates a GEP source type, base, and index walk.
func validate_gep_operands<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  source_type: Type<'ctx>,
  pointer: Value<'m, 'ctx>,
  indices: *[Value<'m, 'ctx>],
) -> Result<(), Error> {
  match ffi::require_type_context(
    source_type.raw_handle(),
    builder.raw_context_handle(),
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !ffi::type_is_sized(source_type.raw_handle()) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "GEP source type must be a sized type",
    ));
  }
  let base = match require_pointer_operand(
    builder,
    pointer,
    "GEP base must be a pointer or pointer vector",
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let count = indices.len();
  if count > 4_294_967_295usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many GEP indices",
    ));
  }
  let mut chosen_shape: ffi::LLVMTypeRef = if ffi::type_is_vector(base.1) {
    base.1
  } else {
    0usize as ffi::LLVMTypeRef
  };
  let mut current: ffi::LLVMTypeRef = source_type.raw_handle();
  let mut position = 0usize;
  while position < count {
    let operand = match require_value_operand(builder, indices[position]) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match ffi::require_gep_integer_index_type(operand.1) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    chosen_shape = match ffi::merge_gep_vector_shape(chosen_shape, operand.1) {
      Result::Ok(shape) => shape,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if position > 0usize {
      let current_kind = ffi::type_kind(current);
      if current_kind == 10u32 || current_kind == 11u32 || current_kind == 13u32 || current_kind == 17u32 {
        if current_kind == 10u32 {
          if ffi::type_is_vector(operand.1) || !ffi::type_is_integer(operand.1) {
            return Result::Err(Error::with_message(
              ErrorKind::InvalidArgument,
              "GEP struct index must be an i32 integer constant",
            ));
          }
          let width = match ffi::raw_integer_bit_width(operand.1) {
            Result::Ok(bits) => bits,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          if width != 32u32 {
            return Result::Err(Error::with_message(
              ErrorKind::InvalidArgument,
              "GEP struct index must be an i32 integer constant",
            ));
          }
          let value_kind = match ffi::raw_value_kind(operand.0) {
            Result::Ok(code) => code,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          if value_kind != VALUE_KIND_CONSTANT_INT {
            return Result::Err(Error::with_message(
              ErrorKind::InvalidArgument,
              "GEP struct index must be an i32 integer constant",
            ));
          }
          let field_index = match ffi::raw_const_int_zext(operand.0) {
            Result::Ok(value) => value,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          let field_count = match ffi::raw_struct_element_count(current) {
            Result::Ok(value) => value as u64,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          if field_index >= field_count {
            return Result::Err(Error::with_message(
              ErrorKind::InvalidArgument,
              "GEP struct index is out of range",
            ));
          }
          let field = match ffi::raw_struct_element_type(
            current,
            field_index as usize,
          ) {
            Result::Ok(value) => value,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          if !ffi::type_is_sized(field) {
            return Result::Err(Error::with_message(
              ErrorKind::InvalidArgument,
              "GEP cannot index into an unsized element type",
            ));
          }
          current = field;
        } else {
          let element = match ffi::raw_element_type(current) {
            Result::Ok(value) => value,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          if !ffi::type_is_sized(element) {
            return Result::Err(Error::with_message(
              ErrorKind::InvalidArgument,
              "GEP cannot index into an unsized element type",
            ));
          }
          current = element;
        }
      } else {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "GEP cannot index into a non-aggregate type",
        ));
      }
    }
    position += 1usize;
  }
  Result::Ok(())
}

/// Collects validated index handles into a C array.
func collect_gep_indices<'m, 'ctx>(
  indices: *[Value<'m, 'ctx>],
) -> Result<Vec<ffi::LLVMValueRef>, Error> {
  let count = indices.len();
  let mut raw_indices = match Vec::<ffi::LLVMValueRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    let raw = match indices[index].raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    raw_indices.push(raw);
    index += 1usize;
  }
  Result::Ok(raw_indices)
}

func build_gep_handle<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  source_type: Type<'ctx>,
  pointer: Value<'m, 'ctx>,
  indices: *[Value<'m, 'ctx>],
  flags: u32,
  name: *str,
) -> Result<ffi::LLVMValueRef, Error> {
  match validate_gep_operands(builder, source_type, pointer, indices) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_pointer = match pointer.raw_handle() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut raw_indices = match collect_gep_indices(indices) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  ffi::raw_build_gep_with_flags(
    builder.raw_handle(),
    source_type.raw_handle(),
    raw_pointer,
    raw_indices.as_mut_ptr(),
    indices.len(),
    name,
    flags,
  )
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds a GEP without no-wrap flags.
  ///
  /// The source type must be sized and in the builder's context; the base must
  /// be a pointer or pointer vector; every index must be an integer or integer
  /// vector with matching vector shapes. Struct indices must be i32 integer
  /// constants in range. The result type follows the base pointer shape.
  public func build_gep<'b>(
    self: *'b Builder<'m, 'ctx>,
    source_type: Type<'ctx>,
    pointer: Value<'m, 'ctx>,
    indices: *[Value<'m, 'ctx>],
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match build_gep_handle(
      self,
      source_type,
      pointer,
      indices,
      0u32,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an in-bounds GEP.
  public func build_in_bounds_gep<'b>(
    self: *'b Builder<'m, 'ctx>,
    source_type: Type<'ctx>,
    pointer: Value<'m, 'ctx>,
    indices: *[Value<'m, 'ctx>],
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_gep_operands(self, source_type, pointer, indices) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_pointer = match pointer.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_indices = match collect_gep_indices(indices) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_in_bounds_gep2(
      self.raw_handle(),
      source_type.raw_handle(),
      raw_pointer,
      raw_indices.as_mut_ptr(),
      indices.len(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a GEP with explicit no-wrap flags.
  public func build_gep_with_flags<'b>(
    self: *'b Builder<'m, 'ctx>,
    source_type: Type<'ctx>,
    pointer: Value<'m, 'ctx>,
    indices: *[Value<'m, 'ctx>],
    flags: GEPNoWrapFlags,
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match build_gep_handle(
      self,
      source_type,
      pointer,
      indices,
      flags.bits(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a struct GEP at field `index`.
  ///
  /// `struct_type` must be a struct type in the builder's context and `index`
  /// must be below its field count.
  public func build_struct_gep<'b>(
    self: *'b Builder<'m, 'ctx>,
    struct_type: Type<'ctx>,
    pointer: PointerValue<'m, 'ctx>,
    index: u32,
    name: *str,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::require_type_context(
      struct_type.raw_handle(),
      self.raw_context_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::type_is_struct(struct_type.raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "struct GEP type must be a struct type",
      ));
    }
    let field_count = match ffi::raw_struct_element_count(struct_type.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index as usize >= field_count {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "GEP struct index is out of range",
      ));
    }
    let raw_pointer = match require_pointer_handle(self, pointer) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_struct_gep2(
      self.raw_handle(),
      struct_type.raw_handle(),
      raw_pointer,
      index,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    PointerValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
