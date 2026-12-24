//! Catalog of LLVM enum and integer attributes for LLVM 23.1.
//!
//! Each variant mirrors one enum or integer attribute kind in
//! `llvm/IR/Attributes.inc`. Type attributes, constant-range attributes,
//! and range-list attributes are separate LLVM attribute classes and are
//! not part of this enum catalog.

module attributes;

/// One LLVM enum or integer attribute kind.
///
/// Variants carry no payload; integer attributes take their value through
/// [`Attribute::enum_value`](crate::attributes::Attribute::enum_value).
public enum EnumAttribute {
  /// LLVM attribute `allocalign` (kind 1).
  AllocAlign,
  /// LLVM attribute `allocptr` (kind 2).
  AllocatedPointer,
  /// LLVM attribute `alwaysinline` (kind 3).
  AlwaysInline,
  /// LLVM attribute `builtin` (kind 4).
  Builtin,
  /// LLVM attribute `cold` (kind 5).
  Cold,
  /// LLVM attribute `convergent` (kind 6).
  Convergent,
  /// LLVM attribute `coro_only_destroy_when_complete` (kind 7).
  CoroDestroyOnlyWhenComplete,
  /// LLVM attribute `coro_elide_safe` (kind 8).
  CoroElideSafe,
  /// LLVM attribute `dead_on_unwind` (kind 9).
  DeadOnUnwind,
  /// LLVM attribute `disable_sanitizer_instrumentation` (kind 10).
  DisableSanitizerInstrumentation,
  /// LLVM attribute `flatten` (kind 11).
  Flatten,
  /// LLVM attribute `fn_ret_thunk_extern` (kind 12).
  FnRetThunkExtern,
  /// LLVM attribute `hot` (kind 13).
  Hot,
  /// LLVM attribute `hybrid_patchable` (kind 14).
  HybridPatchable,
  /// LLVM attribute `immarg` (kind 15).
  ImmArg,
  /// LLVM attribute `inreg` (kind 16).
  InReg,
  /// LLVM attribute `inlinehint` (kind 17).
  InlineHint,
  /// LLVM attribute `jumptable` (kind 18).
  JumpTable,
  /// LLVM attribute `minsize` (kind 19).
  MinSize,
  /// LLVM attribute `mustprogress` (kind 20).
  MustProgress,
  /// LLVM attribute `naked` (kind 21).
  Naked,
  /// LLVM attribute `nest` (kind 22).
  Nest,
  /// LLVM attribute `noalias` (kind 23).
  NoAlias,
  /// LLVM attribute `nobuiltin` (kind 24).
  NoBuiltin,
  /// LLVM attribute `nocallback` (kind 25).
  NoCallback,
  /// LLVM attribute `nocf_check` (kind 26).
  NoCfCheck,
  /// LLVM attribute `nocreateundeforpoison` (kind 27).
  NoCreateUndefOrPoison,
  /// LLVM attribute `nodivergencesource` (kind 28).
  NoDivergenceSource,
  /// LLVM attribute `noduplicate` (kind 29).
  NoDuplicate,
  /// LLVM attribute `noext` (kind 30).
  NoExt,
  /// LLVM attribute `nofree` (kind 31).
  NoFree,
  /// LLVM attribute `noipa` (kind 32).
  NoIPA,
  /// LLVM attribute `noimplicitfloat` (kind 33).
  NoImplicitFloat,
  /// LLVM attribute `noinline` (kind 34).
  NoInline,
  /// LLVM attribute `nomerge` (kind 35).
  NoMerge,
  /// LLVM attribute `nooutline` (kind 36).
  NoOutline,
  /// LLVM attribute `noprofile` (kind 37).
  NoProfile,
  /// LLVM attribute `norecurse` (kind 38).
  NoRecurse,
  /// LLVM attribute `noredzone` (kind 39).
  NoRedZone,
  /// LLVM attribute `noreturn` (kind 40).
  NoReturn,
  /// LLVM attribute `nosanitize_bounds` (kind 41).
  NoSanitizeBounds,
  /// LLVM attribute `nosanitize_coverage` (kind 42).
  NoSanitizeCoverage,
  /// LLVM attribute `nosync` (kind 43).
  NoSync,
  /// LLVM attribute `noundef` (kind 44).
  NoUndef,
  /// LLVM attribute `nounwind` (kind 45).
  NoUnwind,
  /// LLVM attribute `nonlazybind` (kind 46).
  NonLazyBind,
  /// LLVM attribute `nonnull` (kind 47).
  NonNull,
  /// LLVM attribute `null_pointer_is_valid` (kind 48).
  NullPointerIsValid,
  /// LLVM attribute `optforfuzzing` (kind 49).
  OptForFuzzing,
  /// LLVM attribute `optdebug` (kind 50).
  OptimizeForDebugging,
  /// LLVM attribute `optsize` (kind 51).
  OptimizeForSize,
  /// LLVM attribute `optnone` (kind 52).
  OptimizeNone,
  /// LLVM attribute `presplitcoroutine` (kind 53).
  PresplitCoroutine,
  /// LLVM attribute `readnone` (kind 54).
  ReadNone,
  /// LLVM attribute `readonly` (kind 55).
  ReadOnly,
  /// LLVM attribute `returned` (kind 56).
  Returned,
  /// LLVM attribute `returns_twice` (kind 57).
  ReturnsTwice,
  /// LLVM attribute `signext` (kind 58).
  SExt,
  /// LLVM attribute `safestack` (kind 59).
  SafeStack,
  /// LLVM attribute `sanitize_address` (kind 60).
  SanitizeAddress,
  /// LLVM attribute `sanitize_alloc_token` (kind 61).
  SanitizeAllocToken,
  /// LLVM attribute `sanitize_hwaddress` (kind 62).
  SanitizeHWAddress,
  /// LLVM attribute `sanitize_memtag` (kind 63).
  SanitizeMemTag,
  /// LLVM attribute `sanitize_memory` (kind 64).
  SanitizeMemory,
  /// LLVM attribute `sanitize_numerical_stability` (kind 65).
  SanitizeNumericalStability,
  /// LLVM attribute `sanitize_realtime` (kind 66).
  SanitizeRealtime,
  /// LLVM attribute `sanitize_realtime_blocking` (kind 67).
  SanitizeRealtimeBlocking,
  /// LLVM attribute `sanitize_thread` (kind 68).
  SanitizeThread,
  /// LLVM attribute `sanitize_type` (kind 69).
  SanitizeType,
  /// LLVM attribute `shadowcallstack` (kind 70).
  ShadowCallStack,
  /// LLVM attribute `skipprofile` (kind 71).
  SkipProfile,
  /// LLVM attribute `speculatable` (kind 72).
  Speculatable,
  /// LLVM attribute `speculative_load_hardening` (kind 73).
  SpeculativeLoadHardening,
  /// LLVM attribute `ssp` (kind 74).
  StackProtect,
  /// LLVM attribute `sspreq` (kind 75).
  StackProtectReq,
  /// LLVM attribute `sspstrong` (kind 76).
  StackProtectStrong,
  /// LLVM attribute `strictfp` (kind 77).
  StrictFP,
  /// LLVM attribute `swiftasync` (kind 78).
  SwiftAsync,
  /// LLVM attribute `swifterror` (kind 79).
  SwiftError,
  /// LLVM attribute `swiftself` (kind 80).
  SwiftSelf,
  /// LLVM attribute `willreturn` (kind 81).
  WillReturn,
  /// LLVM attribute `writable` (kind 82).
  Writable,
  /// LLVM attribute `writeonly` (kind 83).
  WriteOnly,
  /// LLVM attribute `zeroext` (kind 84).
  ZExt,
  /// LLVM attribute `align` (kind 91).
  Alignment,
  /// LLVM attribute `allockind` (kind 92).
  AllocKind,
  /// LLVM attribute `allocsize` (kind 93).
  AllocSize,
  /// LLVM attribute `captures` (kind 94).
  Captures,
  /// LLVM attribute `dead_on_return` (kind 95).
  DeadOnReturn,
  /// LLVM attribute `denormal_fpenv` (kind 96).
  DenormalFPEnv,
  /// LLVM attribute `dereferenceable` (kind 97).
  Dereferenceable,
  /// LLVM attribute `dereferenceable_or_null` (kind 98).
  DereferenceableOrNull,
  /// LLVM attribute `memory` (kind 99).
  Memory,
  /// LLVM attribute `nofpclass` (kind 100).
  NoFPClass,
  /// LLVM attribute `alignstack` (kind 101).
  StackAlignment,
  /// LLVM attribute `uwtable` (kind 102).
  UWTable,
  /// LLVM attribute `vscale_range` (kind 103).
  VScaleRange,
  /// A kind code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for EnumAttribute {}

impl Clone for EnumAttribute {
  func clone(self: *EnumAttribute) -> EnumAttribute {
    *self
  }
}

impl PartialEq for EnumAttribute {
  func eq(self: *EnumAttribute, other: *EnumAttribute) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for EnumAttribute {}

impl EnumAttribute {
  /// Returns the numeric LLVM enum attribute kind code.
  public func code(self: *EnumAttribute) -> u32 {
    match *self {
      EnumAttribute::AllocAlign => 1u32,
      EnumAttribute::AllocatedPointer => 2u32,
      EnumAttribute::AlwaysInline => 3u32,
      EnumAttribute::Builtin => 4u32,
      EnumAttribute::Cold => 5u32,
      EnumAttribute::Convergent => 6u32,
      EnumAttribute::CoroDestroyOnlyWhenComplete => 7u32,
      EnumAttribute::CoroElideSafe => 8u32,
      EnumAttribute::DeadOnUnwind => 9u32,
      EnumAttribute::DisableSanitizerInstrumentation => 10u32,
      EnumAttribute::Flatten => 11u32,
      EnumAttribute::FnRetThunkExtern => 12u32,
      EnumAttribute::Hot => 13u32,
      EnumAttribute::HybridPatchable => 14u32,
      EnumAttribute::ImmArg => 15u32,
      EnumAttribute::InReg => 16u32,
      EnumAttribute::InlineHint => 17u32,
      EnumAttribute::JumpTable => 18u32,
      EnumAttribute::MinSize => 19u32,
      EnumAttribute::MustProgress => 20u32,
      EnumAttribute::Naked => 21u32,
      EnumAttribute::Nest => 22u32,
      EnumAttribute::NoAlias => 23u32,
      EnumAttribute::NoBuiltin => 24u32,
      EnumAttribute::NoCallback => 25u32,
      EnumAttribute::NoCfCheck => 26u32,
      EnumAttribute::NoCreateUndefOrPoison => 27u32,
      EnumAttribute::NoDivergenceSource => 28u32,
      EnumAttribute::NoDuplicate => 29u32,
      EnumAttribute::NoExt => 30u32,
      EnumAttribute::NoFree => 31u32,
      EnumAttribute::NoIPA => 32u32,
      EnumAttribute::NoImplicitFloat => 33u32,
      EnumAttribute::NoInline => 34u32,
      EnumAttribute::NoMerge => 35u32,
      EnumAttribute::NoOutline => 36u32,
      EnumAttribute::NoProfile => 37u32,
      EnumAttribute::NoRecurse => 38u32,
      EnumAttribute::NoRedZone => 39u32,
      EnumAttribute::NoReturn => 40u32,
      EnumAttribute::NoSanitizeBounds => 41u32,
      EnumAttribute::NoSanitizeCoverage => 42u32,
      EnumAttribute::NoSync => 43u32,
      EnumAttribute::NoUndef => 44u32,
      EnumAttribute::NoUnwind => 45u32,
      EnumAttribute::NonLazyBind => 46u32,
      EnumAttribute::NonNull => 47u32,
      EnumAttribute::NullPointerIsValid => 48u32,
      EnumAttribute::OptForFuzzing => 49u32,
      EnumAttribute::OptimizeForDebugging => 50u32,
      EnumAttribute::OptimizeForSize => 51u32,
      EnumAttribute::OptimizeNone => 52u32,
      EnumAttribute::PresplitCoroutine => 53u32,
      EnumAttribute::ReadNone => 54u32,
      EnumAttribute::ReadOnly => 55u32,
      EnumAttribute::Returned => 56u32,
      EnumAttribute::ReturnsTwice => 57u32,
      EnumAttribute::SExt => 58u32,
      EnumAttribute::SafeStack => 59u32,
      EnumAttribute::SanitizeAddress => 60u32,
      EnumAttribute::SanitizeAllocToken => 61u32,
      EnumAttribute::SanitizeHWAddress => 62u32,
      EnumAttribute::SanitizeMemTag => 63u32,
      EnumAttribute::SanitizeMemory => 64u32,
      EnumAttribute::SanitizeNumericalStability => 65u32,
      EnumAttribute::SanitizeRealtime => 66u32,
      EnumAttribute::SanitizeRealtimeBlocking => 67u32,
      EnumAttribute::SanitizeThread => 68u32,
      EnumAttribute::SanitizeType => 69u32,
      EnumAttribute::ShadowCallStack => 70u32,
      EnumAttribute::SkipProfile => 71u32,
      EnumAttribute::Speculatable => 72u32,
      EnumAttribute::SpeculativeLoadHardening => 73u32,
      EnumAttribute::StackProtect => 74u32,
      EnumAttribute::StackProtectReq => 75u32,
      EnumAttribute::StackProtectStrong => 76u32,
      EnumAttribute::StrictFP => 77u32,
      EnumAttribute::SwiftAsync => 78u32,
      EnumAttribute::SwiftError => 79u32,
      EnumAttribute::SwiftSelf => 80u32,
      EnumAttribute::WillReturn => 81u32,
      EnumAttribute::Writable => 82u32,
      EnumAttribute::WriteOnly => 83u32,
      EnumAttribute::ZExt => 84u32,
      EnumAttribute::Alignment => 91u32,
      EnumAttribute::AllocKind => 92u32,
      EnumAttribute::AllocSize => 93u32,
      EnumAttribute::Captures => 94u32,
      EnumAttribute::DeadOnReturn => 95u32,
      EnumAttribute::DenormalFPEnv => 96u32,
      EnumAttribute::Dereferenceable => 97u32,
      EnumAttribute::DereferenceableOrNull => 98u32,
      EnumAttribute::Memory => 99u32,
      EnumAttribute::NoFPClass => 100u32,
      EnumAttribute::StackAlignment => 101u32,
      EnumAttribute::UWTable => 102u32,
      EnumAttribute::VScaleRange => 103u32,
      EnumAttribute::Unknown(code) => code,
    }
  }

