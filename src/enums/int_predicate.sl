//! LLVM integer comparison predicates.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Predicate of an integer comparison instruction.
///
/// The numeric codes mirror `LLVMIntPredicate` for LLVM 23.1.
public enum IntPredicate {
  /// Equal.
  Eq,
  /// Not equal.
  Ne,
  /// Unsigned greater than.
  Ugt,
  /// Unsigned greater than or equal.
  Uge,
  /// Unsigned less than.
  Ult,
  /// Unsigned less than or equal.
  Ule,
  /// Signed greater than.
  Sgt,
  /// Signed greater than or equal.
  Sge,
  /// Signed less than.
  Slt,
  /// Signed less than or equal.
  Sle,
  /// A predicate code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for IntPredicate {}

impl Clone for IntPredicate {
  func clone(self: *IntPredicate) -> IntPredicate {
    *self
  }
}

impl PartialEq for IntPredicate {
  func eq(self: *IntPredicate, other: *IntPredicate) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for IntPredicate {}

impl IntPredicate {
  /// Returns the numeric `LLVMIntPredicate` code.
  public func code(self: *IntPredicate) -> u32 {
    match *self {
      IntPredicate::Eq => 32u32,
      IntPredicate::Ne => 33u32,
      IntPredicate::Ugt => 34u32,
      IntPredicate::Uge => 35u32,
      IntPredicate::Ult => 36u32,
      IntPredicate::Ule => 37u32,
      IntPredicate::Sgt => 38u32,
      IntPredicate::Sge => 39u32,
      IntPredicate::Slt => 40u32,
      IntPredicate::Sle => 41u32,
      IntPredicate::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name of this predicate.
  public func name(self: *IntPredicate) -> *str {
    match *self {
      IntPredicate::Eq => "Eq",
      IntPredicate::Ne => "Ne",
      IntPredicate::Ugt => "Ugt",
      IntPredicate::Uge => "Uge",
      IntPredicate::Ult => "Ult",
      IntPredicate::Ule => "Ule",
      IntPredicate::Sgt => "Sgt",
      IntPredicate::Sge => "Sge",
      IntPredicate::Slt => "Slt",
      IntPredicate::Sle => "Sle",
      IntPredicate::Unknown(_) => "Unknown",
    }
  }

  /// Converts the predicate to its validated LLVM code.
  internal func to_llvm_code(self: *IntPredicate) -> Result<u32, Error> {
    let code = (*self).code();
    if code < 32u32 || code > 41u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unknown integer comparison predicate",
      ));
    }
    Result::Ok(code)
  }
}
