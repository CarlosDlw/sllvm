//! Debug-information flags and validated bit masks.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// One LLVM debug-information flag (`LLVMDIFlags` and `DebugInfoFlags.def`).
///
/// Accessibility and inheritance flags are grouped: `Private`, `Protected`,
/// and `Public` share the low two bits, while `SingleInheritance`,
/// `MultipleInheritance`, and `VirtualInheritance` share bits 16-17. Use
/// [`DebugFlags`] to combine flags; it handles those groups correctly.
public enum DebugFlag {
  /// Private accessibility.
  Private,
  /// Protected accessibility.
  Protected,
  /// Public accessibility.
  Public,
  /// Forward declaration.
  FwdDecl,
  /// Objective-C block.
  AppleBlock,
  /// Reserved bit four.
  ReservedBit4,
  /// Virtual member or method.
  Virtual,
  /// Artificial entity.
  Artificial,
  /// Explicit constructor or conversion.
  Explicit,
  /// Prototyped subroutine.
  Prototyped,
  /// Objective-C class is complete.
  ObjcClassComplete,
  /// Objective-C object pointer.
  ObjectPointer,
  /// Vector type.
  Vector,
  /// Static member.
  StaticMember,
  /// L-value reference.
  LValueReference,
  /// R-value reference.
  RValueReference,
  /// Exported symbol.
  ExportSymbols,
  /// Single inheritance.
  SingleInheritance,
  /// Multiple inheritance.
  MultipleInheritance,
  /// Virtual inheritance.
  VirtualInheritance,
  /// Introduced virtual method.
  IntroducedVirtual,
  /// Bit-field member.
  BitField,
  /// No-return function.
  NoReturn,
  /// Type passed by value.
  TypePassByValue,
  /// Type passed by reference.
  TypePassByReference,
  /// Scoped enumeration.
  EnumClass,
  /// Thunk.
  Thunk,
  /// Non-trivial type.
  NonTrivial,
  /// Big-endian type.
  BigEndian,
  /// Little-endian type.
  LittleEndian,
  /// All calls are described.
  AllCallsDescribed,
  /// Name is simplified.
  NameIsSimplified,
  /// Combination of `FwdDecl` and `Virtual` (`IndirectVirtualBase`).
  IndirectVirtualBase,
}

impl Copy for DebugFlag {}

impl Clone for DebugFlag {
  func clone(self: *DebugFlag) -> DebugFlag {
    *self
  }
}

