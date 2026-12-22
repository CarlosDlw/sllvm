//! Public classification for LLVM types.
//!
//! [`TypeKind`] mirrors `LLVMTypeKind` for the LLVM 23.1 baseline. Unknown
//! values are preserved instead of being collapsed, so callers can inspect
//! types produced by future LLVM versions without losing information.

module types;

use std::fmt::Developer;
use std::fmt::Error as FmtError;
use std::fmt::Format;
use std::fmt::Formatter;
use std::fmt::Human;
use std::result::Result;

/// The category of an LLVM type.
public enum TypeKind {
  /// The `void` type.
  Void,
  /// The 16-bit IEEE half-precision floating-point type.
  Half,
  /// The 16-bit brain floating-point type.
  BFloat,
  /// The 32-bit IEEE single-precision floating-point type.
  Float,
  /// The 64-bit IEEE double-precision floating-point type.
  Double,
  /// The 80-bit x87 floating-point type.
  X86FP80,
  /// The 128-bit IEEE floating-point type.
  FP128,
  /// The 128-bit PowerPC floating-point type.
  PPCFP128,
  /// The `label` type.
  Label,
  /// An integer type of arbitrary bit width.
  Integer,
  /// A function type.
  Function,
  /// A struct type.
  Struct,
  /// An array type.
  Array,
  /// An opaque pointer type.
  Pointer,
  /// A fixed-width SIMD vector type.
  Vector,
  /// The `metadata` type.
  Metadata,
  /// The `token` type.
  Token,
  /// A scalable SIMD vector type.
  ScalableVector,
  /// The X86 AMX tile type.
  X86AMX,
  /// A target extension type.
  TargetExt,
  /// A byte type of arbitrary bit width.
  Byte,
  /// A kind value not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for TypeKind {}

impl Clone for TypeKind {
  func clone(self: *TypeKind) -> TypeKind {
    *self
  }
}

impl PartialEq for TypeKind {
  func eq(self: *TypeKind, other: *TypeKind) -> bool {
    match *self {
      TypeKind::Void => match *other {
        TypeKind::Void => true,
        _ => false,
      },
      TypeKind::Half => match *other {
        TypeKind::Half => true,
        _ => false,
      },
      TypeKind::BFloat => match *other {
        TypeKind::BFloat => true,
        _ => false,
      },
      TypeKind::Float => match *other {
        TypeKind::Float => true,
        _ => false,
      },
      TypeKind::Double => match *other {
        TypeKind::Double => true,
        _ => false,
      },
      TypeKind::X86FP80 => match *other {
        TypeKind::X86FP80 => true,
        _ => false,
      },
      TypeKind::FP128 => match *other {
        TypeKind::FP128 => true,
        _ => false,
      },
      TypeKind::PPCFP128 => match *other {
        TypeKind::PPCFP128 => true,
        _ => false,
      },
      TypeKind::Label => match *other {
        TypeKind::Label => true,
        _ => false,
      },
      TypeKind::Integer => match *other {
        TypeKind::Integer => true,
        _ => false,
      },
      TypeKind::Function => match *other {
        TypeKind::Function => true,
        _ => false,
      },
      TypeKind::Struct => match *other {
        TypeKind::Struct => true,
        _ => false,
      },
      TypeKind::Array => match *other {
        TypeKind::Array => true,
        _ => false,
      },
      TypeKind::Pointer => match *other {
        TypeKind::Pointer => true,
        _ => false,
      },
      TypeKind::Vector => match *other {
        TypeKind::Vector => true,
        _ => false,
      },
      TypeKind::Metadata => match *other {
        TypeKind::Metadata => true,
        _ => false,
      },
      TypeKind::Token => match *other {
        TypeKind::Token => true,
        _ => false,
      },
      TypeKind::ScalableVector => match *other {
        TypeKind::ScalableVector => true,
        _ => false,
      },
      TypeKind::X86AMX => match *other {
        TypeKind::X86AMX => true,
        _ => false,
      },
      TypeKind::TargetExt => match *other {
        TypeKind::TargetExt => true,
        _ => false,
      },
      TypeKind::Byte => match *other {
        TypeKind::Byte => true,
        _ => false,
      },
      TypeKind::Unknown(left) => match *other {
        TypeKind::Unknown(right) => left == right,
        _ => false,
      },
    }
  }
}

impl Eq for TypeKind {}

impl TypeKind {
  /// Returns the stable developer-facing name of this kind.
  public func name(self: *TypeKind) -> *str {
    match *self {
      TypeKind::Void => "Void",
      TypeKind::Half => "Half",
      TypeKind::BFloat => "BFloat",
      TypeKind::Float => "Float",
      TypeKind::Double => "Double",
      TypeKind::X86FP80 => "X86FP80",
      TypeKind::FP128 => "FP128",
      TypeKind::PPCFP128 => "PPCFP128",
      TypeKind::Label => "Label",
      TypeKind::Integer => "Integer",
      TypeKind::Function => "Function",
      TypeKind::Struct => "Struct",
      TypeKind::Array => "Array",
      TypeKind::Pointer => "Pointer",
      TypeKind::Vector => "Vector",
      TypeKind::Metadata => "Metadata",
      TypeKind::Token => "Token",
      TypeKind::ScalableVector => "ScalableVector",
      TypeKind::X86AMX => "X86AMX",
      TypeKind::TargetExt => "TargetExt",
      TypeKind::Byte => "Byte",
      TypeKind::Unknown(_) => "Unknown",
    }
  }

