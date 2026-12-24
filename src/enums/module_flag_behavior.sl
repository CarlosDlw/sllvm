//! LLVM module flag behaviors.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Behavior of a module flag, mirroring `LLVMModuleFlagBehavior`.
public enum ModuleFlagBehavior {
  /// Reports an error when two values disagree.
  Error,
  /// Reports a warning when two values disagree.
  Warning,
  /// Requires another module flag to have a specified value.
  Require,
  /// Uses this value regardless of other modules.
  Override,
  /// Appends metadata nodes during linking.
  Append,
  /// Appends metadata nodes and drops duplicates during linking.
  AppendUnique,
  /// A behavior code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for ModuleFlagBehavior {}

impl Clone for ModuleFlagBehavior {
  func clone(self: *ModuleFlagBehavior) -> ModuleFlagBehavior {
    *self
  }
}

impl PartialEq for ModuleFlagBehavior {
  func eq(self: *ModuleFlagBehavior, other: *ModuleFlagBehavior) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for ModuleFlagBehavior {}

impl ModuleFlagBehavior {
  /// Returns the numeric `LLVMModuleFlagBehavior` code.
  public func code(self: *ModuleFlagBehavior) -> u32 {
    match *self {
      ModuleFlagBehavior::Error => 0u32,
      ModuleFlagBehavior::Warning => 1u32,
      ModuleFlagBehavior::Require => 2u32,
      ModuleFlagBehavior::Override => 3u32,
      ModuleFlagBehavior::Append => 4u32,
      ModuleFlagBehavior::AppendUnique => 5u32,
      ModuleFlagBehavior::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *ModuleFlagBehavior) -> *str {
    match *self {
      ModuleFlagBehavior::Error => "Error",
      ModuleFlagBehavior::Warning => "Warning",
      ModuleFlagBehavior::Require => "Require",
      ModuleFlagBehavior::Override => "Override",
      ModuleFlagBehavior::Append => "Append",
      ModuleFlagBehavior::AppendUnique => "AppendUnique",
      ModuleFlagBehavior::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM module flag behavior code, preserving unknown codes.
  internal func from_code(code: u32) -> ModuleFlagBehavior {
    match code {
      0u32 => ModuleFlagBehavior::Error,
      1u32 => ModuleFlagBehavior::Warning,
      2u32 => ModuleFlagBehavior::Require,
      3u32 => ModuleFlagBehavior::Override,
      4u32 => ModuleFlagBehavior::Append,
      5u32 => ModuleFlagBehavior::AppendUnique,
      other => ModuleFlagBehavior::Unknown(other),
    }
  }

  /// Requires a known behavior for an LLVM module flag operation.
  internal func to_llvm_code(self: *ModuleFlagBehavior) -> Result<u32, Error> {
    match *self {
      ModuleFlagBehavior::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "module flag behavior code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