impl PartialEq for DebugFlag {
  func eq(self: *DebugFlag, other: *DebugFlag) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for DebugFlag {}

impl DebugFlag {
  /// Returns the numeric `LLVMDIFlags` code or bit mask.
  public func code(self: *DebugFlag) -> u32 {
    match *self {
      DebugFlag::Private => 1u32,
      DebugFlag::Protected => 2u32,
      DebugFlag::Public => 3u32,
      DebugFlag::FwdDecl => 4u32,
      DebugFlag::AppleBlock => 8u32,
      DebugFlag::ReservedBit4 => 16u32,
      DebugFlag::Virtual => 32u32,
      DebugFlag::Artificial => 64u32,
      DebugFlag::Explicit => 128u32,
      DebugFlag::Prototyped => 256u32,
      DebugFlag::ObjcClassComplete => 512u32,
      DebugFlag::ObjectPointer => 1024u32,
      DebugFlag::Vector => 2048u32,
      DebugFlag::StaticMember => 4096u32,
      DebugFlag::LValueReference => 8192u32,
      DebugFlag::RValueReference => 16384u32,
      DebugFlag::ExportSymbols => 32768u32,
      DebugFlag::SingleInheritance => 65536u32,
      DebugFlag::MultipleInheritance => 131072u32,
      DebugFlag::VirtualInheritance => 196608u32,
      DebugFlag::IntroducedVirtual => 262144u32,
      DebugFlag::BitField => 524288u32,
      DebugFlag::NoReturn => 1048576u32,
      DebugFlag::TypePassByValue => 4194304u32,
      DebugFlag::TypePassByReference => 8388608u32,
      DebugFlag::EnumClass => 16777216u32,
      DebugFlag::Thunk => 33554432u32,
      DebugFlag::NonTrivial => 67108864u32,
      DebugFlag::BigEndian => 134217728u32,
      DebugFlag::LittleEndian => 268435456u32,
      DebugFlag::AllCallsDescribed => 536870912u32,
      DebugFlag::NameIsSimplified => 1073741824u32,
      DebugFlag::IndirectVirtualBase => 36u32,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *DebugFlag) -> *str {
    match *self {
      DebugFlag::Private => "Private",
      DebugFlag::Protected => "Protected",
      DebugFlag::Public => "Public",
      DebugFlag::FwdDecl => "FwdDecl",
      DebugFlag::AppleBlock => "AppleBlock",
      DebugFlag::ReservedBit4 => "ReservedBit4",
      DebugFlag::Virtual => "Virtual",
      DebugFlag::Artificial => "Artificial",
      DebugFlag::Explicit => "Explicit",
      DebugFlag::Prototyped => "Prototyped",
      DebugFlag::ObjcClassComplete => "ObjcClassComplete",
      DebugFlag::ObjectPointer => "ObjectPointer",
      DebugFlag::Vector => "Vector",
      DebugFlag::StaticMember => "StaticMember",
      DebugFlag::LValueReference => "LValueReference",
      DebugFlag::RValueReference => "RValueReference",
      DebugFlag::ExportSymbols => "ExportSymbols",
      DebugFlag::SingleInheritance => "SingleInheritance",
      DebugFlag::MultipleInheritance => "MultipleInheritance",
      DebugFlag::VirtualInheritance => "VirtualInheritance",
      DebugFlag::IntroducedVirtual => "IntroducedVirtual",
      DebugFlag::BitField => "BitField",
      DebugFlag::NoReturn => "NoReturn",
      DebugFlag::TypePassByValue => "TypePassByValue",
      DebugFlag::TypePassByReference => "TypePassByReference",
      DebugFlag::EnumClass => "EnumClass",
      DebugFlag::Thunk => "Thunk",
      DebugFlag::NonTrivial => "NonTrivial",
      DebugFlag::BigEndian => "BigEndian",
      DebugFlag::LittleEndian => "LittleEndian",
      DebugFlag::AllCallsDescribed => "AllCallsDescribed",
      DebugFlag::NameIsSimplified => "NameIsSimplified",
      DebugFlag::IndirectVirtualBase => "IndirectVirtualBase",
    }
  }

  /// Returns the LLVM IR spelling (`DIFlagPrivate`, ...).
  public func ir_name(self: *DebugFlag) -> *str {
    match *self {
      DebugFlag::Private => "DIFlagPrivate",
      DebugFlag::Protected => "DIFlagProtected",
      DebugFlag::Public => "DIFlagPublic",
      DebugFlag::FwdDecl => "DIFlagFwdDecl",
      DebugFlag::AppleBlock => "DIFlagAppleBlock",
      DebugFlag::ReservedBit4 => "DIFlagReservedBit4",
      DebugFlag::Virtual => "DIFlagVirtual",
      DebugFlag::Artificial => "DIFlagArtificial",
      DebugFlag::Explicit => "DIFlagExplicit",
      DebugFlag::Prototyped => "DIFlagPrototyped",
      DebugFlag::ObjcClassComplete => "DIFlagObjcClassComplete",
      DebugFlag::ObjectPointer => "DIFlagObjectPointer",
      DebugFlag::Vector => "DIFlagVector",
      DebugFlag::StaticMember => "DIFlagStaticMember",
      DebugFlag::LValueReference => "DIFlagLValueReference",
      DebugFlag::RValueReference => "DIFlagRValueReference",
      DebugFlag::ExportSymbols => "DIFlagExportSymbols",
      DebugFlag::SingleInheritance => "DIFlagSingleInheritance",
      DebugFlag::MultipleInheritance => "DIFlagMultipleInheritance",
      DebugFlag::VirtualInheritance => "DIFlagVirtualInheritance",
      DebugFlag::IntroducedVirtual => "DIFlagIntroducedVirtual",
      DebugFlag::BitField => "DIFlagBitField",
      DebugFlag::NoReturn => "DIFlagNoReturn",
      DebugFlag::TypePassByValue => "DIFlagTypePassByValue",
      DebugFlag::TypePassByReference => "DIFlagTypePassByReference",
      DebugFlag::EnumClass => "DIFlagEnumClass",
      DebugFlag::Thunk => "DIFlagThunk",
      DebugFlag::NonTrivial => "DIFlagNonTrivial",
      DebugFlag::BigEndian => "DIFlagBigEndian",
      DebugFlag::LittleEndian => "DIFlagLittleEndian",
      DebugFlag::AllCallsDescribed => "DIFlagAllCallsDescribed",
      DebugFlag::NameIsSimplified => "DIFlagNameIsSimplified",
      DebugFlag::IndirectVirtualBase => "DIFlagIndirectVirtualBase",
    }
  }

  /// Parses one LLVM IR flag spelling.
  internal func from_ir_name(name: *str) -> Result<DebugFlag, Error> {
    if enum_text_eq(name, "DIFlagPrivate") {
      return Result::Ok(DebugFlag::Private);
    } else if enum_text_eq(name, "DIFlagProtected") {
      return Result::Ok(DebugFlag::Protected);
    } else if enum_text_eq(name, "DIFlagPublic") {
      return Result::Ok(DebugFlag::Public);
    } else if enum_text_eq(name, "DIFlagFwdDecl") {
      return Result::Ok(DebugFlag::FwdDecl);
    } else if enum_text_eq(name, "DIFlagAppleBlock") {
      return Result::Ok(DebugFlag::AppleBlock);
    } else if enum_text_eq(name, "DIFlagReservedBit4") {
      return Result::Ok(DebugFlag::ReservedBit4);
    } else if enum_text_eq(name, "DIFlagVirtual") {
      return Result::Ok(DebugFlag::Virtual);
    } else if enum_text_eq(name, "DIFlagArtificial") {
      return Result::Ok(DebugFlag::Artificial);
    } else if enum_text_eq(name, "DIFlagExplicit") {
      return Result::Ok(DebugFlag::Explicit);
    } else if enum_text_eq(name, "DIFlagPrototyped") {
      return Result::Ok(DebugFlag::Prototyped);
    } else if enum_text_eq(name, "DIFlagObjcClassComplete") {
      return Result::Ok(DebugFlag::ObjcClassComplete);
    } else if enum_text_eq(name, "DIFlagObjectPointer") {
      return Result::Ok(DebugFlag::ObjectPointer);
    } else if enum_text_eq(name, "DIFlagVector") {
      return Result::Ok(DebugFlag::Vector);
    } else if enum_text_eq(name, "DIFlagStaticMember") {
      return Result::Ok(DebugFlag::StaticMember);
    } else if enum_text_eq(name, "DIFlagLValueReference") {
      return Result::Ok(DebugFlag::LValueReference);
    } else if enum_text_eq(name, "DIFlagRValueReference") {
      return Result::Ok(DebugFlag::RValueReference);
    } else if enum_text_eq(name, "DIFlagExportSymbols") {
      return Result::Ok(DebugFlag::ExportSymbols);
    } else if enum_text_eq(name, "DIFlagSingleInheritance") {
      return Result::Ok(DebugFlag::SingleInheritance);
    } else if enum_text_eq(name, "DIFlagMultipleInheritance") {
      return Result::Ok(DebugFlag::MultipleInheritance);
    } else if enum_text_eq(name, "DIFlagVirtualInheritance") {
      return Result::Ok(DebugFlag::VirtualInheritance);
    } else if enum_text_eq(name, "DIFlagIntroducedVirtual") {
      return Result::Ok(DebugFlag::IntroducedVirtual);
    } else if enum_text_eq(name, "DIFlagBitField") {
      return Result::Ok(DebugFlag::BitField);
    } else if enum_text_eq(name, "DIFlagNoReturn") {
      return Result::Ok(DebugFlag::NoReturn);
    } else if enum_text_eq(name, "DIFlagTypePassByValue") {
      return Result::Ok(DebugFlag::TypePassByValue);
    } else if enum_text_eq(name, "DIFlagTypePassByReference") {
      return Result::Ok(DebugFlag::TypePassByReference);
    } else if enum_text_eq(name, "DIFlagEnumClass") {
      return Result::Ok(DebugFlag::EnumClass);
    } else if enum_text_eq(name, "DIFlagThunk") {
      return Result::Ok(DebugFlag::Thunk);
    } else if enum_text_eq(name, "DIFlagNonTrivial") {
      return Result::Ok(DebugFlag::NonTrivial);
    } else if enum_text_eq(name, "DIFlagBigEndian") {
      return Result::Ok(DebugFlag::BigEndian);
    } else if enum_text_eq(name, "DIFlagLittleEndian") {
      return Result::Ok(DebugFlag::LittleEndian);
    } else if enum_text_eq(name, "DIFlagAllCallsDescribed") {
      return Result::Ok(DebugFlag::AllCallsDescribed);
    } else if enum_text_eq(name, "DIFlagNameIsSimplified") {
      return Result::Ok(DebugFlag::NameIsSimplified);
    } else if enum_text_eq(name, "DIFlagIndirectVirtualBase") {
      return Result::Ok(DebugFlag::IndirectVirtualBase);
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unsupported debug flag name",
    ))
  }
}

/// A validated set of debug-information flags.
///
/// The low two bits encode accessibility (`Private`, `Protected`, `Public`)
/// and bits 16-17 encode inheritance (`SingleInheritance`,
/// `MultipleInheritance`, `VirtualInheritance`). Bit 21 and bit 31 are not
/// defined by LLVM and are rejected by [`DebugFlags::from_bits`]; bit 21 is
/// reserved for future LLVM use and bit 31 is outside the flag range.
public struct DebugFlags {
  bits: u32,
}

impl Copy for DebugFlags {}

impl Clone for DebugFlags {
  func clone(self: *DebugFlags) -> DebugFlags {
    *self
  }
}

impl PartialEq for DebugFlags {
  func eq(self: *DebugFlags, other: *DebugFlags) -> bool {
    (*self).bits == (*other).bits
  }
}

impl Eq for DebugFlags {}

impl DebugFlags {
  /// Returns an empty flag set.
  public func none() -> DebugFlags {
    DebugFlags { bits: 0u32 }
  }

