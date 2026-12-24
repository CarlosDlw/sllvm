//! Borrowed pointer-typed value handles.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// A borrowed handle to an LLVM pointer-typed value.
///
/// The handle may refer to a pointer constant, global, parameter, or
/// instruction result. Dropping the module while the handle is live is a
/// compile error.
public struct PointerValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  instruction_scoped: bool,
  epoch: u64,
}

impl<'m, 'ctx> Copy for PointerValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for PointerValue<'m, 'ctx> {
  func clone(self: *PointerValue<'m, 'ctx>) -> PointerValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> PointerValue<'m, 'ctx> {
  /// Wraps a live pointer-typed value after checking its LLVM type kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let raw_type = match ffi::raw_value_type(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_pointer(raw_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a pointer",
      ));
    }
    let captured = match typed_value_epoch(raw, owner) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(PointerValue {
      raw: raw,
      owner: owner,
      context: context,
      instruction_scoped: captured.0,
      epoch: captured.1,
    })
  }

  /// Rejects a handle whose backing instruction was deleted.
  internal func ensure_current(
    self: *PointerValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    typed_value_ensure_current(
      (*self).owner,
      (*self).instruction_scoped,
      (*self).epoch,
    )
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(
    self: *PointerValue<'m, 'ctx>,
  ) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this value.
  internal func raw_owner_module(
    self: *PointerValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns this value as a generic [`Value`] handle.
  public func to_value(
    self: *PointerValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the pointer type of this value in the owning context.
  public func value_type(
    self: *PointerValue<'m, 'ctx>,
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

  /// Returns the address space of the pointer type.
  public func address_space(
    self: *PointerValue<'m, 'ctx>,
  ) -> Result<u32, Error> {
    let ty = match self.value_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_pointer_address_space(ty.raw_handle())
  }

  /// Returns the value name as an owned `String`.
  public func name(self: *PointerValue<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the value name with `name`.
  ///
  /// Values whose kind has no name slot return `ErrorKind::InvalidArgument`
  /// with `value does not support naming`.
  public func set_name(
    self: *PointerValue<'m, 'ctx>,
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
    self: *PointerValue<'m, 'ctx>,
    other: PointerValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}

impl<'m, 'ctx> Value<'m, 'ctx> {
  /// Converts this value to a [`PointerValue`] when its type is a pointer.
  public func to_pointer_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    PointerValue::from_raw(raw, (*self).raw_owner_module(), (*self).raw_context_owner())
  }
}
