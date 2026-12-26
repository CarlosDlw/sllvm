//! Universal module-owned value handle.
//!
//! [`Value`] wraps any LLVM value reachable from a module: constants, global
//! values, basic blocks, arguments, and instructions. The handle records the
//! deletion epoch of the object category it refers to, so a stale handle is
//! rejected before LLVM dereferences it.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// Epoch scope of a value handle.
const VALUE_EPOCH_NONE: u32 = 0u32;
const VALUE_EPOCH_GLOBAL: u32 = 1u32;
const VALUE_EPOCH_BLOCK: u32 = 2u32;
const VALUE_EPOCH_INSTRUCTION: u32 = 3u32;

/// A borrowed, module-owned handle to any LLVM value.
///
/// The handle is `Copy` and tied to the module region. Dropping or mutably
/// borrowing the module while it is live is a compile error.
public struct Value<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  internal context: *'ctx Context,
  epoch_scope: u32,
  epoch: u64,
}

impl<'m, 'ctx> Copy for Value<'m, 'ctx> {}

impl<'m, 'ctx> Clone for Value<'m, 'ctx> {
  func clone(self: *Value<'m, 'ctx>) -> Value<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> Value<'m, 'ctx> {
  /// Wraps a live LLVM value handle and captures its deletion epoch scope.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<Value<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let scope: u32 = if code == 1u32 {
      VALUE_EPOCH_BLOCK
    } else if code == 25u32 {
      VALUE_EPOCH_INSTRUCTION
    } else if code == 6u32 || code == 7u32 || code == 8u32 {
      VALUE_EPOCH_GLOBAL
    } else {
      VALUE_EPOCH_NONE
    };
    let epoch: u64 = if scope == VALUE_EPOCH_GLOBAL {
      owner.global_epoch()
    } else if scope == VALUE_EPOCH_BLOCK {
      owner.block_epoch()
    } else if scope == VALUE_EPOCH_INSTRUCTION {
      owner.instruction_epoch()
    } else {
      0u64
    };
    Result::Ok(Value {
      raw: raw,
      owner: owner,
      context: context,
      epoch_scope: scope,
      epoch: epoch,
    })
  }

  /// Rejects a handle whose backing LLVM object was deleted.
  internal func ensure_current(self: *Value<'m, 'ctx>) -> Result<(), Error> {
    let current: u64 = if (*self).epoch_scope == VALUE_EPOCH_GLOBAL {
      (*self).owner.global_epoch()
    } else if (*self).epoch_scope == VALUE_EPOCH_BLOCK {
      (*self).owner.block_epoch()
    } else if (*self).epoch_scope == VALUE_EPOCH_INSTRUCTION {
      (*self).owner.instruction_epoch()
    } else {
      (*self).epoch
    };
    if current != (*self).epoch {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle after validating the epoch.
  internal func raw_handle(
    self: *Value<'m, 'ctx>,
  ) -> Result<ffi::LLVMValueRef, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok((*self).raw)
  }

  /// Returns the module that owns this value handle.
  internal func raw_owner_module(
    self: *Value<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the context owner pointer of this value handle.
  internal func raw_context_owner(self: *Value<'m, 'ctx>) -> *'ctx Context {
    (*self).context
  }

  /// Returns the classified kind of this value.
  public func kind(self: *Value<'m, 'ctx>) -> Result<ValueKind, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_value_kind((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(value_kind_from_code(code))
  }

  /// Returns the type of this value in the owning context.
  public func value_type(
    self: *Value<'m, 'ctx>,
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
  public func name(self: *Value<'m, 'ctx>) -> Result<String, Error> {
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
  /// with `value does not support naming`. An interior zero byte returns
  /// `ErrorKind::NulInString`; an empty string clears the name.
  public func set_name(
    self: *Value<'m, 'ctx>,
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

  /// Reports whether this value is an LLVM constant.
  public func is_constant(self: *Value<'m, 'ctx>) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if (*self).raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    Result::Ok(ffi::raw_value_is_constant((*self).raw))
  }

  /// Returns the text of this value as LLVM prints it.
  public func print_to_string(
    self: *Value<'m, 'ctx>,
  ) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_print_value_to_string((*self).raw)
  }

  /// Reports whether both handles name the same LLVM value.
  public func is_same(
    self: *Value<'m, 'ctx>,
    other: Value<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Converts this value to an [`IntValue`] when it is an integer.
  public func to_int_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Converts this value to a [`FloatValue`] when it has a floating-point
  /// type.
  public func to_float_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Converts this value to a [`FunctionValue`] when it is a function.
  public func to_function_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<FunctionValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if code != 5u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a function",
      ));
    }
    Result::Ok(FunctionValue::from_raw(
      raw,
      (*self).owner,
      (*self).context,
      (*self).owner.global_epoch(),
    ))
  }

  /// Converts this value to an [`InstructionValue`] when it is an instruction.
  public func to_instruction_value(
    self: *Value<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }
}

impl<'ctx> Module<'ctx> {
  /// Wraps a context-owned constant as a module-bound [`Value`].
  ///
  /// The constant must belong to this module's context; a foreign context
  /// returns `ErrorKind::WrongOwner` with
  /// `value belongs to a different LLVM context`.
  public func value_of_constant<'m>(
    self: *'m Module<'ctx>,
    constant: ConstantValue<'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match ffi::require_value_context(constant.raw_handle(), self.raw_context()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw(constant.raw_handle(), self, self.raw_context_owner())
  }
}
