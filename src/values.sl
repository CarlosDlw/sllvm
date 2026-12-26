//! Typed, module-owned LLVM value handles and instruction utilities.
//!
//! [`IntValue`], [`FloatValue`], [`PointerValue`], [`StructValue`],
//! [`ArrayValue`], [`VectorValue`], [`FunctionValue`], and
//! [`InstructionValue`] are borrowed `Copy` handles tied to the module that
//! owns the underlying LLVM value. LLVM owns value storage; the public structs
//! never expose raw pointers, C handles, or `unsafe`. Typed views validate
//! their type category and check the module instruction epoch so erased
//! instructions cannot be observed through stale handles.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// A borrowed handle to an LLVM integer value.
///
/// The handle is `Copy` and tied to the module region. It may refer to an
/// integer constant, a function parameter, or an instruction result. Dropping
/// the module while the handle is live is a compile error.
public struct IntValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  // Only instruction results can become stale when a block is deleted.
  instruction_scoped: bool,
  epoch: u64,
}

impl<'m, 'ctx> Copy for IntValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for IntValue<'m, 'ctx> {
  func clone(self: *IntValue<'m, 'ctx>) -> IntValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> IntValue<'m, 'ctx> {
  /// Wraps a live integer value handle after checking its LLVM type kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let raw_type = match ffi::raw_value_type(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_integer(raw_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not an integer",
      ));
    }
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let scoped = code == 25u32;
    let epoch: u64 = if scoped { owner.instruction_epoch() } else { 0u64 };
    Result::Ok(IntValue {
      raw: raw,
      owner: owner,
      context: context,
      instruction_scoped: scoped,
      epoch: epoch,
    })
  }

  /// Rejects a handle whose backing instruction was deleted.
  internal func ensure_current(
    self: *IntValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).instruction_scoped
      && (*self).epoch != (*self).owner.instruction_epoch()
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle for internal builder operations.
  internal func raw_handle(self: *IntValue<'m, 'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this value.
  internal func raw_owner_module(
    self: *IntValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns this value as a generic [`Value`] handle.
  public func to_value(
    self: *IntValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the integer type of this value in the owning context.
  public func value_type(self: *IntValue<'m, 'ctx>) -> Result<Type<'ctx>, Error> {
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
  ///
  /// Constants and unnamed instructions return an empty string.
  public func name(self: *IntValue<'m, 'ctx>) -> Result<String, Error> {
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
  /// Only integer values backed by a function parameter or an instruction
  /// result can be named. An integer constant returns
  /// `ErrorKind::InvalidArgument` with `integer constant cannot be named`
  /// before LLVM is called; constants have no name slot in LLVM. An interior
  /// zero byte returns `ErrorKind::NulInString`; an empty string clears the
  /// name.
  public func set_name(
    self: *IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::raw_value_is_instruction((*self).raw)
      && !ffi::raw_value_is_argument((*self).raw)
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "integer constant cannot be named",
      ));
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Reports whether both handles name the same LLVM value.
  public func is_same(
    self: *IntValue<'m, 'ctx>,
    other: IntValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}

/// A borrowed handle to an LLVM function used as a value.
///
/// Obtain one with `Function::as_value`. The handle is `Copy` and tied to the
/// module region; LLVM owns the function storage.
public struct FunctionValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for FunctionValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for FunctionValue<'m, 'ctx> {
  func clone(self: *FunctionValue<'m, 'ctx>) -> FunctionValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> FunctionValue<'m, 'ctx> {
  /// Wraps a live function value handle.
  ///
  /// Callers pass a handle obtained from `Function::as_value`, so LLVM
  /// guarantees a live function value.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
    epoch: u64,
  ) -> FunctionValue<'m, 'ctx> {
    FunctionValue {
      raw: raw,
      owner: owner,
      context: context,
      epoch: epoch,
    }
  }

  /// Rejects a function value created before a module global-value epoch
  /// change.
  internal func ensure_current(
    self: *FunctionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "function value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle for internal builder operations.
  internal func raw_handle(
    self: *FunctionValue<'m, 'ctx>,
  ) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this function value.
  internal func raw_owner_module(
    self: *FunctionValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the function name as an owned `String`.
  public func name(self: *FunctionValue<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the function name with `name`.
  ///
  /// An interior zero byte returns `ErrorKind::NulInString` before LLVM is
  /// called; an empty string clears the name.
  public func set_name(
    self: *FunctionValue<'m, 'ctx>,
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

  /// Returns this function value as a generic [`Value`] handle.
  public func to_value(
    self: *FunctionValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the function signature as a [`Type`] in the owning context.
  public func function_type(
    self: *FunctionValue<'m, 'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_function_type_of((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Reports whether both handles name the same LLVM function value.
  public func is_same(
    self: *FunctionValue<'m, 'ctx>,
    other: FunctionValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
