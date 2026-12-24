//! DWARF base-type encodings.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// DWARF `DW_ATE_*` encoding of a basic debug type.
///
/// Unknown codes are preserved through `Unknown(u32)` on getters; basic-type
/// construction rejects them before calling LLVM.
public enum TypeEncoding {
  /// `DW_ATE_void` (0).
  Void,
  /// `DW_ATE_address` (1).
  Address,
  /// `DW_ATE_boolean` (2).
  Boolean,
  /// `DW_ATE_complex_float` (3).
  ComplexFloat,
  /// `DW_ATE_float` (4).
  Float,
  /// `DW_ATE_signed` (5).
  Signed,
  /// `DW_ATE_signed_char` (6).
  SignedChar,
  /// `DW_ATE_unsigned` (7).
  Unsigned,
  /// `DW_ATE_unsigned_char` (8).
  UnsignedChar,
  /// `DW_ATE_imaginary_float` (9).
  ImaginaryFloat,
  /// `DW_ATE_packed_decimal` (10).
  PackedDecimal,
  /// `DW_ATE_numeric_string` (11).
  NumericString,
  /// `DW_ATE_edited` (12).
  Edited,
  /// `DW_ATE_signed_fixed` (13).
  SignedFixed,
  /// `DW_ATE_unsigned_fixed` (14).
  UnsignedFixed,
  /// `DW_ATE_decimal_float` (15).
  DecimalFloat,
  /// `DW_ATE_UTF` (16).
  UTF,
  /// `DW_ATE_UCS` (17).
  UCS,
  /// `DW_ATE_ASCII` (18).
  ASCII,
  /// An encoding code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for TypeEncoding {}

impl Clone for TypeEncoding {
  func clone(self: *TypeEncoding) -> TypeEncoding {
    *self
  }
}

impl PartialEq for TypeEncoding {
  func eq(self: *TypeEncoding, other: *TypeEncoding) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for TypeEncoding {}

impl TypeEncoding {
  /// Returns the numeric DWARF encoding code.
  public func code(self: *TypeEncoding) -> u32 {
    match *self {
      TypeEncoding::Void => 0u32,
      TypeEncoding::Address => 1u32,
      TypeEncoding::Boolean => 2u32,
      TypeEncoding::ComplexFloat => 3u32,
      TypeEncoding::Float => 4u32,
      TypeEncoding::Signed => 5u32,
      TypeEncoding::SignedChar => 6u32,
      TypeEncoding::Unsigned => 7u32,
      TypeEncoding::UnsignedChar => 8u32,
      TypeEncoding::ImaginaryFloat => 9u32,
      TypeEncoding::PackedDecimal => 10u32,
      TypeEncoding::NumericString => 11u32,
      TypeEncoding::Edited => 12u32,
      TypeEncoding::SignedFixed => 13u32,
      TypeEncoding::UnsignedFixed => 14u32,
      TypeEncoding::DecimalFloat => 15u32,
      TypeEncoding::UTF => 16u32,
      TypeEncoding::UCS => 17u32,
      TypeEncoding::ASCII => 18u32,
      TypeEncoding::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *TypeEncoding) -> *str {
    match *self {
      TypeEncoding::Void => "Void",
      TypeEncoding::Address => "Address",
      TypeEncoding::Boolean => "Boolean",
      TypeEncoding::ComplexFloat => "ComplexFloat",
      TypeEncoding::Float => "Float",
      TypeEncoding::Signed => "Signed",
      TypeEncoding::SignedChar => "SignedChar",
      TypeEncoding::Unsigned => "Unsigned",
      TypeEncoding::UnsignedChar => "UnsignedChar",
      TypeEncoding::ImaginaryFloat => "ImaginaryFloat",
      TypeEncoding::PackedDecimal => "PackedDecimal",
      TypeEncoding::NumericString => "NumericString",
      TypeEncoding::Edited => "Edited",
      TypeEncoding::SignedFixed => "SignedFixed",
      TypeEncoding::UnsignedFixed => "UnsignedFixed",
      TypeEncoding::DecimalFloat => "DecimalFloat",
      TypeEncoding::UTF => "UTF",
      TypeEncoding::UCS => "UCS",
      TypeEncoding::ASCII => "ASCII",
      TypeEncoding::Unknown(_) => "Unknown",
    }
  }

  internal func from_code(code: u32) -> TypeEncoding {
    match code {
      0u32 => TypeEncoding::Void,
      1u32 => TypeEncoding::Address,
      2u32 => TypeEncoding::Boolean,
      3u32 => TypeEncoding::ComplexFloat,
      4u32 => TypeEncoding::Float,
      5u32 => TypeEncoding::Signed,
      6u32 => TypeEncoding::SignedChar,
      7u32 => TypeEncoding::Unsigned,
      8u32 => TypeEncoding::UnsignedChar,
      9u32 => TypeEncoding::ImaginaryFloat,
      10u32 => TypeEncoding::PackedDecimal,
      11u32 => TypeEncoding::NumericString,
      12u32 => TypeEncoding::Edited,
      13u32 => TypeEncoding::SignedFixed,
      14u32 => TypeEncoding::UnsignedFixed,
      15u32 => TypeEncoding::DecimalFloat,
      16u32 => TypeEncoding::UTF,
      17u32 => TypeEncoding::UCS,
      18u32 => TypeEncoding::ASCII,
      other => TypeEncoding::Unknown(other),
    }
  }

  internal func to_llvm_code(self: *TypeEncoding) -> Result<u32, Error> {
    match *self {
      TypeEncoding::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "type encoding code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }

  internal func from_ir_name(name: *str) -> Result<TypeEncoding, Error> {
    if enum_text_eq(name, "DW_ATE_void") {
      return Result::Ok(TypeEncoding::Void);
    } else if enum_text_eq(name, "DW_ATE_address") {
      return Result::Ok(TypeEncoding::Address);
    } else if enum_text_eq(name, "DW_ATE_boolean") {
      return Result::Ok(TypeEncoding::Boolean);
    } else if enum_text_eq(name, "DW_ATE_complex_float") {
      return Result::Ok(TypeEncoding::ComplexFloat);
    } else if enum_text_eq(name, "DW_ATE_float") {
      return Result::Ok(TypeEncoding::Float);
    } else if enum_text_eq(name, "DW_ATE_signed") {
      return Result::Ok(TypeEncoding::Signed);
    } else if enum_text_eq(name, "DW_ATE_signed_char") {
      return Result::Ok(TypeEncoding::SignedChar);
    } else if enum_text_eq(name, "DW_ATE_unsigned") {
      return Result::Ok(TypeEncoding::Unsigned);
    } else if enum_text_eq(name, "DW_ATE_unsigned_char") {
      return Result::Ok(TypeEncoding::UnsignedChar);
    } else if enum_text_eq(name, "DW_ATE_imaginary_float") {
      return Result::Ok(TypeEncoding::ImaginaryFloat);
    } else if enum_text_eq(name, "DW_ATE_packed_decimal") {
      return Result::Ok(TypeEncoding::PackedDecimal);
    } else if enum_text_eq(name, "DW_ATE_numeric_string") {
      return Result::Ok(TypeEncoding::NumericString);
    } else if enum_text_eq(name, "DW_ATE_edited") {
      return Result::Ok(TypeEncoding::Edited);
    } else if enum_text_eq(name, "DW_ATE_signed_fixed") {
      return Result::Ok(TypeEncoding::SignedFixed);
    } else if enum_text_eq(name, "DW_ATE_unsigned_fixed") {
      return Result::Ok(TypeEncoding::UnsignedFixed);
    } else if enum_text_eq(name, "DW_ATE_decimal_float") {
      return Result::Ok(TypeEncoding::DecimalFloat);
    } else if enum_text_eq(name, "DW_ATE_UTF") {
      return Result::Ok(TypeEncoding::UTF);
    } else if enum_text_eq(name, "DW_ATE_UCS") {
      return Result::Ok(TypeEncoding::UCS);
    } else if enum_text_eq(name, "DW_ATE_ASCII") {
      return Result::Ok(TypeEncoding::ASCII);
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unsupported type encoding name",
    ))
  }
}
