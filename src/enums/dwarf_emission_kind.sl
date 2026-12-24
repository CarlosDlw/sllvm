//! DWARF emission kinds for compile units.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Amount of debug information emitted for a compile unit.
///
/// The numeric codes mirror `LLVMDWARFEmissionKind`. Unknown codes are
/// preserved through `Unknown(u32)` on getters; compile-unit construction
/// rejects them before calling LLVM.
public enum DWARFEmissionKind {
  /// No debug information.
  None,
  /// Full debug information including types and variables.
  Full,
  /// Only line tables.
  LineTablesOnly,
  /// An emission kind not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for DWARFEmissionKind {}

impl Clone for DWARFEmissionKind {
  func clone(self: *DWARFEmissionKind) -> DWARFEmissionKind {
    *self
  }
}

impl PartialEq for DWARFEmissionKind {
  func eq(self: *DWARFEmissionKind, other: *DWARFEmissionKind) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for DWARFEmissionKind {}

impl DWARFEmissionKind {
  /// Returns the numeric `LLVMDWARFEmissionKind` code.
  public func code(self: *DWARFEmissionKind) -> u32 {
    match *self {
      DWARFEmissionKind::None => 0u32,
      DWARFEmissionKind::Full => 1u32,
      DWARFEmissionKind::LineTablesOnly => 2u32,
      DWARFEmissionKind::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *DWARFEmissionKind) -> *str {
    match *self {
      DWARFEmissionKind::None => "None",
      DWARFEmissionKind::Full => "Full",
      DWARFEmissionKind::LineTablesOnly => "LineTablesOnly",
      DWARFEmissionKind::Unknown(_) => "Unknown",
    }
  }

  internal func from_code(code: u32) -> DWARFEmissionKind {
    match code {
      0u32 => DWARFEmissionKind::None,
      1u32 => DWARFEmissionKind::Full,
      2u32 => DWARFEmissionKind::LineTablesOnly,
      other => DWARFEmissionKind::Unknown(other),
    }
  }

  internal func to_llvm_code(self: *DWARFEmissionKind) -> Result<u32, Error> {
    match *self {
      DWARFEmissionKind::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "DWARF emission kind code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }

  internal func from_ir_name(name: *str) -> Result<DWARFEmissionKind, Error> {
    if enum_text_eq(name, "NoDebug") {
      return Result::Ok(DWARFEmissionKind::None);
    }
    if enum_text_eq(name, "FullDebug") {
      return Result::Ok(DWARFEmissionKind::Full);
    }
    if enum_text_eq(name, "LineTablesOnly") {
      return Result::Ok(DWARFEmissionKind::LineTablesOnly);
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unsupported DWARF emission kind name",
    ))
  }
}
