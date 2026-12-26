//! Output formats for target-machine emission.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Output format requested from a target machine.
///
/// The numeric codes mirror `LLVMCodeGenFileType` for LLVM 23.1. Unknown
/// numeric codes are preserved through `Unknown(u32)` and rejected before
/// calling LLVM.
public enum CodeGenFileType {
  /// Assembly text output.
  Assembly,
  /// Native object-file output.
  Object,
  /// A file-type code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for CodeGenFileType {}

impl Clone for CodeGenFileType {
  func clone(self: *CodeGenFileType) -> CodeGenFileType {
    *self
  }
}

impl PartialEq for CodeGenFileType {
  func eq(self: *CodeGenFileType, other: *CodeGenFileType) -> bool {
    match *self {
      CodeGenFileType::Unknown(code) => match *other {
        CodeGenFileType::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        CodeGenFileType::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for CodeGenFileType {}

impl CodeGenFileType {
  /// Returns the numeric `LLVMCodeGenFileType` code.
  public func code(self: *CodeGenFileType) -> u32 {
    match *self {
      CodeGenFileType::Assembly => 0u32,
      CodeGenFileType::Object => 1u32,
      CodeGenFileType::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *CodeGenFileType) -> *str {
    match *self {
      CodeGenFileType::Assembly => "Assembly",
      CodeGenFileType::Object => "Object",
      CodeGenFileType::Unknown(_) => "Unknown",
    }
  }

  /// Converts the file type to a validated LLVM code.
  internal func to_llvm_code(self: *CodeGenFileType) -> Result<u32, Error> {
    match *self {
      CodeGenFileType::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "codegen file type code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
