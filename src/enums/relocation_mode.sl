//! Relocation modes for target-machine options.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Relocation model requested from a target machine.
///
/// The numeric codes mirror `LLVMRelocMode` for LLVM 23.1. Unknown numeric
/// codes are preserved through `Unknown(u32)` and rejected before calling
/// LLVM.
public enum RelocationMode {
  /// The target's default relocation mode.
  Default,
  /// Static relocation.
  Static,
  /// Position-independent code.
  PIC,
  /// Dynamic no-PIC relocation.
  DynamicNoPic,
  /// Read-only position independence.
  ROPI,
  /// Read-write position independence.
  RWPI,
  /// Combined ROPI and RWPI.
  ROPI_RWPI,
  /// A relocation code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for RelocationMode {}

impl Clone for RelocationMode {
  func clone(self: *RelocationMode) -> RelocationMode {
    *self
  }
}

impl PartialEq for RelocationMode {
  func eq(self: *RelocationMode, other: *RelocationMode) -> bool {
    match *self {
      RelocationMode::Unknown(code) => match *other {
        RelocationMode::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        RelocationMode::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for RelocationMode {}

impl RelocationMode {
  /// Returns the numeric `LLVMRelocMode` code.
  public func code(self: *RelocationMode) -> u32 {
    match *self {
      RelocationMode::Default => 0u32,
      RelocationMode::Static => 1u32,
      RelocationMode::PIC => 2u32,
      RelocationMode::DynamicNoPic => 3u32,
      RelocationMode::ROPI => 4u32,
      RelocationMode::RWPI => 5u32,
      RelocationMode::ROPI_RWPI => 6u32,
      RelocationMode::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *RelocationMode) -> *str {
    match *self {
      RelocationMode::Default => "Default",
      RelocationMode::Static => "Static",
      RelocationMode::PIC => "PIC",
      RelocationMode::DynamicNoPic => "DynamicNoPic",
      RelocationMode::ROPI => "ROPI",
      RelocationMode::RWPI => "RWPI",
      RelocationMode::ROPI_RWPI => "ROPI_RWPI",
      RelocationMode::Unknown(_) => "Unknown",
    }
  }

  /// Converts the mode to a validated LLVM code.
  internal func to_llvm_code(self: *RelocationMode) -> Result<u32, Error> {
    match *self {
      RelocationMode::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "relocation mode code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