  /// Returns the LLVM textual attribute name.
  public func name(self: *EnumAttribute) -> *str {
    match *self {
      EnumAttribute::AllocAlign => "allocalign",
      EnumAttribute::AllocatedPointer => "allocptr",
      EnumAttribute::AlwaysInline => "alwaysinline",
      EnumAttribute::Builtin => "builtin",
      EnumAttribute::Cold => "cold",
      EnumAttribute::Convergent => "convergent",
      EnumAttribute::CoroDestroyOnlyWhenComplete => "coro_only_destroy_when_complete",
      EnumAttribute::CoroElideSafe => "coro_elide_safe",
      EnumAttribute::DeadOnUnwind => "dead_on_unwind",
      EnumAttribute::DisableSanitizerInstrumentation => "disable_sanitizer_instrumentation",
      EnumAttribute::Flatten => "flatten",
      EnumAttribute::FnRetThunkExtern => "fn_ret_thunk_extern",
      EnumAttribute::Hot => "hot",
      EnumAttribute::HybridPatchable => "hybrid_patchable",
      EnumAttribute::ImmArg => "immarg",
      EnumAttribute::InReg => "inreg",
      EnumAttribute::InlineHint => "inlinehint",
      EnumAttribute::JumpTable => "jumptable",
      EnumAttribute::MinSize => "minsize",
      EnumAttribute::MustProgress => "mustprogress",
      EnumAttribute::Naked => "naked",
      EnumAttribute::Nest => "nest",
      EnumAttribute::NoAlias => "noalias",
      EnumAttribute::NoBuiltin => "nobuiltin",
      EnumAttribute::NoCallback => "nocallback",
      EnumAttribute::NoCfCheck => "nocf_check",
      EnumAttribute::NoCreateUndefOrPoison => "nocreateundeforpoison",
      EnumAttribute::NoDivergenceSource => "nodivergencesource",
      EnumAttribute::NoDuplicate => "noduplicate",
      EnumAttribute::NoExt => "noext",
      EnumAttribute::NoFree => "nofree",
      EnumAttribute::NoIPA => "noipa",
      EnumAttribute::NoImplicitFloat => "noimplicitfloat",
      EnumAttribute::NoInline => "noinline",
      EnumAttribute::NoMerge => "nomerge",
      EnumAttribute::NoOutline => "nooutline",
      EnumAttribute::NoProfile => "noprofile",
      EnumAttribute::NoRecurse => "norecurse",
      EnumAttribute::NoRedZone => "noredzone",
      EnumAttribute::NoReturn => "noreturn",
      EnumAttribute::NoSanitizeBounds => "nosanitize_bounds",
      EnumAttribute::NoSanitizeCoverage => "nosanitize_coverage",
      EnumAttribute::NoSync => "nosync",
      EnumAttribute::NoUndef => "noundef",
      EnumAttribute::NoUnwind => "nounwind",
      EnumAttribute::NonLazyBind => "nonlazybind",
      EnumAttribute::NonNull => "nonnull",
      EnumAttribute::NullPointerIsValid => "null_pointer_is_valid",
      EnumAttribute::OptForFuzzing => "optforfuzzing",
      EnumAttribute::OptimizeForDebugging => "optdebug",
      EnumAttribute::OptimizeForSize => "optsize",
      EnumAttribute::OptimizeNone => "optnone",
      EnumAttribute::PresplitCoroutine => "presplitcoroutine",
      EnumAttribute::ReadNone => "readnone",
      EnumAttribute::ReadOnly => "readonly",
      EnumAttribute::Returned => "returned",
      EnumAttribute::ReturnsTwice => "returns_twice",
      EnumAttribute::SExt => "signext",
      EnumAttribute::SafeStack => "safestack",
      EnumAttribute::SanitizeAddress => "sanitize_address",
      EnumAttribute::SanitizeAllocToken => "sanitize_alloc_token",
      EnumAttribute::SanitizeHWAddress => "sanitize_hwaddress",
      EnumAttribute::SanitizeMemTag => "sanitize_memtag",
      EnumAttribute::SanitizeMemory => "sanitize_memory",
      EnumAttribute::SanitizeNumericalStability => "sanitize_numerical_stability",
      EnumAttribute::SanitizeRealtime => "sanitize_realtime",
      EnumAttribute::SanitizeRealtimeBlocking => "sanitize_realtime_blocking",
      EnumAttribute::SanitizeThread => "sanitize_thread",
      EnumAttribute::SanitizeType => "sanitize_type",
      EnumAttribute::ShadowCallStack => "shadowcallstack",
      EnumAttribute::SkipProfile => "skipprofile",
      EnumAttribute::Speculatable => "speculatable",
      EnumAttribute::SpeculativeLoadHardening => "speculative_load_hardening",
      EnumAttribute::StackProtect => "ssp",
      EnumAttribute::StackProtectReq => "sspreq",
      EnumAttribute::StackProtectStrong => "sspstrong",
      EnumAttribute::StrictFP => "strictfp",
      EnumAttribute::SwiftAsync => "swiftasync",
      EnumAttribute::SwiftError => "swifterror",
      EnumAttribute::SwiftSelf => "swiftself",
      EnumAttribute::WillReturn => "willreturn",
      EnumAttribute::Writable => "writable",
      EnumAttribute::WriteOnly => "writeonly",
      EnumAttribute::ZExt => "zeroext",
      EnumAttribute::Alignment => "align",
      EnumAttribute::AllocKind => "allockind",
      EnumAttribute::AllocSize => "allocsize",
      EnumAttribute::Captures => "captures",
      EnumAttribute::DeadOnReturn => "dead_on_return",
      EnumAttribute::DenormalFPEnv => "denormal_fpenv",
      EnumAttribute::Dereferenceable => "dereferenceable",
      EnumAttribute::DereferenceableOrNull => "dereferenceable_or_null",
      EnumAttribute::Memory => "memory",
      EnumAttribute::NoFPClass => "nofpclass",
      EnumAttribute::StackAlignment => "alignstack",
      EnumAttribute::UWTable => "uwtable",
      EnumAttribute::VScaleRange => "vscale_range",
      EnumAttribute::Unknown(_) => "unknown",
    }
  }

