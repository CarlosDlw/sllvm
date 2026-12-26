//! LLVM global-value linkage kinds.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Linkage of a global value, mirroring `LLVMLinkage` for LLVM 23.1.
public enum Linkage {
  /// The default externally visible linkage.
  External,
  /// Available to the optimizer, discarded if unused.
  AvailableExternally,
  /// Linked at most once; duplicate definitions are merged.
  LinkOnceAny,
  /// Link-once with identical-definition merging.
  LinkOnceODR,
  /// Link-once ODR linkage with hidden visibility.
  LinkOnceODRAutoHide,
  /// Weak linkage; any definition may be used.
  WeakAny,
  /// Weak linkage with identical-definition merging.
  WeakODR,
  /// Definitions are concatenated in order.
  Appending,
  /// Visible only inside the module.
  Internal,
  /// Visible to the module's own definitions only.
  Private,
  /// Imported from a DLL.
  DLLImport,
  /// Exported from a DLL.
  DLLExport,
  /// Weak linkage that may be replaced by a strong definition.
  ExternalWeak,
  /// Linkage with no emitted symbol; only valid in aliases.
  Ghost,
  /// Tentative common definition merged by the linker.
  Common,
  /// Linker-private linkage.
  LinkerPrivate,
  /// Weak linker-private linkage.
  LinkerPrivateWeak,
  /// A linkage code not defined by this LLVM baseline.
  Unknown(u32),
}

impl Copy for Linkage {}

impl Clone for Linkage {
  func clone(self: *Linkage) -> Linkage {
    *self
  }
}

impl PartialEq for Linkage {
  func eq(self: *Linkage, other: *Linkage) -> bool {
    match *self {
      Linkage::Unknown(code) => match *other {
        Linkage::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        Linkage::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for Linkage {}

impl Linkage {
  /// Returns the numeric `LLVMLinkage` code.
  public func code(self: *Linkage) -> u32 {
    match *self {
      Linkage::External => 0u32,
      Linkage::AvailableExternally => 1u32,
      Linkage::LinkOnceAny => 2u32,
      Linkage::LinkOnceODR => 3u32,
      Linkage::LinkOnceODRAutoHide => 4u32,
      Linkage::WeakAny => 5u32,
      Linkage::WeakODR => 6u32,
      Linkage::Appending => 7u32,
      Linkage::Internal => 8u32,
      Linkage::Private => 9u32,
      Linkage::DLLImport => 10u32,
      Linkage::DLLExport => 11u32,
      Linkage::ExternalWeak => 12u32,
      Linkage::Ghost => 13u32,
      Linkage::Common => 14u32,
      Linkage::LinkerPrivate => 15u32,
      Linkage::LinkerPrivateWeak => 16u32,
      Linkage::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *Linkage) -> *str {
    match *self {
      Linkage::External => "External",
      Linkage::AvailableExternally => "AvailableExternally",
      Linkage::LinkOnceAny => "LinkOnceAny",
      Linkage::LinkOnceODR => "LinkOnceODR",
      Linkage::LinkOnceODRAutoHide => "LinkOnceODRAutoHide",
      Linkage::WeakAny => "WeakAny",
      Linkage::WeakODR => "WeakODR",
      Linkage::Appending => "Appending",
      Linkage::Internal => "Internal",
      Linkage::Private => "Private",
      Linkage::DLLImport => "DLLImport",
      Linkage::DLLExport => "DLLExport",
      Linkage::ExternalWeak => "ExternalWeak",
      Linkage::Ghost => "Ghost",
      Linkage::Common => "Common",
      Linkage::LinkerPrivate => "LinkerPrivate",
      Linkage::LinkerPrivateWeak => "LinkerPrivateWeak",
      Linkage::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM linkage code, preserving unknown codes.
  internal func from_code(code: u32) -> Linkage {
    match code {
      0u32 => Linkage::External,
      1u32 => Linkage::AvailableExternally,
      2u32 => Linkage::LinkOnceAny,
      3u32 => Linkage::LinkOnceODR,
      4u32 => Linkage::LinkOnceODRAutoHide,
      5u32 => Linkage::WeakAny,
      6u32 => Linkage::WeakODR,
      7u32 => Linkage::Appending,
      8u32 => Linkage::Internal,
      9u32 => Linkage::Private,
      10u32 => Linkage::DLLImport,
      11u32 => Linkage::DLLExport,
      12u32 => Linkage::ExternalWeak,
      13u32 => Linkage::Ghost,
      14u32 => Linkage::Common,
      15u32 => Linkage::LinkerPrivate,
      16u32 => Linkage::LinkerPrivateWeak,
      other => Linkage::Unknown(other),
    }
  }

  /// Requires a known linkage code for an LLVM setter.
  internal func to_llvm_code(self: *Linkage) -> Result<u32, Error> {
    match *self {
      Linkage::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "linkage code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
