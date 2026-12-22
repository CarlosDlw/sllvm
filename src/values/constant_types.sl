//! Small public value types used by constant constructors and queries.
//!
//! [`GEPNoWrapFlags`] is a validated bit mask for GEP no-wrap hints.
//! [`RealConstant`] carries a floating-point constant's `f64` approximation
//! and precision-loss flag. [`InlineAsmDialect`] names the inline-assembly
//! syntax dialect.

module values;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// No-wrap flags for constant GEP expressions.
///
/// The flags mirror `LLVMGEPNoWrapFlags`: `InBounds` (bit 0), `NUSW` (bit 1),
/// and `NUW` (bit 2). Construct values with [`GEPNoWrapFlags::none`],
/// [`GEPNoWrapFlags::in_bounds`], [`GEPNoWrapFlags::nusw`],
/// [`GEPNoWrapFlags::nuw`], or [`GEPNoWrapFlags::from_bits`], and combine them
/// with [`GEPNoWrapFlags::union`].
public struct GEPNoWrapFlags {
  raw_bits: u32,
}

impl Copy for GEPNoWrapFlags {}

impl Clone for GEPNoWrapFlags {
  func clone(self: *GEPNoWrapFlags) -> GEPNoWrapFlags {
    *self
  }
}

impl PartialEq for GEPNoWrapFlags {
  func eq(self: *GEPNoWrapFlags, other: *GEPNoWrapFlags) -> bool {
    (*self).raw_bits == (*other).raw_bits
  }
}

impl Eq for GEPNoWrapFlags {}

impl GEPNoWrapFlags {
  /// Returns flags with no bits set.
  public func none() -> GEPNoWrapFlags {
    GEPNoWrapFlags { raw_bits: 0u32 }
  }

  /// Returns the `inbounds` flag.
  public func in_bounds() -> GEPNoWrapFlags {
    GEPNoWrapFlags { raw_bits: 1u32 }
  }

  /// Returns the `nusw` (no unsigned signed wrap) flag.
  public func nusw() -> GEPNoWrapFlags {
    GEPNoWrapFlags { raw_bits: 2u32 }
  }

  /// Returns the `nuw` (no unsigned wrap) flag.
  public func nuw() -> GEPNoWrapFlags {
    GEPNoWrapFlags { raw_bits: 4u32 }
  }

  /// Builds flags from a raw bit mask.
  ///
  /// Bits outside `0..=7` return `ErrorKind::InvalidArgument` with
  /// `unknown GEP no-wrap flag`.
  public func from_bits(bits: u32) -> Result<GEPNoWrapFlags, Error> {
    if (bits & 0xFFFF_FFF8u32) != 0u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unknown GEP no-wrap flag",
      ));
    }
    Result::Ok(GEPNoWrapFlags { raw_bits: bits })
  }

  /// Returns the raw bit mask.
  public func bits(self: *GEPNoWrapFlags) -> u32 {
    (*self).raw_bits
  }

  /// Reports whether every bit in `other` is set in this flag value.
  public func contains(self: *GEPNoWrapFlags, other: GEPNoWrapFlags) -> bool {
    ((*self).raw_bits & other.raw_bits) == other.raw_bits
  }

  /// Returns the union of two valid flag values.
  public func union(
    self: *GEPNoWrapFlags,
    other: GEPNoWrapFlags,
  ) -> GEPNoWrapFlags {
    GEPNoWrapFlags {
      raw_bits: (*self).raw_bits | other.raw_bits,
    }
  }

  /// Reports whether no flag bit is set.
  public func is_empty(self: *GEPNoWrapFlags) -> bool {
    (*self).raw_bits == 0u32
  }
}

/// The `f64` value and precision-loss flag of a floating-point constant.
public struct RealConstant {
  /// The closest `f64` approximation of the constant.
  public value: f64,
  /// True when converting the constant to `f64` lost precision.
  public loses_info: bool,
}

impl Copy for RealConstant {}

impl Clone for RealConstant {
  func clone(self: *RealConstant) -> RealConstant {
    *self
  }
}

/// The syntax dialect of an inline-assembly value.
public enum InlineAsmDialect {
  /// AT&T assembly syntax (LLVM dialect code 0).
  Att,
  /// Intel assembly syntax (LLVM dialect code 1).
  Intel,
  /// A dialect code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for InlineAsmDialect {}

impl Clone for InlineAsmDialect {
  func clone(self: *InlineAsmDialect) -> InlineAsmDialect {
    *self
  }
}

impl PartialEq for InlineAsmDialect {
  func eq(self: *InlineAsmDialect, other: *InlineAsmDialect) -> bool {
    match *self {
      InlineAsmDialect::Att => match *other {
        InlineAsmDialect::Att => true,
        _ => false,
      },
      InlineAsmDialect::Intel => match *other {
        InlineAsmDialect::Intel => true,
        _ => false,
      },
      InlineAsmDialect::Unknown(left) => match *other {
        InlineAsmDialect::Unknown(right) => left == right,
        _ => false,
      },
    }
  }
}

impl Eq for InlineAsmDialect {}

impl InlineAsmDialect {
  /// Returns the numeric LLVM dialect code.
  public func code(self: *InlineAsmDialect) -> u32 {
    match *self {
      InlineAsmDialect::Att => 0u32,
      InlineAsmDialect::Intel => 1u32,
      InlineAsmDialect::Unknown(code) => code,
    }
  }
}

/// Converts an LLVM dialect code into the public enum.
internal func dialect_from_code(code: u32) -> InlineAsmDialect {
  if code == 0u32 {
    return InlineAsmDialect::Att;
  }
  if code == 1u32 {
    return InlineAsmDialect::Intel;
  }
  InlineAsmDialect::Unknown(code)
}