  /// Reports whether this attribute carries an integer payload.
  public func takes_value(self: *EnumAttribute) -> bool {
    match *self {
      EnumAttribute::Alignment => true,
      EnumAttribute::AllocKind => true,
      EnumAttribute::AllocSize => true,
      EnumAttribute::Captures => true,
      EnumAttribute::DeadOnReturn => true,
      EnumAttribute::DenormalFPEnv => true,
      EnumAttribute::Dereferenceable => true,
      EnumAttribute::DereferenceableOrNull => true,
      EnumAttribute::Memory => true,
      EnumAttribute::NoFPClass => true,
      EnumAttribute::StackAlignment => true,
      EnumAttribute::UWTable => true,
      EnumAttribute::VScaleRange => true,
      _ => false,
    }
  }

  /// Reports whether this attribute is valid on a function.
  public func allows_function(self: *EnumAttribute) -> bool {
    match *self {
      EnumAttribute::AlwaysInline => true,
      EnumAttribute::Builtin => true,
      EnumAttribute::Cold => true,
      EnumAttribute::Convergent => true,
      EnumAttribute::CoroDestroyOnlyWhenComplete => true,
      EnumAttribute::CoroElideSafe => true,
      EnumAttribute::DisableSanitizerInstrumentation => true,
      EnumAttribute::Flatten => true,
      EnumAttribute::FnRetThunkExtern => true,
      EnumAttribute::Hot => true,
      EnumAttribute::HybridPatchable => true,
      EnumAttribute::InlineHint => true,
      EnumAttribute::JumpTable => true,
      EnumAttribute::MinSize => true,
      EnumAttribute::MustProgress => true,
      EnumAttribute::Naked => true,
      EnumAttribute::NoBuiltin => true,
      EnumAttribute::NoCallback => true,
      EnumAttribute::NoCfCheck => true,
      EnumAttribute::NoCreateUndefOrPoison => true,
      EnumAttribute::NoDivergenceSource => true,
      EnumAttribute::NoDuplicate => true,
      EnumAttribute::NoFree => true,
      EnumAttribute::NoIPA => true,
      EnumAttribute::NoImplicitFloat => true,
      EnumAttribute::NoInline => true,
      EnumAttribute::NoMerge => true,
      EnumAttribute::NoOutline => true,
      EnumAttribute::NoProfile => true,
      EnumAttribute::NoRecurse => true,
      EnumAttribute::NoRedZone => true,
      EnumAttribute::NoReturn => true,
      EnumAttribute::NoSanitizeBounds => true,
      EnumAttribute::NoSanitizeCoverage => true,
      EnumAttribute::NoSync => true,
      EnumAttribute::NoUnwind => true,
      EnumAttribute::NonLazyBind => true,
      EnumAttribute::NullPointerIsValid => true,
      EnumAttribute::OptForFuzzing => true,
      EnumAttribute::OptimizeForDebugging => true,
      EnumAttribute::OptimizeForSize => true,
      EnumAttribute::OptimizeNone => true,
      EnumAttribute::PresplitCoroutine => true,
      EnumAttribute::ReturnsTwice => true,
      EnumAttribute::SafeStack => true,
      EnumAttribute::SanitizeAddress => true,
      EnumAttribute::SanitizeAllocToken => true,
      EnumAttribute::SanitizeHWAddress => true,
      EnumAttribute::SanitizeMemTag => true,
      EnumAttribute::SanitizeMemory => true,
      EnumAttribute::SanitizeNumericalStability => true,
      EnumAttribute::SanitizeRealtime => true,
      EnumAttribute::SanitizeRealtimeBlocking => true,
      EnumAttribute::SanitizeThread => true,
      EnumAttribute::SanitizeType => true,
      EnumAttribute::ShadowCallStack => true,
      EnumAttribute::SkipProfile => true,
      EnumAttribute::Speculatable => true,
      EnumAttribute::SpeculativeLoadHardening => true,
      EnumAttribute::StackProtect => true,
      EnumAttribute::StackProtectReq => true,
      EnumAttribute::StackProtectStrong => true,
      EnumAttribute::StrictFP => true,
      EnumAttribute::WillReturn => true,
      EnumAttribute::AllocKind => true,
      EnumAttribute::AllocSize => true,
      EnumAttribute::DenormalFPEnv => true,
      EnumAttribute::Memory => true,
      EnumAttribute::StackAlignment => true,
      EnumAttribute::UWTable => true,
      EnumAttribute::VScaleRange => true,
      _ => false,
    }
  }

