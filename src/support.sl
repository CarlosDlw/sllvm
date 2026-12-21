//! Support queries shared by the whole library.
//!
//! This module reports the LLVM version loaded by the process and validates it
//! against the baseline this build targets. Version-specific FFI declarations
//! live in internal modules selected by the package feature `llvm_23_1`; the
//! default feature set selects the LLVM 23.1 baseline.

module support;

use error::Error;
use error::ErrorKind;
use std::fmt::Developer;
use std::fmt::Error as FmtError;
use std::fmt::Format;
use std::fmt::Formatter;
use std::fmt::Human;
use std::result::Result;

/// The LLVM major version this build of sllvm targets.
public const SUPPORTED_LLVM_MAJOR: u32 = 23;

/// The LLVM minor version this build of sllvm targets.
public const SUPPORTED_LLVM_MINOR: u32 = 1;

/// The three-component version reported by the loaded LLVM library.
public struct LlvmVersion {
  /// Major version number.
  public major: u32,
  /// Minor version number.
  public minor: u32,
  /// Patch version number.
  public patch: u32,
}

impl Copy for LlvmVersion {}

impl Clone for LlvmVersion {
  func clone(self: *LlvmVersion) -> LlvmVersion {
    *self
  }
}

impl PartialEq for LlvmVersion {
  func eq(self: *LlvmVersion, other: *LlvmVersion) -> bool {
    (*self).major == (*other).major
      && (*self).minor == (*other).minor
      && (*self).patch == (*other).patch
  }
}

impl Eq for LlvmVersion {}

impl Format<Human> for LlvmVersion {
  func fmt(self: *LlvmVersion, f: *mut Formatter) -> Result<(), FmtError> {
    f.unsigned((*self).major as u128, 32)?;
    f.text(".")?;
    f.unsigned((*self).minor as u128, 32)?;
    f.text(".")?;
    f.unsigned((*self).patch as u128, 32)
  }
}

impl Format<Developer> for LlvmVersion {
  func fmt(self: *LlvmVersion, f: *mut Formatter) -> Result<(), FmtError> {
    f.text("LlvmVersion { major: ")?;
    f.unsigned((*self).major as u128, 32)?;
    f.text(", minor: ")?;
    f.unsigned((*self).minor as u128, 32)?;
    f.text(", patch: ")?;
    f.unsigned((*self).patch as u128, 32)?;
    f.text(" }")
  }
}

/// Returns the version of the LLVM library loaded by this process.
///
/// The value comes from `LLVMGetVersion` at call time; it is not a
/// compile-time constant.
public func llvm_version() -> LlvmVersion {
  let raw = ffi::raw_llvm_version();
  LlvmVersion {
    major: raw.0,
    minor: raw.1,
    patch: raw.2,
  }
}

/// Reports whether `version` is compatible with this sllvm build.
///
/// Compatibility requires the baseline major and minor version (`23.1`). Any
/// patch number of that minor line is accepted; a different major or minor
/// version is rejected before target use.
public func is_supported_version(version: LlvmVersion) -> bool {
  version.major == SUPPORTED_LLVM_MAJOR
    && version.minor == SUPPORTED_LLVM_MINOR
}

/// Validates `version` against this sllvm build.
///
/// Returns `ErrorKind::UnsupportedVersion` with the found and required
/// versions when the major or minor version differs.
public func require_supported_version(
  version: LlvmVersion,
) -> Result<(), Error> {
  if is_supported_version(version) {
    return Result::Ok(());
  }
  let message = format!(
    "unsupported LLVM version {}.{}.{}; sllvm requires {}.{}",
    version.major,
    version.minor,
    version.patch,
    SUPPORTED_LLVM_MAJOR,
    SUPPORTED_LLVM_MINOR,
  );
  Result::Err(Error::with_message(
    ErrorKind::UnsupportedVersion,
    message.as_str(),
  ))
}
