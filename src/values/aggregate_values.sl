//! Borrowed struct, array, and vector value handles.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// A borrowed handle to an LLVM struct-typed value.
public struct StructValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  instruction_scoped: bool,
  epoch: u64,
}

impl<'m, 'ctx> Copy for StructValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for StructValue<'m, 'ctx> {
  func clone(self: *StructValue<'m, 'ctx>) -> StructValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> StructValue<'m, 'ctx> {
  /// Wraps a live struct-typed value after checking its LLVM type kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<StructValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let raw_type = match ffi::raw_value_type(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_struct(raw_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a struct",
      ));
    }
    let captured = match typed_value_epoch(raw, owner) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(StructValue {
      raw: raw,
      owner: owner,
      context: context,
      instruction_scoped: captured.0,
      epoch: captured.1,
    })
  }

  /// Rejects a handle whose backing instruction was deleted.
  internal func ensure_current(
    self: *StructValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    typed_value_ensure_current(
      (*self).owner,
      (*self).instruction_scoped,
      (*self).epoch,
    )
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(self: *StructValue<'m, 'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this value.
  internal func raw_owner_module(
    self: *StructValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns this value as a generic [`Value`] handle.
  public func to_value(
    self: *StructValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the struct type of this value.
  public func value_type(
    self: *StructValue<'m, 'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Returns the value name as an owned `String`.
  public func name(self: *StructValue<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the value name with `name`.
  public func set_name(
    self: *StructValue<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Reports whether both handles name the same LLVM value.
  public func is_same(
    self: *StructValue<'m, 'ctx>,
    other: StructValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}

/// A borrowed handle to an LLVM array-typed value.
public struct ArrayValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  instruction_scoped: bool,
  epoch: u64,
}

impl<'m, 'ctx> Copy for ArrayValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for ArrayValue<'m, 'ctx> {
  func clone(self: *ArrayValue<'m, 'ctx>) -> ArrayValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> ArrayValue<'m, 'ctx> {
  /// Wraps a live array-typed value after checking its LLVM type kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<ArrayValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let raw_type = match ffi::raw_value_type(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_array(raw_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not an array",
      ));
    }
    let captured = match typed_value_epoch(raw, owner) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(ArrayValue {
      raw: raw,
      owner: owner,
      context: context,
      instruction_scoped: captured.0,
      epoch: captured.1,
    })
  }

  /// Rejects a handle whose backing instruction was deleted.
  internal func ensure_current(
    self: *ArrayValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    typed_value_ensure_current(
      (*self).owner,
      (*self).instruction_scoped,
      (*self).epoch,
    )
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(self: *ArrayValue<'m, 'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this value.
  internal func raw_owner_module(
    self: *ArrayValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns this value as a generic [`Value`] handle.
  public func to_value(
    self: *ArrayValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the array type of this value.
  public func value_type(
    self: *ArrayValue<'m, 'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Returns the number of elements in the array type.
  public func element_count(
    self: *ArrayValue<'m, 'ctx>,
  ) -> Result<u64, Error> {
    let ty = match self.value_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_array_length(ty.raw_handle())
  }

  /// Returns the value name as an owned `String`.
  public func name(self: *ArrayValue<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the value name with `name`.
  public func set_name(
    self: *ArrayValue<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Reports whether both handles name the same LLVM value.
  public func is_same(
    self: *ArrayValue<'m, 'ctx>,
    other: ArrayValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}

/// A borrowed handle to an LLVM vector-typed value.
public struct VectorValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  instruction_scoped: bool,
  epoch: u64,
}

impl<'m, 'ctx> Copy for VectorValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for VectorValue<'m, 'ctx> {
  func clone(self: *VectorValue<'m, 'ctx>) -> VectorValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> VectorValue<'m, 'ctx> {
  /// Wraps a live vector-typed value after checking its LLVM type kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<VectorValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let raw_type = match ffi::raw_value_type(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_vector(raw_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a vector",
      ));
    }
    let captured = match typed_value_epoch(raw, owner) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(VectorValue {
      raw: raw,
      owner: owner,
      context: context,
      instruction_scoped: captured.0,
      epoch: captured.1,
    })
  }

  /// Rejects a handle whose backing instruction was deleted.
  internal func ensure_current(
    self: *VectorValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    typed_value_ensure_current(
      (*self).owner,
      (*self).instruction_scoped,
      (*self).epoch,
    )
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(self: *VectorValue<'m, 'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this value.
  internal func raw_owner_module(
    self: *VectorValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns this value as a generic [`Value`] handle.
  public func to_value(
    self: *VectorValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the vector type of this value.
  public func value_type(
    self: *VectorValue<'m, 'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Returns the number of elements in the vector type.
  public func element_count(
    self: *VectorValue<'m, 'ctx>,
  ) -> Result<u32, Error> {
    let ty = match self.value_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_vector_length(ty.raw_handle())
  }

  /// Returns the value name as an owned `String`.
  public func name(self: *VectorValue<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the value name with `name`.
  public func set_name(
    self: *VectorValue<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Reports whether both handles name the same LLVM value.
  public func is_same(
    self: *VectorValue<'m, 'ctx>,
    other: VectorValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}

impl<'m, 'ctx> Value<'m, 'ctx> {
  /// Converts this value to a [`StructValue`] when its type is a struct.
  public func to_struct_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<StructValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    StructValue::from_raw(raw, (*self).raw_owner_module(), (*self).raw_context_owner())
  }

  /// Converts this value to an [`ArrayValue`] when its type is an array.
  public func to_array_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<ArrayValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ArrayValue::from_raw(raw, (*self).raw_owner_module(), (*self).raw_context_owner())
  }

  /// Converts this value to a [`VectorValue`] when its type is a vector.
  public func to_vector_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<VectorValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    VectorValue::from_raw(raw, (*self).raw_owner_module(), (*self).raw_context_owner())
  }
}

impl<'m, 'ctx> InstructionValue<'m, 'ctx> {
  /// Returns a [`PointerValue`] view when this instruction produces a pointer.
  public func as_pointer_value(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    PointerValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns a [`StructValue`] view when this instruction produces a struct.
  public func as_struct_value(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<StructValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    StructValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns an [`ArrayValue`] view when this instruction produces an array.
  public func as_array_value(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<ArrayValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ArrayValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns a [`VectorValue`] view when this instruction produces a vector.
  public func as_vector_value(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<VectorValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    VectorValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }
}
