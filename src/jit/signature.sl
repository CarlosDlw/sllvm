//! Typed C signatures supported by the safe JIT call helpers.
//!
//! Only functions with the default C calling convention and one of these
//! scalar signatures can be invoked through [`JitSymbol`](crate::JitSymbol)
//! typed helpers. Every other function can still be added to the engine and
//! called by other JIT code; direct typed lookup reports the symbol as
//! `Unsupported`.

module jit;

use error::Error;
use std::result::Result;

/// A C ABI function signature recognized by the JIT typed call helpers.
///
/// The numeric LLVM types are the C ABI types `int32_t`, `int64_t`, and
/// `double`. `Unsupported` covers every other shape, including variadic
/// functions and non-default calling conventions.
public enum JitSignature {
  /// `void ()`: no parameters and no return value.
  Void,
  /// `int32_t ()`: no parameters, 32-bit integer result.
  I32,
  /// `int32_t (int32_t)`: one 32-bit integer parameter and result.
  I32FromI32,
  /// `int32_t (int32_t, int32_t)`: two 32-bit integer parameters and result.
  I32FromI32I32,
  /// `int64_t ()`: no parameters, 64-bit integer result.
  I64,
  /// `int64_t (int64_t)`: one 64-bit integer parameter and result.
  I64FromI64,
  /// `int64_t (int64_t, int64_t)`: two 64-bit integer parameters and result.
  I64FromI64I64,
  /// `double ()`: no parameters, double-precision result.
  F64,
  /// `double (double)`: one double-precision parameter and result.
  F64FromF64,
  /// `double (double, double)`: two double-precision parameters and result.
  F64FromF64F64,
  /// A signature not directly callable through the typed helpers.
  Unsupported,
}

impl Copy for JitSignature {}

impl Clone for JitSignature {
  func clone(self: *JitSignature) -> JitSignature {
    *self
  }
}

impl PartialEq for JitSignature {
  func eq(self: *JitSignature, other: *JitSignature) -> bool {
    (*self).name() == (*other).name()
  }
}

impl Eq for JitSignature {}

impl JitSignature {
  /// Returns the stable developer-facing variant name.
  public func name(self: *JitSignature) -> *str {
    match *self {
      JitSignature::Void => "Void",
      JitSignature::I32 => "I32",
      JitSignature::I32FromI32 => "I32FromI32",
      JitSignature::I32FromI32I32 => "I32FromI32I32",
      JitSignature::I64 => "I64",
      JitSignature::I64FromI64 => "I64FromI64",
      JitSignature::I64FromI64I64 => "I64FromI64I64",
      JitSignature::F64 => "F64",
      JitSignature::F64FromF64 => "F64FromF64",
      JitSignature::F64FromF64F64 => "F64FromF64F64",
      JitSignature::Unsupported => "Unsupported",
    }
  }

  /// Returns the human-readable C signature text.
  public func display_name(self: *JitSignature) -> *str {
    match *self {
      JitSignature::Void => "void ()",
      JitSignature::I32 => "i32 ()",
      JitSignature::I32FromI32 => "i32 (i32)",
      JitSignature::I32FromI32I32 => "i32 (i32, i32)",
      JitSignature::I64 => "i64 ()",
      JitSignature::I64FromI64 => "i64 (i64)",
      JitSignature::I64FromI64I64 => "i64 (i64, i64)",
      JitSignature::F64 => "f64 ()",
      JitSignature::F64FromF64 => "f64 (f64)",
      JitSignature::F64FromF64F64 => "f64 (f64, f64)",
      JitSignature::Unsupported => "unsupported",
    }
  }

  /// Reports whether the signature can be invoked through typed helpers.
  public func is_supported(self: *JitSignature) -> bool {
    match *self {
      JitSignature::Unsupported => false,
      _ => true,
    }
  }

  /// Classifies a verified function's LLVM type and calling convention.
  internal func from_function(
    function: ffi::LLVMValueRef,
  ) -> Result<JitSignature, Error> {
    let convention = match ffi::raw_function_call_conv(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if convention != 0u32 {
      return Result::Ok(JitSignature::Unsupported);
    }
    let function_type = match ffi::raw_function_type_of(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let vararg = match ffi::raw_function_type_is_vararg(function_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if vararg {
      return Result::Ok(JitSignature::Unsupported);
    }
    let return_type = match ffi::raw_function_return_type(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let parameters = match ffi::raw_function_type_param_types(function_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let return_kind = scalar_kind(return_type);
    let count = parameters.len();
    if return_kind == 0u32 {
      if count == 0usize {
        return Result::Ok(JitSignature::Void);
      }
      return Result::Ok(JitSignature::Unsupported);
    }
    if return_kind == 1u32 {
      if count == 0usize {
        return Result::Ok(JitSignature::I32);
      }
      if count == 1usize && scalar_kind(parameters[0]) == 1u32 {
        return Result::Ok(JitSignature::I32FromI32);
      }
      if count == 2usize
        && scalar_kind(parameters[0]) == 1u32
        && scalar_kind(parameters[1]) == 1u32
      {
        return Result::Ok(JitSignature::I32FromI32I32);
      }
      return Result::Ok(JitSignature::Unsupported);
    }
    if return_kind == 2u32 {
      if count == 0usize {
        return Result::Ok(JitSignature::I64);
      }
      if count == 1usize && scalar_kind(parameters[0]) == 2u32 {
        return Result::Ok(JitSignature::I64FromI64);
      }
      if count == 2usize
        && scalar_kind(parameters[0]) == 2u32
        && scalar_kind(parameters[1]) == 2u32
      {
        return Result::Ok(JitSignature::I64FromI64I64);
      }
      return Result::Ok(JitSignature::Unsupported);
    }
    if return_kind == 3u32 {
      if count == 0usize {
        return Result::Ok(JitSignature::F64);
      }
      if count == 1usize && scalar_kind(parameters[0]) == 3u32 {
        return Result::Ok(JitSignature::F64FromF64);
      }
      if count == 2usize
        && scalar_kind(parameters[0]) == 3u32
        && scalar_kind(parameters[1]) == 3u32
      {
        return Result::Ok(JitSignature::F64FromF64F64);
      }
      return Result::Ok(JitSignature::Unsupported);
    }
    Result::Ok(JitSignature::Unsupported)
  }
}

/// Maps an LLVM type to the small scalar-kind code used by classification.
///
/// `0` is void, `1` is i32, `2` is i64, `3` is double, and `4` is any other
/// type. Only these scalar shapes are directly callable.
func scalar_kind(ty: ffi::LLVMTypeRef) -> u32 {
  if ffi::type_is_void(ty) {
    return 0u32;
  }
  if ffi::type_is_integer(ty) {
    match ffi::raw_integer_bit_width(ty) {
      Result::Ok(width) => {
        if width == 32u32 {
          return 1u32;
        }
        if width == 64u32 {
          return 2u32;
        }
      }
      Result::Err(_) => {}
    }
    return 4u32;
  }
  if ffi::type_is_double(ty) {
    return 3u32;
  }
  4u32
}
