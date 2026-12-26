//! LLVM unnamed-address modes.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Address-significance of a global value, mirroring `LLVMUnnamedAddr`.
public enum UnnamedAddr {
  /// The address is significant and must be preserved.
  NoUnnamedAddr,
  /// The address is insignificant within the module.
  LocalUnnamedAddr,
  /// The address is globally insignificant.
  GlobalUnnamedAddr,
  /// An unnamed-address mode not defined by this LLVM baseline.
  Unknown(u32),
}

impl Copy for UnnamedAddr {}

impl Clone for UnnamedAddr {
  func clone(self: *UnnamedAddr) -> UnnamedAddr {
    *self
  }
}

impl PartialEq for UnnamedAddr {
  func eq(self: *UnnamedAddr, other: *UnnamedAddr) -> bool {
    match *self {
      UnnamedAddr::Unknown(code) => match *other {
        UnnamedAddr::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        UnnamedAddr::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for UnnamedAddr {}

impl UnnamedAddr {
  /// Returns the numeric `LLVMUnnamedAddr` code.
  public func code(self: *UnnamedAddr) -> u32 {
    match *self {
      UnnamedAddr::NoUnnamedAddr => 0u32,
      UnnamedAddr::LocalUnnamedAddr => 1u32,
      UnnamedAddr::GlobalUnnamedAddr => 2u32,
      UnnamedAddr::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *UnnamedAddr) -> *str {
    match *self {
      UnnamedAddr::NoUnnamedAddr => "NoUnnamedAddr",
      UnnamedAddr::LocalUnnamedAddr => "LocalUnnamedAddr",
      UnnamedAddr::GlobalUnnamedAddr => "GlobalUnnamedAddr",
      UnnamedAddr::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM unnamed-address code, preserving unknown codes.
  internal func from_code(code: u32) -> UnnamedAddr {
    match code {
      0u32 => UnnamedAddr::NoUnnamedAddr,
      1u32 => UnnamedAddr::LocalUnnamedAddr,
      2u32 => UnnamedAddr::GlobalUnnamedAddr,
      other => UnnamedAddr::Unknown(other),
    }
  }

  /// Requires a known unnamed-address code for an LLVM setter.
  internal func to_llvm_code(self: *UnnamedAddr) -> Result<u32, Error> {
    match *self {
      UnnamedAddr::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unnamed address code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