  /// Returns the lower-case label used in human-readable output.
  public func label(self: *TypeKind) -> *str {
    match *self {
      TypeKind::Void => "void",
      TypeKind::Half => "half",
      TypeKind::BFloat => "bfloat",
      TypeKind::Float => "float",
      TypeKind::Double => "double",
      TypeKind::X86FP80 => "x86_fp80",
      TypeKind::FP128 => "fp128",
      TypeKind::PPCFP128 => "ppc_fp128",
      TypeKind::Label => "label",
      TypeKind::Integer => "integer",
      TypeKind::Function => "function",
      TypeKind::Struct => "struct",
      TypeKind::Array => "array",
      TypeKind::Pointer => "pointer",
      TypeKind::Vector => "vector",
      TypeKind::Metadata => "metadata",
      TypeKind::Token => "token",
      TypeKind::ScalableVector => "scalable vector",
      TypeKind::X86AMX => "x86_amx",
      TypeKind::TargetExt => "target extension",
      TypeKind::Byte => "byte",
      TypeKind::Unknown(_) => "unknown",
    }
  }
}

impl Format<Human> for TypeKind {
  func fmt(self: *TypeKind, f: *mut Formatter) -> Result<(), FmtError> {
    write_compact_kind(*self, f)
  }
}

impl Format<Developer> for TypeKind {
  func fmt(self: *TypeKind, f: *mut Formatter) -> Result<(), FmtError> {
    write_developer_kind(*self, f)
  }
}

/// Converts a raw `LLVMTypeKind` value into the public enum.
func type_kind_from_code(code: u32) -> TypeKind {
  match code {
    0u32 => TypeKind::Void,
    1u32 => TypeKind::Half,
    2u32 => TypeKind::Float,
    3u32 => TypeKind::Double,
    4u32 => TypeKind::X86FP80,
    5u32 => TypeKind::FP128,
    6u32 => TypeKind::PPCFP128,
    7u32 => TypeKind::Label,
    8u32 => TypeKind::Integer,
    9u32 => TypeKind::Function,
    10u32 => TypeKind::Struct,
    11u32 => TypeKind::Array,
    12u32 => TypeKind::Pointer,
    13u32 => TypeKind::Vector,
    14u32 => TypeKind::Metadata,
    16u32 => TypeKind::Token,
    17u32 => TypeKind::ScalableVector,
    18u32 => TypeKind::BFloat,
    19u32 => TypeKind::X86AMX,
    20u32 => TypeKind::TargetExt,
    21u32 => TypeKind::Byte,
    other => TypeKind::Unknown(other),
  }
}

/// Writes the lower-case human label of `kind`, including the numeric code for
/// an unknown LLVM kind value.
func write_compact_kind(
  kind: TypeKind,
  f: *mut Formatter,
) -> Result<(), FmtError> {
  match kind {
    TypeKind::Void => f.text("void"),
    TypeKind::Half => f.text("half"),
    TypeKind::BFloat => f.text("bfloat"),
    TypeKind::Float => f.text("float"),
    TypeKind::Double => f.text("double"),
    TypeKind::X86FP80 => f.text("x86_fp80"),
    TypeKind::FP128 => f.text("fp128"),
    TypeKind::PPCFP128 => f.text("ppc_fp128"),
    TypeKind::Label => f.text("label"),
    TypeKind::Integer => f.text("integer"),
    TypeKind::Function => f.text("function"),
    TypeKind::Struct => f.text("struct"),
    TypeKind::Array => f.text("array"),
    TypeKind::Pointer => f.text("pointer"),
    TypeKind::Vector => f.text("vector"),
    TypeKind::Metadata => f.text("metadata"),
    TypeKind::Token => f.text("token"),
    TypeKind::ScalableVector => f.text("scalable vector"),
    TypeKind::X86AMX => f.text("x86_amx"),
    TypeKind::TargetExt => f.text("target extension"),
    TypeKind::Byte => f.text("byte"),
    TypeKind::Unknown(code) => {
      f.text("unknown(")?;
      f.unsigned(code as u128, 32)?;
      f.text(")")
    }
  }
}

/// Writes the developer form of `kind`, including the numeric code for an
/// unknown LLVM kind value.
func write_developer_kind(
  kind: TypeKind,
  f: *mut Formatter,
) -> Result<(), FmtError> {
  f.text("TypeKind::")?;
  match kind {
    TypeKind::Void => f.text("Void"),
    TypeKind::Half => f.text("Half"),
    TypeKind::BFloat => f.text("BFloat"),
    TypeKind::Float => f.text("Float"),
    TypeKind::Double => f.text("Double"),
    TypeKind::X86FP80 => f.text("X86FP80"),
    TypeKind::FP128 => f.text("FP128"),
    TypeKind::PPCFP128 => f.text("PPCFP128"),
    TypeKind::Label => f.text("Label"),
    TypeKind::Integer => f.text("Integer"),
    TypeKind::Function => f.text("Function"),
    TypeKind::Struct => f.text("Struct"),
    TypeKind::Array => f.text("Array"),
    TypeKind::Pointer => f.text("Pointer"),
    TypeKind::Vector => f.text("Vector"),
    TypeKind::Metadata => f.text("Metadata"),
    TypeKind::Token => f.text("Token"),
    TypeKind::ScalableVector => f.text("ScalableVector"),
    TypeKind::X86AMX => f.text("X86AMX"),
    TypeKind::TargetExt => f.text("TargetExt"),
    TypeKind::Byte => f.text("Byte"),
    TypeKind::Unknown(code) => {
      f.text("Unknown(")?;
      f.unsigned(code as u128, 32)?;
      f.text(")")
    }
  }
}
