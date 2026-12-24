//! LLVM atomic read-modify-write operations.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Operation of an `atomicrmw` instruction.
///
/// The numeric codes mirror `LLVMAtomicRMWBinOp` for LLVM 23.1.
public enum AtomicRMWBinOp {
  /// Exchange the value.
  Xchg,
  /// Add the value.
  Add,
  /// Subtract the value.
  Sub,
  /// Bitwise AND.
  And,
  /// Bitwise NAND.
  Nand,
  /// Bitwise OR.
  Or,
  /// Bitwise XOR.
  Xor,
  /// Signed maximum.
  Max,
  /// Signed minimum.
  Min,
  /// Unsigned maximum.
  UMax,
  /// Unsigned minimum.
  UMin,
  /// Floating-point add.
  FAdd,
  /// Floating-point subtract.
  FSub,
  /// Floating-point maximum.
  FMax,
  /// Floating-point minimum.
  FMin,
  /// Unsigned increment with wrap to zero.
  UIncWrap,
  /// Unsigned decrement with wrap to the input value.
  UDecWrap,
  /// Unsigned subtract when it does not wrap.
  USubCond,
  /// Unsigned saturating subtract.
  USubSat,
  /// Floating-point maximum with NaN semantics.
  FMaximum,
  /// Floating-point minimum with NaN semantics.
  FMinimum,
  /// Floating-point maximum that ignores NaN.
  FMaximumNum,
  /// Floating-point minimum that ignores NaN.
  FMinimumNum,
  /// An operation code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for AtomicRMWBinOp {}

impl Clone for AtomicRMWBinOp {
  func clone(self: *AtomicRMWBinOp) -> AtomicRMWBinOp {
    *self
  }
}

impl PartialEq for AtomicRMWBinOp {
  func eq(self: *AtomicRMWBinOp, other: *AtomicRMWBinOp) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for AtomicRMWBinOp {}

impl AtomicRMWBinOp {
  /// Returns the numeric `LLVMAtomicRMWBinOp` code.
  public func code(self: *AtomicRMWBinOp) -> u32 {
    match *self {
      AtomicRMWBinOp::Xchg => 0u32,
      AtomicRMWBinOp::Add => 1u32,
      AtomicRMWBinOp::Sub => 2u32,
      AtomicRMWBinOp::And => 3u32,
      AtomicRMWBinOp::Nand => 4u32,
      AtomicRMWBinOp::Or => 5u32,
      AtomicRMWBinOp::Xor => 6u32,
      AtomicRMWBinOp::Max => 7u32,
      AtomicRMWBinOp::Min => 8u32,
      AtomicRMWBinOp::UMax => 9u32,
      AtomicRMWBinOp::UMin => 10u32,
      AtomicRMWBinOp::FAdd => 11u32,
      AtomicRMWBinOp::FSub => 12u32,
      AtomicRMWBinOp::FMax => 13u32,
      AtomicRMWBinOp::FMin => 14u32,
      AtomicRMWBinOp::UIncWrap => 15u32,
      AtomicRMWBinOp::UDecWrap => 16u32,
      AtomicRMWBinOp::USubCond => 17u32,
      AtomicRMWBinOp::USubSat => 18u32,
      AtomicRMWBinOp::FMaximum => 19u32,
      AtomicRMWBinOp::FMinimum => 20u32,
      AtomicRMWBinOp::FMaximumNum => 21u32,
      AtomicRMWBinOp::FMinimumNum => 22u32,
      AtomicRMWBinOp::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name of this operation.
  public func name(self: *AtomicRMWBinOp) -> *str {
    match *self {
      AtomicRMWBinOp::Xchg => "Xchg",
      AtomicRMWBinOp::Add => "Add",
      AtomicRMWBinOp::Sub => "Sub",
      AtomicRMWBinOp::And => "And",
      AtomicRMWBinOp::Nand => "Nand",
      AtomicRMWBinOp::Or => "Or",
      AtomicRMWBinOp::Xor => "Xor",
      AtomicRMWBinOp::Max => "Max",
      AtomicRMWBinOp::Min => "Min",
      AtomicRMWBinOp::UMax => "UMax",
      AtomicRMWBinOp::UMin => "UMin",
      AtomicRMWBinOp::FAdd => "FAdd",
      AtomicRMWBinOp::FSub => "FSub",
      AtomicRMWBinOp::FMax => "FMax",
      AtomicRMWBinOp::FMin => "FMin",
      AtomicRMWBinOp::UIncWrap => "UIncWrap",
      AtomicRMWBinOp::UDecWrap => "UDecWrap",
      AtomicRMWBinOp::USubCond => "USubCond",
      AtomicRMWBinOp::USubSat => "USubSat",
      AtomicRMWBinOp::FMaximum => "FMaximum",
      AtomicRMWBinOp::FMinimum => "FMinimum",
      AtomicRMWBinOp::FMaximumNum => "FMaximumNum",
      AtomicRMWBinOp::FMinimumNum => "FMinimumNum",
      AtomicRMWBinOp::Unknown(_) => "Unknown",
    }
  }

  /// Converts the operation to a validated LLVM code.
  internal func to_llvm_code(self: *AtomicRMWBinOp) -> Result<u32, Error> {
    let code = (*self).code();
    if code > 22u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unknown atomic RMW operation",
      ));
    }
    Result::Ok(code)
  }
}

/// Converts a raw `LLVMAtomicRMWBinOp` code into the public enum.
internal func atomic_rmw_op_from_code(code: u32) -> AtomicRMWBinOp {
  match code {
    0u32 => AtomicRMWBinOp::Xchg,
    1u32 => AtomicRMWBinOp::Add,
    2u32 => AtomicRMWBinOp::Sub,
    3u32 => AtomicRMWBinOp::And,
    4u32 => AtomicRMWBinOp::Nand,
    5u32 => AtomicRMWBinOp::Or,
    6u32 => AtomicRMWBinOp::Xor,
    7u32 => AtomicRMWBinOp::Max,
    8u32 => AtomicRMWBinOp::Min,
    9u32 => AtomicRMWBinOp::UMax,
    10u32 => AtomicRMWBinOp::UMin,
    11u32 => AtomicRMWBinOp::FAdd,
    12u32 => AtomicRMWBinOp::FSub,
    13u32 => AtomicRMWBinOp::FMax,
    14u32 => AtomicRMWBinOp::FMin,
    15u32 => AtomicRMWBinOp::UIncWrap,
    16u32 => AtomicRMWBinOp::UDecWrap,
    17u32 => AtomicRMWBinOp::USubCond,
    18u32 => AtomicRMWBinOp::USubSat,
    19u32 => AtomicRMWBinOp::FMaximum,
    20u32 => AtomicRMWBinOp::FMinimum,
    21u32 => AtomicRMWBinOp::FMaximumNum,
    22u32 => AtomicRMWBinOp::FMinimumNum,
    other => AtomicRMWBinOp::Unknown(other),
  }
}
