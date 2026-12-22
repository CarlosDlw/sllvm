//! Context-owned inline-assembly values.
//!
//! [`InlineAsmValue`] is a `Copy` borrowed handle tied to its context. LLVM
//! owns the value; the handle never disposes it. Every query checks the
//! `InlineAsm` value kind before reaching LLVM.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use types::Type;

/// A borrowed, context-owned LLVM inline-assembly value.
public struct InlineAsmValue<'ctx> {
  raw: ffi::LLVMValueRef,
  context: *'ctx Context,
}

impl<'ctx> Copy for InlineAsmValue<'ctx> {}

impl<'ctx> Clone for InlineAsmValue<'ctx> {
  func clone(self: *InlineAsmValue<'ctx>) -> InlineAsmValue<'ctx> {
    *self
  }
}

impl<'ctx> InlineAsmValue<'ctx> {
  /// Wraps a live value handle after checking context and kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    context: *'ctx Context,
  ) -> Result<InlineAsmValue<'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    match ffi::require_value_context(raw, context.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if code != 24u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not an inline assembly value",
      ));
    }
    Result::Ok(InlineAsmValue {
      raw: raw,
      context: context,
    })
  }

  /// Returns the private LLVM handle for internal operations.
  internal func raw_handle(self: *InlineAsmValue<'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the context that owns this value.
  public func context(self: *InlineAsmValue<'ctx>) -> *'ctx Context {
    (*self).context
  }

  /// Reports whether both handles name the same inline-assembly value.
  public func is_same(
    self: *InlineAsmValue<'ctx>,
    other: InlineAsmValue<'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns the assembly template text as an owned `String`.
  public func asm_string(self: *InlineAsmValue<'ctx>) -> Result<String, Error> {
    ffi::raw_inline_asm_string((*self).raw)
  }

  /// Returns the constraint text as an owned `String`.
  public func constraints(self: *InlineAsmValue<'ctx>) -> Result<String, Error> {
    ffi::raw_inline_asm_constraints((*self).raw)
  }

  /// Returns the assembly syntax dialect.
  public func dialect(
    self: *InlineAsmValue<'ctx>,
  ) -> Result<InlineAsmDialect, Error> {
    let code = match ffi::raw_inline_asm_dialect((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(dialect_from_code(code))
  }

  /// Returns the function signature type of this inline assembly.
  public func function_type(
    self: *InlineAsmValue<'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    let raw_type = match ffi::raw_inline_asm_function_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Reports whether the inline assembly has side effects.
  public func has_side_effects(self: *InlineAsmValue<'ctx>) -> bool {
    match ffi::raw_inline_asm_has_side_effects((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    }
  }

  /// Reports whether the inline assembly needs an aligned stack.
  public func needs_aligned_stack(self: *InlineAsmValue<'ctx>) -> bool {
    match ffi::raw_inline_asm_needs_aligned_stack((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    }
  }

  /// Reports whether the inline assembly can unwind.
  public func can_unwind(self: *InlineAsmValue<'ctx>) -> bool {
    match ffi::raw_inline_asm_can_unwind((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    }
  }

  /// Returns the text of this inline assembly as LLVM prints it.
  public func print_to_string(
    self: *InlineAsmValue<'ctx>,
  ) -> Result<String, Error> {
    ffi::raw_print_value_to_string((*self).raw)
  }
}

impl Context {
  /// Creates an inline-assembly value in this context.
  ///
  /// `function_type` must be a function type in this context. The assembly
  /// template and constraints must not contain an interior zero byte; such
  /// input returns `ErrorKind::NulInString`. Only `Att` and `Intel` dialects
  /// are valid for construction.
  public func inline_asm<'ctx>(
    self: *'ctx Context,
    function_type: Type<'ctx>,
    asm_string: *str,
    constraints: *str,
    has_side_effects: bool,
    is_align_stack: bool,
    dialect: InlineAsmDialect,
    can_throw: bool,
  ) -> Result<InlineAsmValue<'ctx>, Error> {
    let dialect_code = match dialect {
      InlineAsmDialect::Att => 0u32,
      InlineAsmDialect::Intel => 1u32,
      InlineAsmDialect::Unknown(_) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "inline assembly dialect must be 0 (ATT) or 1 (Intel)",
        ));
      }
    };
    let raw = match ffi::raw_get_inline_asm(
      self.raw_handle(),
      function_type.raw_handle(),
      asm_string,
      constraints,
      has_side_effects,
      is_align_stack,
      dialect_code,
      can_throw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InlineAsmValue::from_raw(raw, self)
  }
}
