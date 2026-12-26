//! Codegen optimization levels for target-machine options.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Optimization level requested from a target machine.
///
/// The numeric codes mirror `LLVMCodeGenOptLevel` for LLVM 23.1. Unknown
/// numeric codes are preserved through `Unknown(u32)` and rejected before
/// calling LLVM.
public enum CodeGenOptimizationLevel {
  /// No optimization.
  None,
  /// Less than the default optimization.
  Less,
  /// Default optimization.
  Default,
  /// Aggressive optimization.
  Aggressive,
  /// An optimization code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for CodeGenOptimizationLevel {}

impl Clone for CodeGenOptimizationLevel {
  func clone(
    self: *CodeGenOptimizationLevel,
  ) -> CodeGenOptimizationLevel {
    *self
  }
}

impl PartialEq for CodeGenOptimizationLevel {
  func eq(
    self: *CodeGenOptimizationLevel,
    other: *CodeGenOptimizationLevel,
  ) -> bool {
    match *self {
      CodeGenOptimizationLevel::Unknown(code) => match *other {
        CodeGenOptimizationLevel::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        CodeGenOptimizationLevel::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for CodeGenOptimizationLevel {}

impl CodeGenOptimizationLevel {
  /// Returns the numeric `LLVMCodeGenOptLevel` code.
  public func code(self: *CodeGenOptimizationLevel) -> u32 {
    match *self {
      CodeGenOptimizationLevel::None => 0u32,
      CodeGenOptimizationLevel::Less => 1u32,
      CodeGenOptimizationLevel::Default => 2u32,
      CodeGenOptimizationLevel::Aggressive => 3u32,
      CodeGenOptimizationLevel::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *CodeGenOptimizationLevel) -> *str {
    match *self {
      CodeGenOptimizationLevel::None => "None",
      CodeGenOptimizationLevel::Less => "Less",
      CodeGenOptimizationLevel::Default => "Default",
      CodeGenOptimizationLevel::Aggressive => "Aggressive",
      CodeGenOptimizationLevel::Unknown(_) => "Unknown",
    }
  }

  /// Converts the level to a validated LLVM code.
  internal func to_llvm_code(
    self: *CodeGenOptimizationLevel,
  ) -> Result<u32, Error> {
    match *self {
      CodeGenOptimizationLevel::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "codegen optimization level code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