  /// Reports whether this attribute is valid on a parameter.
  public func allows_parameter(self: *EnumAttribute) -> bool {
    match *self {
      EnumAttribute::AllocAlign => true,
      EnumAttribute::AllocatedPointer => true,
      EnumAttribute::DeadOnUnwind => true,
      EnumAttribute::ImmArg => true,
      EnumAttribute::InReg => true,
      EnumAttribute::Nest => true,
      EnumAttribute::NoAlias => true,
      EnumAttribute::NoExt => true,
      EnumAttribute::NoFree => true,
      EnumAttribute::NoUndef => true,
      EnumAttribute::NonNull => true,
      EnumAttribute::ReadNone => true,
      EnumAttribute::ReadOnly => true,
      EnumAttribute::Returned => true,
      EnumAttribute::SExt => true,
      EnumAttribute::SwiftAsync => true,
      EnumAttribute::SwiftError => true,
      EnumAttribute::SwiftSelf => true,
      EnumAttribute::Writable => true,
      EnumAttribute::WriteOnly => true,
      EnumAttribute::ZExt => true,
      EnumAttribute::Alignment => true,
      EnumAttribute::Captures => true,
      EnumAttribute::DeadOnReturn => true,
      EnumAttribute::Dereferenceable => true,
      EnumAttribute::DereferenceableOrNull => true,
      EnumAttribute::NoFPClass => true,
      EnumAttribute::StackAlignment => true,
      _ => false,
    }
  }

