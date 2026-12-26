//! LLVM comdat selection kinds.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Selection kind of a comdat, mirroring `LLVMComdatSelectionKind`.
public enum ComdatSelectionKind {
  /// The linker may select any definition.
  Any,
  /// Every definition must match exactly.
  ExactMatch,
  /// The largest definition wins.
  Largest,
  /// Definitions are not deduplicated.
  NoDeduplicate,
  /// Definitions must have the same size.
  SameSize,
  /// A selection kind not defined by this LLVM baseline.
  Unknown(u32),
}

impl Copy for ComdatSelectionKind {}

impl Clone for ComdatSelectionKind {
  func clone(self: *ComdatSelectionKind) -> ComdatSelectionKind {
    *self
  }
}

impl PartialEq for ComdatSelectionKind {
  func eq(self: *ComdatSelectionKind, other: *ComdatSelectionKind) -> bool {
    match *self {
      ComdatSelectionKind::Unknown(code) => match *other {
        ComdatSelectionKind::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        ComdatSelectionKind::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for ComdatSelectionKind {}

impl ComdatSelectionKind {
  /// Returns the numeric `LLVMComdatSelectionKind` code.
  public func code(self: *ComdatSelectionKind) -> u32 {
    match *self {
      ComdatSelectionKind::Any => 0u32,
      ComdatSelectionKind::ExactMatch => 1u32,
      ComdatSelectionKind::Largest => 2u32,
      ComdatSelectionKind::NoDeduplicate => 3u32,
      ComdatSelectionKind::SameSize => 4u32,
      ComdatSelectionKind::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *ComdatSelectionKind) -> *str {
    match *self {
      ComdatSelectionKind::Any => "Any",
      ComdatSelectionKind::ExactMatch => "ExactMatch",
      ComdatSelectionKind::Largest => "Largest",
      ComdatSelectionKind::NoDeduplicate => "NoDeduplicate",
      ComdatSelectionKind::SameSize => "SameSize",
      ComdatSelectionKind::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM comdat-selection code, preserving unknown codes.
  internal func from_code(code: u32) -> ComdatSelectionKind {
    match code {
      0u32 => ComdatSelectionKind::Any,
      1u32 => ComdatSelectionKind::ExactMatch,
      2u32 => ComdatSelectionKind::Largest,
      3u32 => ComdatSelectionKind::NoDeduplicate,
      4u32 => ComdatSelectionKind::SameSize,
      other => ComdatSelectionKind::Unknown(other),
    }
  }

  /// Requires a known selection kind for an LLVM setter.
  internal func to_llvm_code(self: *ComdatSelectionKind) -> Result<u32, Error> {
    match *self {
      ComdatSelectionKind::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "comdat selection kind code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
