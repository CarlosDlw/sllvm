//! LLVM global-value visibility.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Symbol visibility of a global value, mirroring `LLVMVisibility`.
public enum Visibility {
  /// The target's default symbol visibility.
  Default,
  /// Hidden from other modules.
  Hidden,
  /// Exported but not preemptible.
  Protected,
  /// A visibility code not defined by this LLVM baseline.
  Unknown(u32),
}

impl Copy for Visibility {}

impl Clone for Visibility {
  func clone(self: *Visibility) -> Visibility {
    *self
  }
}

impl PartialEq for Visibility {
  func eq(self: *Visibility, other: *Visibility) -> bool {
    match *self {
      Visibility::Unknown(code) => match *other {
        Visibility::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        Visibility::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for Visibility {}

impl Visibility {
  /// Returns the numeric `LLVMVisibility` code.
  public func code(self: *Visibility) -> u32 {
    match *self {
      Visibility::Default => 0u32,
      Visibility::Hidden => 1u32,
      Visibility::Protected => 2u32,
      Visibility::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *Visibility) -> *str {
    match *self {
      Visibility::Default => "Default",
      Visibility::Hidden => "Hidden",
      Visibility::Protected => "Protected",
      Visibility::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM visibility code, preserving unknown codes.
  internal func from_code(code: u32) -> Visibility {
    match code {
      0u32 => Visibility::Default,
      1u32 => Visibility::Hidden,
      2u32 => Visibility::Protected,
      other => Visibility::Unknown(other),
    }
  }

  /// Requires a known visibility code for an LLVM setter.
  internal func to_llvm_code(self: *Visibility) -> Result<u32, Error> {
    match *self {
      Visibility::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "visibility code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
