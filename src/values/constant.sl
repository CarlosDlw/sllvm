//! Context-owned LLVM constants.
//!
//! [`ConstantValue`] is a `Copy` borrowed handle tied to the context that owns
//! the constant. LLVM uniqued constants live for the lifetime of their
//! context, so no destructor is needed. Constructors live in
//! `values/constants.sl`, expression forms in
//! `values/constant_expressions.sl`, and inline-assembly values in
//! `values/inline_asm.sl`.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use std::vec::Vec;
use types::Type;

/// A borrowed, context-owned LLVM constant value.
///
/// The handle is `Copy`; dropping or mutably borrowing the owning context
/// while it is live is a compile error. Every constructor checks context
/// ownership and operand types before calling LLVM.
public struct ConstantValue<'ctx> {
  raw: ffi::LLVMValueRef,
  context: *'ctx Context,
}

impl<'ctx> Copy for ConstantValue<'ctx> {}

impl<'ctx> Clone for ConstantValue<'ctx> {
  func clone(self: *ConstantValue<'ctx>) -> ConstantValue<'ctx> {
    *self
  }
}

func is_context_owned_constant_kind(code: u32) -> bool {
  (code >= 10u32 && code <= 22u32)
    || (code >= 26u32 && code <= 28u32)
}

impl<'ctx> ConstantValue<'ctx> {
  /// Wraps a constant handle after checking context ownership and kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    context: *'ctx Context,
  ) -> Result<ConstantValue<'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    match ffi::require_value_context(raw, context.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::raw_value_is_constant(raw) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a constant",
      ));
    }
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !is_context_owned_constant_kind(code) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a context-owned constant",
      ));
    }
    Result::Ok(ConstantValue {
      raw: raw,
      context: context,
    })
  }

  /// Returns the private LLVM handle for internal operations.
  internal func raw_handle(self: *ConstantValue<'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the context that owns this constant.
  public func context(self: *ConstantValue<'ctx>) -> *'ctx Context {
    (*self).context
  }

  /// Wraps this constant as a module-bound [`Value`] handle.
  ///
  /// The module must belong to the constant's context; a foreign context
  /// returns `ErrorKind::WrongOwner` with
  /// `constant belongs to a different LLVM context`.
  public func to_value<'m>(
    self: *ConstantValue<'ctx>,
    module: *'m Module<'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    if module.raw_context() as usize != (*self).context.raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "constant belongs to a different LLVM context",
      ));
    }
    Value::from_raw((*self).raw, module, (*self).context)
  }

  /// Reports whether both handles name the same LLVM constant.
  public func is_same(
    self: *ConstantValue<'ctx>,
    other: ConstantValue<'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns the value kind of this constant.
  public func kind(self: *ConstantValue<'ctx>) -> ValueKind {
    match ffi::raw_value_kind((*self).raw) {
      Result::Ok(code) => value_kind_from_code(code),
      Result::Err(_) => ValueKind::Unknown(0u32),
    }
  }

  /// Returns the type of this constant in the owning context.
  public func value_type(self: *ConstantValue<'ctx>) -> Result<Type<'ctx>, Error> {
    let raw_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Reports whether this constant is an LLVM null value.
  public func is_null(self: *ConstantValue<'ctx>) -> bool {
    match ffi::raw_const_is_null((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    }
  }

  /// Reports whether this constant is an undef value.
  public func is_undef(self: *ConstantValue<'ctx>) -> bool {
    match ffi::raw_const_is_undef((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    }
  }

  /// Reports whether this constant is a poison value.
  public func is_poison(self: *ConstantValue<'ctx>) -> bool {
    match ffi::raw_const_is_poison((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    }
  }

  /// Returns the text of this constant as LLVM prints it.
  ///
  /// The returned string is owned by Seal; the LLVM message is disposed on
  /// success and on error.
  public func print_to_string(
    self: *ConstantValue<'ctx>,
  ) -> Result<String, Error> {
    ffi::raw_print_value_to_string((*self).raw)
  }

  /// Returns the zero-extended value of an integer constant up to 64 bits.
  ///
  /// Non-integer constants and integers wider than 64 bits return
  /// `ErrorKind::InvalidArgument`.
  public func int_zext(self: *ConstantValue<'ctx>) -> Result<u64, Error> {
    ffi::raw_const_int_zext((*self).raw)
  }

  /// Returns the sign-extended value of an integer constant up to 64 bits.
  ///
  /// Non-integer constants and integers wider than 64 bits return
  /// `ErrorKind::InvalidArgument`.
  public func int_sext(self: *ConstantValue<'ctx>) -> Result<i64, Error> {
    ffi::raw_const_int_sext((*self).raw)
  }

  /// Returns the zero-extended value of a byte constant up to 64 bits.
  public func byte_zext(self: *ConstantValue<'ctx>) -> Result<u64, Error> {
    ffi::raw_const_byte_zext((*self).raw)
  }

  /// Returns the sign-extended value of a byte constant up to 64 bits.
  public func byte_sext(self: *ConstantValue<'ctx>) -> Result<i64, Error> {
    ffi::raw_const_byte_sext((*self).raw)
  }

  /// Returns the `f64` value and precision-loss flag of an FP constant.
  public func real_value(
    self: *ConstantValue<'ctx>,
  ) -> Result<RealConstant, Error> {
    match ffi::raw_const_real_value((*self).raw) {
      Result::Ok(value) => Result::Ok(RealConstant {
        value: value.0,
        loses_info: value.1,
      }),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the string bytes when this constant is a concrete i8 array.
  ///
  /// Constant data arrays, constant arrays of i8 elements, and zeroinitializer
  /// i8 arrays return their exact bytes; embedded NUL bytes are preserved and
  /// the returned vector is an owned Seal copy. Undef, poison, and non-string
  /// constants return `Option::None`.
  public func string_bytes(
    self: *ConstantValue<'ctx>,
  ) -> Result<Option<Vec<u8>>, Error> {
    ffi::raw_const_string_bytes((*self).raw)
  }

  /// Returns the raw host-endian bytes of a data-array or data-vector
  /// constant.
  ///
  /// Other constant kinds return `ErrorKind::InvalidArgument`.
  public func raw_data_bytes(self: *ConstantValue<'ctx>) -> Result<Vec<u8>, Error> {
    ffi::raw_const_data_bytes((*self).raw)
  }

  /// Returns one aggregate element, or `Option::None` when LLVM cannot
  /// determine it.
  public func aggregate_element(
    self: *ConstantValue<'ctx>,
    index: usize,
  ) -> Result<Option<ConstantValue<'ctx>>, Error> {
    let raw = match ffi::raw_const_aggregate_element((*self).raw, index) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        let wrapped = match ConstantValue::from_raw(value, (*self).context) {
          Result::Ok(element) => element,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(wrapped))
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Returns the opcode when this constant is a constant expression.
  ///
  /// Other constant kinds return `ErrorKind::InvalidArgument` with
  /// `value is not a constant expression`.
  public func const_expr_opcode(self: *ConstantValue<'ctx>) -> Result<Opcode, Error> {
    let code = match ffi::raw_const_expression_opcode((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(opcode_from_code(code))
  }
}
