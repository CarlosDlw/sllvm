//! LLVM floating-point comparison predicates.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Predicate of a floating-point comparison instruction.
///
/// The numeric codes mirror `LLVMRealPredicate` for LLVM 23.1.
public enum RealPredicate {
  /// Always false.
  False,
  /// Ordered and equal.
  Oeq,
  /// Ordered and greater than.
  Ogt,
  /// Ordered and greater than or equal.
  Oge,
  /// Ordered and less than.
  Olt,
  /// Ordered and less than or equal.
  Ole,
  /// Ordered and not equal.
  One,
  /// Ordered (neither operand is NaN).
  Ord,
  /// Unordered (either operand is NaN).
  Uno,
  /// Unordered or equal.
  Ueq,
  /// Unordered or greater than.
  Ugt,
  /// Unordered or greater than or equal.
  Uge,
  /// Unordered or less than.
  Ult,
  /// Unordered or less than or equal.
  Ule,
  /// Unordered or not equal.
  Une,
  /// Always true.
  True,
  /// A predicate code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for RealPredicate {}

impl Clone for RealPredicate {
  func clone(self: *RealPredicate) -> RealPredicate {
    *self
  }
}

impl PartialEq for RealPredicate {
  func eq(self: *RealPredicate, other: *RealPredicate) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for RealPredicate {}

impl RealPredicate {
  /// Returns the numeric `LLVMRealPredicate` code.
  public func code(self: *RealPredicate) -> u32 {
    match *self {
      RealPredicate::False => 0u32,
      RealPredicate::Oeq => 1u32,
      RealPredicate::Ogt => 2u32,
      RealPredicate::Oge => 3u32,
      RealPredicate::Olt => 4u32,
      RealPredicate::Ole => 5u32,
      RealPredicate::One => 6u32,
      RealPredicate::Ord => 7u32,
      RealPredicate::Uno => 8u32,
      RealPredicate::Ueq => 9u32,
      RealPredicate::Ugt => 10u32,
      RealPredicate::Uge => 11u32,
      RealPredicate::Ult => 12u32,
      RealPredicate::Ule => 13u32,
      RealPredicate::Une => 14u32,
      RealPredicate::True => 15u32,
      RealPredicate::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name of this predicate.
  public func name(self: *RealPredicate) -> *str {
    match *self {
      RealPredicate::False => "False",
      RealPredicate::Oeq => "Oeq",
      RealPredicate::Ogt => "Ogt",
      RealPredicate::Oge => "Oge",
      RealPredicate::Olt => "Olt",
      RealPredicate::Ole => "Ole",
      RealPredicate::One => "One",
      RealPredicate::Ord => "Ord",
      RealPredicate::Uno => "Uno",
      RealPredicate::Ueq => "Ueq",
      RealPredicate::Ugt => "Ugt",
      RealPredicate::Uge => "Uge",
      RealPredicate::Ult => "Ult",
      RealPredicate::Ule => "Ule",
      RealPredicate::Une => "Une",
      RealPredicate::True => "True",
      RealPredicate::Unknown(_) => "Unknown",
    }
  }

  /// Converts the predicate to its validated LLVM code.
  internal func to_llvm_code(self: *RealPredicate) -> Result<u32, Error> {
    let code = (*self).code();
    if code > 15u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unknown floating-point comparison predicate",
      ));
    }
    Result::Ok(code)
  }
}