  /// Validates and wraps a raw `LLVMDIFlags` bit mask.
  ///
  /// Bit 21 and bit 31 are undefined in LLVM 23.1 and return
  /// `ErrorKind::InvalidArgument` with
  /// `debug flags contain unsupported bits`.
  public func from_bits(bits: u32) -> Result<DebugFlags, Error> {
    if (bits & 0x80200000u32) != 0u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug flags contain unsupported bits",
      ));
    }
    Result::Ok(DebugFlags { bits: bits })
  }

  /// Returns the raw `LLVMDIFlags` bit mask.
  public func bits(self: *DebugFlags) -> u32 {
    (*self).bits
  }

  /// Reports whether no flag is set.
  public func is_empty(self: *DebugFlags) -> bool {
    (*self).bits == 0u32
  }

  /// Returns a new set with `flag` set.
  ///
  /// Accessibility and inheritance flags replace their group instead of
  /// combining incompatible values. `IndirectVirtualBase` sets `FwdDecl` and
  /// `Virtual` together.
  public func with(self: *DebugFlags, flag: DebugFlag) -> DebugFlags {
    let code = flag.code();
    match flag {
      DebugFlag::Private => {
        return DebugFlags { bits: ((*self).bits & 0xFFFFFFFCu32) | code };
      }
      DebugFlag::Protected => {
        return DebugFlags { bits: ((*self).bits & 0xFFFFFFFCu32) | code };
      }
      DebugFlag::Public => {
        return DebugFlags { bits: ((*self).bits & 0xFFFFFFFCu32) | code };
      }
      DebugFlag::SingleInheritance => {
        return DebugFlags { bits: ((*self).bits & 0xFFFCFFFFu32) | code };
      }
      DebugFlag::MultipleInheritance => {
        return DebugFlags { bits: ((*self).bits & 0xFFFCFFFFu32) | code };
      }
      DebugFlag::VirtualInheritance => {
        return DebugFlags { bits: ((*self).bits & 0xFFFCFFFFu32) | code };
      }
      _ => {}
    }
    DebugFlags { bits: (*self).bits | code }
  }

  /// Returns a new set with `flag` cleared.
  public func without(self: *DebugFlags, flag: DebugFlag) -> DebugFlags {
    let code = flag.code();
    match flag {
      DebugFlag::Private => {
        if ((*self).bits & 0x3u32) == code {
          return DebugFlags { bits: (*self).bits & 0xFFFFFFFCu32 };
        }
        return *self;
      }
      DebugFlag::Protected => {
        if ((*self).bits & 0x3u32) == code {
          return DebugFlags { bits: (*self).bits & 0xFFFFFFFCu32 };
        }
        return *self;
      }
      DebugFlag::Public => {
        if ((*self).bits & 0x3u32) == code {
          return DebugFlags { bits: (*self).bits & 0xFFFFFFFCu32 };
        }
        return *self;
      }
      DebugFlag::SingleInheritance => {
        if ((*self).bits & 0x30000u32) == code {
          return DebugFlags { bits: (*self).bits & 0xFFFCFFFFu32 };
        }
        return *self;
      }
      DebugFlag::MultipleInheritance => {
        if ((*self).bits & 0x30000u32) == code {
          return DebugFlags { bits: (*self).bits & 0xFFFCFFFFu32 };
        }
        return *self;
      }
      DebugFlag::VirtualInheritance => {
        if ((*self).bits & 0x30000u32) == code {
          return DebugFlags { bits: (*self).bits & 0xFFFCFFFFu32 };
        }
        return *self;
      }
      _ => {}
    }
    DebugFlags { bits: (*self).bits & (0xFFFFFFFFu32 ^ code) }
  }

  /// Reports whether `flag` is present.
  public func contains(self: *DebugFlags, flag: DebugFlag) -> bool {
    let code = flag.code();
    match flag {
      DebugFlag::Private => {
        return ((*self).bits & 0x3u32) == code;
      }
      DebugFlag::Protected => {
        return ((*self).bits & 0x3u32) == code;
      }
      DebugFlag::Public => {
        return ((*self).bits & 0x3u32) == code;
      }
      DebugFlag::SingleInheritance => {
        return ((*self).bits & 0x30000u32) == code;
      }
      DebugFlag::MultipleInheritance => {
        return ((*self).bits & 0x30000u32) == code;
      }
      DebugFlag::VirtualInheritance => {
        return ((*self).bits & 0x30000u32) == code;
      }
      _ => {}
    }
    ((*self).bits & code) == code
  }
}