  /// Reports whether this attribute is valid on a return value.
  public func allows_return(self: *EnumAttribute) -> bool {
    match *self {
      EnumAttribute::InReg => true,
      EnumAttribute::NoAlias => true,
      EnumAttribute::NoExt => true,
      EnumAttribute::NoUndef => true,
      EnumAttribute::NonNull => true,
      EnumAttribute::SExt => true,
      EnumAttribute::ZExt => true,
      EnumAttribute::Alignment => true,
      EnumAttribute::Dereferenceable => true,
      EnumAttribute::DereferenceableOrNull => true,
      EnumAttribute::NoFPClass => true,
      EnumAttribute::StackAlignment => true,
      _ => false,
    }
  }

  /// Reports whether this attribute kind is known to this catalog.
  public func is_known(self: *EnumAttribute) -> bool {
    match *self {
      EnumAttribute::Unknown(_) => false,
      _ => true,
    }
  }

  /// Converts a raw kind code into the public catalog entry.
  public func from_code(code: u32) -> EnumAttribute {
    match code {
      1u32 => EnumAttribute::AllocAlign,
      2u32 => EnumAttribute::AllocatedPointer,
      3u32 => EnumAttribute::AlwaysInline,
      4u32 => EnumAttribute::Builtin,
      5u32 => EnumAttribute::Cold,
      6u32 => EnumAttribute::Convergent,
      7u32 => EnumAttribute::CoroDestroyOnlyWhenComplete,
      8u32 => EnumAttribute::CoroElideSafe,
      9u32 => EnumAttribute::DeadOnUnwind,
      10u32 => EnumAttribute::DisableSanitizerInstrumentation,
      11u32 => EnumAttribute::Flatten,
      12u32 => EnumAttribute::FnRetThunkExtern,
      13u32 => EnumAttribute::Hot,
      14u32 => EnumAttribute::HybridPatchable,
      15u32 => EnumAttribute::ImmArg,
      16u32 => EnumAttribute::InReg,
      17u32 => EnumAttribute::InlineHint,
      18u32 => EnumAttribute::JumpTable,
      19u32 => EnumAttribute::MinSize,
      20u32 => EnumAttribute::MustProgress,
      21u32 => EnumAttribute::Naked,
      22u32 => EnumAttribute::Nest,
      23u32 => EnumAttribute::NoAlias,
      24u32 => EnumAttribute::NoBuiltin,
      25u32 => EnumAttribute::NoCallback,
      26u32 => EnumAttribute::NoCfCheck,
      27u32 => EnumAttribute::NoCreateUndefOrPoison,
      28u32 => EnumAttribute::NoDivergenceSource,
      29u32 => EnumAttribute::NoDuplicate,
      30u32 => EnumAttribute::NoExt,
      31u32 => EnumAttribute::NoFree,
      32u32 => EnumAttribute::NoIPA,
      33u32 => EnumAttribute::NoImplicitFloat,
      34u32 => EnumAttribute::NoInline,
      35u32 => EnumAttribute::NoMerge,
      36u32 => EnumAttribute::NoOutline,
      37u32 => EnumAttribute::NoProfile,
      38u32 => EnumAttribute::NoRecurse,
      39u32 => EnumAttribute::NoRedZone,
      40u32 => EnumAttribute::NoReturn,
      41u32 => EnumAttribute::NoSanitizeBounds,
      42u32 => EnumAttribute::NoSanitizeCoverage,
      43u32 => EnumAttribute::NoSync,
      44u32 => EnumAttribute::NoUndef,
      45u32 => EnumAttribute::NoUnwind,
      46u32 => EnumAttribute::NonLazyBind,
      47u32 => EnumAttribute::NonNull,
      48u32 => EnumAttribute::NullPointerIsValid,
      49u32 => EnumAttribute::OptForFuzzing,
      50u32 => EnumAttribute::OptimizeForDebugging,
      51u32 => EnumAttribute::OptimizeForSize,
      52u32 => EnumAttribute::OptimizeNone,
      53u32 => EnumAttribute::PresplitCoroutine,
      54u32 => EnumAttribute::ReadNone,
      55u32 => EnumAttribute::ReadOnly,
      56u32 => EnumAttribute::Returned,
      57u32 => EnumAttribute::ReturnsTwice,
      58u32 => EnumAttribute::SExt,
      59u32 => EnumAttribute::SafeStack,
      60u32 => EnumAttribute::SanitizeAddress,
      61u32 => EnumAttribute::SanitizeAllocToken,
      62u32 => EnumAttribute::SanitizeHWAddress,
      63u32 => EnumAttribute::SanitizeMemTag,
      64u32 => EnumAttribute::SanitizeMemory,
      65u32 => EnumAttribute::SanitizeNumericalStability,
      66u32 => EnumAttribute::SanitizeRealtime,
      67u32 => EnumAttribute::SanitizeRealtimeBlocking,
      68u32 => EnumAttribute::SanitizeThread,
      69u32 => EnumAttribute::SanitizeType,
      70u32 => EnumAttribute::ShadowCallStack,
      71u32 => EnumAttribute::SkipProfile,
      72u32 => EnumAttribute::Speculatable,
      73u32 => EnumAttribute::SpeculativeLoadHardening,
      74u32 => EnumAttribute::StackProtect,
      75u32 => EnumAttribute::StackProtectReq,
      76u32 => EnumAttribute::StackProtectStrong,
      77u32 => EnumAttribute::StrictFP,
      78u32 => EnumAttribute::SwiftAsync,
      79u32 => EnumAttribute::SwiftError,
      80u32 => EnumAttribute::SwiftSelf,
      81u32 => EnumAttribute::WillReturn,
      82u32 => EnumAttribute::Writable,
      83u32 => EnumAttribute::WriteOnly,
      84u32 => EnumAttribute::ZExt,
      91u32 => EnumAttribute::Alignment,
      92u32 => EnumAttribute::AllocKind,
      93u32 => EnumAttribute::AllocSize,
      94u32 => EnumAttribute::Captures,
      95u32 => EnumAttribute::DeadOnReturn,
      96u32 => EnumAttribute::DenormalFPEnv,
      97u32 => EnumAttribute::Dereferenceable,
      98u32 => EnumAttribute::DereferenceableOrNull,
      99u32 => EnumAttribute::Memory,
      100u32 => EnumAttribute::NoFPClass,
      101u32 => EnumAttribute::StackAlignment,
      102u32 => EnumAttribute::UWTable,
      103u32 => EnumAttribute::VScaleRange,
      other => EnumAttribute::Unknown(other),
    }
  }
}
