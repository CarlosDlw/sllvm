//! Global instruction-selection abort modes.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Behavior when global instruction selection cannot lower or select an
/// instruction.
///
/// The numeric codes mirror `LLVMGlobalISelAbortMode` for LLVM 23.1. Unknown
/// numeric codes are preserved through `Unknown(u32)` and rejected before
/// calling LLVM.
public enum GlobalISelAbortMode {
  /// Abort on failure.
  Enable,
  /// Disable aborting.
  Disable,
  /// Disable aborting and emit a diagnostic.
  DisableWithDiag,
  /// An abort-mode code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for GlobalISelAbortMode {}

impl Clone for GlobalISelAbortMode {
  func clone(self: *GlobalISelAbortMode) -> GlobalISelAbortMode {
    *self
  }
}

impl PartialEq for GlobalISelAbortMode {
  func eq(
    self: *GlobalISelAbortMode,
    other: *GlobalISelAbortMode,
  ) -> bool {
    match *self {
      GlobalISelAbortMode::Unknown(code) => match *other {
        GlobalISelAbortMode::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        GlobalISelAbortMode::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for GlobalISelAbortMode {}

impl GlobalISelAbortMode {
  /// Returns the numeric `LLVMGlobalISelAbortMode` code.
  public func code(self: *GlobalISelAbortMode) -> u32 {
    match *self {
      GlobalISelAbortMode::Enable => 0u32,
      GlobalISelAbortMode::Disable => 1u32,
      GlobalISelAbortMode::DisableWithDiag => 2u32,
      GlobalISelAbortMode::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *GlobalISelAbortMode) -> *str {
    match *self {
      GlobalISelAbortMode::Enable => "Enable",
      GlobalISelAbortMode::Disable => "Disable",
      GlobalISelAbortMode::DisableWithDiag => "DisableWithDiag",
      GlobalISelAbortMode::Unknown(_) => "Unknown",
    }
  }

  /// Converts the abort mode to a validated LLVM code.
  internal func to_llvm_code(
    self: *GlobalISelAbortMode,
  ) -> Result<u32, Error> {
    match *self {
      GlobalISelAbortMode::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "global ISel abort mode code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
