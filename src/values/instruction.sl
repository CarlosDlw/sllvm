//! Instruction value handles owned by a function in a [`Module`].
//!
//! [`InstructionValue`] is a `Copy` borrowed handle for calls and terminators
//! built through the `Builder`. It can expose its value type, name, identity,
//! and—when the result type is an integer—an [`IntValue`] view.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// A borrowed handle to an LLVM instruction value.
///
/// LLVM owns the instruction inside its basic block and module; this handle
/// never disposes LLVM memory. Dropping the module while the handle is live is
/// a compile error.
public struct InstructionValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  internal context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for InstructionValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for InstructionValue<'m, 'ctx> {
  func clone(
    self: *InstructionValue<'m, 'ctx>,
  ) -> InstructionValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> InstructionValue<'m, 'ctx> {
  /// Wraps a live LLVM value after checking that it is an instruction.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    if !ffi::raw_value_is_instruction(raw) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not an instruction",
      ));
    }
    Result::Ok(InstructionValue {
      raw: raw,
      owner: owner,
      context: context,
      epoch: owner.instruction_epoch(),
    })
  }

  /// Rejects a handle whose backing instruction was deleted.
  internal func ensure_current(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.instruction_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "instruction is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle for internal builder operations.
  internal func raw_handle(
    self: *InstructionValue<'m, 'ctx>,
  ) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this instruction.
  internal func raw_owner_module(
    self: *InstructionValue<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the context owner pointer of this instruction.
  internal func raw_context_owner(
    self: *InstructionValue<'m, 'ctx>,
  ) -> *'ctx Context {
    (*self).context
  }

  /// Returns this instruction as a generic [`Value`] handle.
  public func to_value(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the result type of this instruction in the owning context.
  ///
  /// Terminators such as `ret` have the `void` type.
  public func value_type(
    self: *InstructionValue<'m, 'ctx>,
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

  /// Returns the instruction result name as an owned `String`.
  public func name(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the instruction result name with `name`.
  ///
  /// A non-empty name on a void-typed instruction (terminators and void
  /// calls) returns `ErrorKind::InvalidArgument` with
  /// `void instruction cannot have a name`; an empty string is allowed and
  /// clears the name. An interior zero byte returns `ErrorKind::NulInString`
  /// before LLVM is called.
  public func set_name(
    self: *InstructionValue<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if name.len() != 0usize {
      let raw_type = match ffi::raw_value_type((*self).raw) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if ffi::type_is_void(raw_type) {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "void instruction cannot have a name",
        ));
      }
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Returns an [`IntValue`] view when this instruction produces an integer.
  ///
  /// A non-integer result returns `ErrorKind::InvalidArgument` with
  /// `value is not an integer`.
  public func as_int_value(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    IntValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns a [`FloatValue`] view when this instruction produces a
  /// floating-point value.
  ///
  /// A non-floating result returns `ErrorKind::InvalidArgument` with
  /// `value is not a floating-point value`.
  public func as_float_value(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    FloatValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Reports whether both handles name the same LLVM instruction.
  public func is_same(
    self: *InstructionValue<'m, 'ctx>,
    other: InstructionValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
