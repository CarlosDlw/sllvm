//! Validated flag sets for builder instructions.
//!
//! [`FastMathFlags`] mirrors `LLVMFastMathFlags` and rejects bits outside the
//! LLVM 23.1 mask. [`IntegerArithmeticFlags`] carries the `nsw`, `nuw`, and
//! `exact` modifiers; each builder validates that its operation accepts every
//! set flag before calling LLVM.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Fast-math flags for floating-point instructions.
///
/// The bits mirror `LLVMFastMathFlags`: `AllowReassoc` (bit 0), `NoNaNs`
/// (bit 1), `NoInfs` (bit 2), `NoSignedZeros` (bit 3), `AllowReciprocal`
/// (bit 4), `AllowContract` (bit 5), and `ApproxFunc` (bit 6).
public struct FastMathFlags {
  raw_bits: u32,
}

impl Copy for FastMathFlags {}

impl Clone for FastMathFlags {
  func clone(self: *FastMathFlags) -> FastMathFlags {
    *self
  }
}

impl FastMathFlags {
  /// Returns an empty flag set.
  public func none() -> FastMathFlags {
    FastMathFlags { raw_bits: 0u32 }
  }

  /// Returns the `allowReassoc` flag.
  public func allow_reassoc() -> FastMathFlags {
    FastMathFlags { raw_bits: 1u32 }
  }

  /// Returns the `noNaNs` flag.
  public func no_nans() -> FastMathFlags {
    FastMathFlags { raw_bits: 2u32 }
  }

  /// Returns the `noInfs` flag.
  public func no_infs() -> FastMathFlags {
    FastMathFlags { raw_bits: 4u32 }
  }

  /// Returns the `noSignedZeros` flag.
  public func no_signed_zeros() -> FastMathFlags {
    FastMathFlags { raw_bits: 8u32 }
  }

  /// Returns the `allowReciprocal` flag.
  public func allow_reciprocal() -> FastMathFlags {
    FastMathFlags { raw_bits: 16u32 }
  }

  /// Returns the `allowContract` flag.
  public func allow_contract() -> FastMathFlags {
    FastMathFlags { raw_bits: 32u32 }
  }

  /// Returns the `approxFunc` flag.
  public func approx_func() -> FastMathFlags {
    FastMathFlags { raw_bits: 64u32 }
  }

  /// Returns every defined fast-math flag.
  public func all() -> FastMathFlags {
    FastMathFlags { raw_bits: 127u32 }
  }

  /// Builds flags from a raw bit mask.
  ///
  /// Bits outside `0..=127` return `ErrorKind::InvalidArgument` with
  /// `unknown fast-math flag`.
  public func from_bits(bits: u32) -> Result<FastMathFlags, Error> {
    if (bits & 0xFFFF_FF80u32) != 0u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unknown fast-math flag",
      ));
    }
    Result::Ok(FastMathFlags { raw_bits: bits })
  }

  /// Returns the raw bit mask.
  public func bits(self: *FastMathFlags) -> u32 {
    (*self).raw_bits
  }

  /// Reports whether every bit in `other` is set in this flag value.
  public func contains(self: *FastMathFlags, other: FastMathFlags) -> bool {
    ((*self).raw_bits & other.raw_bits) == other.raw_bits
  }

  /// Returns the union of two valid flag values.
  public func union(self: *FastMathFlags, other: FastMathFlags) -> FastMathFlags {
    FastMathFlags { raw_bits: (*self).raw_bits | other.raw_bits }
  }

  /// Reports whether no flag bit is set.
  public func is_empty(self: *FastMathFlags) -> bool {
    (*self).raw_bits == 0u32
  }
}

/// Integer arithmetic modifiers for builder instructions.
///
/// `nsw` and `nuw` are valid for `add`, `sub`, `mul`, and `shl`; `exact` is
/// valid for `sdiv`, `udiv`, `lshr`, and `ashr`. Other operations reject
/// non-empty flags before calling LLVM.
public struct IntegerArithmeticFlags {
  raw_nsw: bool,
  raw_nuw: bool,
  raw_exact: bool,
}

impl Copy for IntegerArithmeticFlags {}

impl Clone for IntegerArithmeticFlags {
  func clone(self: *IntegerArithmeticFlags) -> IntegerArithmeticFlags {
    *self
  }
}

impl IntegerArithmeticFlags {
  /// Returns an empty flag set.
  public func none() -> IntegerArithmeticFlags {
    IntegerArithmeticFlags {
      raw_nsw: false,
      raw_nuw: false,
      raw_exact: false,
    }
  }

  /// Returns the `nsw` flag.
  public func nsw() -> IntegerArithmeticFlags {
    IntegerArithmeticFlags {
      raw_nsw: true,
      raw_nuw: false,
      raw_exact: false,
    }
  }

  /// Returns the `nuw` flag.
  public func nuw() -> IntegerArithmeticFlags {
    IntegerArithmeticFlags {
      raw_nsw: false,
      raw_nuw: true,
      raw_exact: false,
    }
  }

  /// Returns the `exact` flag.
  public func exact() -> IntegerArithmeticFlags {
    IntegerArithmeticFlags {
      raw_nsw: false,
      raw_nuw: false,
      raw_exact: true,
    }
  }

  /// Builds a flag set from individual booleans.
  public func from_bools(
    nsw: bool,
    nuw: bool,
    exact: bool,
  ) -> IntegerArithmeticFlags {
    IntegerArithmeticFlags {
      raw_nsw: nsw,
      raw_nuw: nuw,
      raw_exact: exact,
    }
  }

  /// Reports whether the `nsw` flag is set.
  public func has_nsw(self: *IntegerArithmeticFlags) -> bool {
    (*self).raw_nsw
  }

  /// Reports whether the `nuw` flag is set.
  public func has_nuw(self: *IntegerArithmeticFlags) -> bool {
    (*self).raw_nuw
  }

  /// Reports whether the `exact` flag is set.
  public func has_exact(self: *IntegerArithmeticFlags) -> bool {
    (*self).raw_exact
  }

  /// Reports whether no flag is set.
  public func is_empty(self: *IntegerArithmeticFlags) -> bool {
    !(*self).raw_nsw && !(*self).raw_nuw && !(*self).raw_exact
  }
}
