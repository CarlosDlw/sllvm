//! Checksum algorithms for debug file descriptors.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Checksum algorithm of a source file.
///
/// The numeric codes mirror `LLVMChecksumKind`. Unknown codes are preserved
/// through `Unknown(u32)` on getters; file construction rejects them before
/// calling LLVM.
public enum ChecksumKind {
  /// MD5 checksum (32 hexadecimal digits).
  MD5,
  /// SHA-1 checksum (40 hexadecimal digits).
  SHA1,
  /// SHA-256 checksum (64 hexadecimal digits).
  SHA256,
  /// A checksum kind not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for ChecksumKind {}

impl Clone for ChecksumKind {
  func clone(self: *ChecksumKind) -> ChecksumKind {
    *self
  }
}

impl PartialEq for ChecksumKind {
  func eq(self: *ChecksumKind, other: *ChecksumKind) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for ChecksumKind {}

impl ChecksumKind {
  /// Returns the numeric `LLVMChecksumKind` code.
  public func code(self: *ChecksumKind) -> u32 {
    match *self {
      ChecksumKind::MD5 => 0u32,
      ChecksumKind::SHA1 => 1u32,
      ChecksumKind::SHA256 => 2u32,
      ChecksumKind::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *ChecksumKind) -> *str {
    match *self {
      ChecksumKind::MD5 => "MD5",
      ChecksumKind::SHA1 => "SHA1",
      ChecksumKind::SHA256 => "SHA256",
      ChecksumKind::Unknown(_) => "Unknown",
    }
  }

  /// Returns the required hexadecimal digit count for a known kind.
  internal func hex_length(self: *ChecksumKind) -> Result<usize, Error> {
    match *self {
      ChecksumKind::MD5 => Result::Ok(32usize),
      ChecksumKind::SHA1 => Result::Ok(40usize),
      ChecksumKind::SHA256 => Result::Ok(64usize),
      ChecksumKind::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "checksum kind code is not supported",
      )),
    }
  }

  internal func from_code(code: u32) -> ChecksumKind {
    match code {
      0u32 => ChecksumKind::MD5,
      1u32 => ChecksumKind::SHA1,
      2u32 => ChecksumKind::SHA256,
      other => ChecksumKind::Unknown(other),
    }
  }

  internal func to_llvm_code(self: *ChecksumKind) -> Result<u32, Error> {
    match *self {
      ChecksumKind::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "checksum kind code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
