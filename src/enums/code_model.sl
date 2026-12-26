//! Code models for target-machine options.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Code model requested from a target machine.
///
/// The numeric codes mirror `LLVMCodeModel` for LLVM 23.1. Unknown numeric
/// codes are preserved through `Unknown(u32)` and rejected before calling
/// LLVM.
public enum CodeModel {
  /// The target's default code model.
  Default,
  /// The JIT default code model.
  JITDefault,
  /// Tiny code model.
  Tiny,
  /// Small code model.
  Small,
  /// Kernel code model.
  Kernel,
  /// Medium code model.
  Medium,
  /// Large code model.
  Large,
  /// A code-model code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for CodeModel {}

impl Clone for CodeModel {
  func clone(self: *CodeModel) -> CodeModel {
    *self
  }
}

impl PartialEq for CodeModel {
  func eq(self: *CodeModel, other: *CodeModel) -> bool {
    match *self {
      CodeModel::Unknown(code) => match *other {
        CodeModel::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        CodeModel::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for CodeModel {}

impl CodeModel {
  /// Returns the numeric `LLVMCodeModel` code.
  public func code(self: *CodeModel) -> u32 {
    match *self {
      CodeModel::Default => 0u32,
      CodeModel::JITDefault => 1u32,
      CodeModel::Tiny => 2u32,
      CodeModel::Small => 3u32,
      CodeModel::Kernel => 4u32,
      CodeModel::Medium => 5u32,
      CodeModel::Large => 6u32,
      CodeModel::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *CodeModel) -> *str {
    match *self {
      CodeModel::Default => "Default",
      CodeModel::JITDefault => "JITDefault",
      CodeModel::Tiny => "Tiny",
      CodeModel::Small => "Small",
      CodeModel::Kernel => "Kernel",
      CodeModel::Medium => "Medium",
      CodeModel::Large => "Large",
      CodeModel::Unknown(_) => "Unknown",
    }
  }

  /// Converts the code model to a validated LLVM code.
  internal func to_llvm_code(self: *CodeModel) -> Result<u32, Error> {
    match *self {
      CodeModel::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "code model code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
