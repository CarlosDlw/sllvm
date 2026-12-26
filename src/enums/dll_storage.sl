//! LLVM DLL storage classes.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// DLL storage class of a global value, mirroring `LLVMDLLStorageClass`.
public enum DLLStorageClass {
  /// No DLL storage class.
  Default,
  /// Imported from a DLL.
  DLLImport,
  /// Exported from a DLL.
  DLLExport,
  /// A storage class not defined by this LLVM baseline.
  Unknown(u32),
}

impl Copy for DLLStorageClass {}

impl Clone for DLLStorageClass {
  func clone(self: *DLLStorageClass) -> DLLStorageClass {
    *self
  }
}

impl PartialEq for DLLStorageClass {
  func eq(self: *DLLStorageClass, other: *DLLStorageClass) -> bool {
    match *self {
      DLLStorageClass::Unknown(code) => match *other {
        DLLStorageClass::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        DLLStorageClass::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for DLLStorageClass {}

impl DLLStorageClass {
  /// Returns the numeric `LLVMDLLStorageClass` code.
  public func code(self: *DLLStorageClass) -> u32 {
    match *self {
      DLLStorageClass::Default => 0u32,
      DLLStorageClass::DLLImport => 1u32,
      DLLStorageClass::DLLExport => 2u32,
      DLLStorageClass::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *DLLStorageClass) -> *str {
    match *self {
      DLLStorageClass::Default => "Default",
      DLLStorageClass::DLLImport => "DLLImport",
      DLLStorageClass::DLLExport => "DLLExport",
      DLLStorageClass::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM storage-class code, preserving unknown codes.
  internal func from_code(code: u32) -> DLLStorageClass {
    match code {
      0u32 => DLLStorageClass::Default,
      1u32 => DLLStorageClass::DLLImport,
      2u32 => DLLStorageClass::DLLExport,
      other => DLLStorageClass::Unknown(other),
    }
  }

  /// Requires a known storage-class code for an LLVM setter.
  internal func to_llvm_code(self: *DLLStorageClass) -> Result<u32, Error> {
    match *self {
      DLLStorageClass::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "dll storage class code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
