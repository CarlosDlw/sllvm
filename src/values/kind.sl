//! Public classification for LLVM values.
//!
//! [`ValueKind`] mirrors `LLVMValueKind` for the LLVM 23.1 baseline. Unknown
//! values preserve their numeric code instead of being collapsed.

module values;

/// The category of an LLVM value.
public enum ValueKind {
  /// A function parameter.
  Argument,
  /// A basic block value.
  BasicBlock,
  /// A memory-use marker.
  MemoryUse,
  /// A memory-definition marker.
  MemoryDef,
  /// A memory-phi marker.
  MemoryPhi,
  /// A function value.
  Function,
  /// A global alias.
  GlobalAlias,
  /// A global ifunc.
  GlobalIFunc,
  /// A global variable.
  GlobalVariable,
  /// A basic-block address constant.
  BlockAddress,
  /// A constant expression.
  ConstantExpr,
  /// A constant array.
  ConstantArray,
  /// A constant struct.
  ConstantStruct,
  /// A constant fixed vector.
  ConstantVector,
  /// An undef constant.
  Undef,
  /// An aggregate-zero constant.
  AggregateZero,
  /// A constant data array.
  DataArray,
  /// A constant data vector.
  DataVector,
  /// An integer constant.
  ConstantInt,
  /// A byte constant.
  ConstantByte,
  /// A floating-point constant.
  ConstantFP,
  /// A pointer-null constant.
  PointerNull,
  /// A token-none constant.
  TokenNone,
  /// Metadata viewed as a value.
  MetadataAsValue,
  /// An inline-assembly value.
  InlineAsm,
  /// An instruction result.
  Instruction,
  /// A poison constant.
  Poison,
  /// A target-extension none constant.
  TargetNone,
  /// An authenticated pointer constant.
  PtrAuth,
  /// A kind value not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for ValueKind {}

impl Clone for ValueKind {
  func clone(self: *ValueKind) -> ValueKind {
    *self
  }
}

impl PartialEq for ValueKind {
  func eq(self: *ValueKind, other: *ValueKind) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for ValueKind {}

impl ValueKind {
  /// Returns the numeric `LLVMValueKind` code for this kind.
  public func code(self: *ValueKind) -> u32 {
    match *self {
      ValueKind::Argument => 0u32,
      ValueKind::BasicBlock => 1u32,
      ValueKind::MemoryUse => 2u32,
      ValueKind::MemoryDef => 3u32,
      ValueKind::MemoryPhi => 4u32,
      ValueKind::Function => 5u32,
      ValueKind::GlobalAlias => 6u32,
      ValueKind::GlobalIFunc => 7u32,
      ValueKind::GlobalVariable => 8u32,
      ValueKind::BlockAddress => 9u32,
      ValueKind::ConstantExpr => 10u32,
      ValueKind::ConstantArray => 11u32,
      ValueKind::ConstantStruct => 12u32,
      ValueKind::ConstantVector => 13u32,
      ValueKind::Undef => 14u32,
      ValueKind::AggregateZero => 15u32,
      ValueKind::DataArray => 16u32,
      ValueKind::DataVector => 17u32,
      ValueKind::ConstantInt => 18u32,
      ValueKind::ConstantByte => 19u32,
      ValueKind::ConstantFP => 20u32,
      ValueKind::PointerNull => 21u32,
      ValueKind::TokenNone => 22u32,
      ValueKind::MetadataAsValue => 23u32,
      ValueKind::InlineAsm => 24u32,
      ValueKind::Instruction => 25u32,
      ValueKind::Poison => 26u32,
      ValueKind::TargetNone => 27u32,
      ValueKind::PtrAuth => 28u32,
      ValueKind::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name of this kind.
  public func name(self: *ValueKind) -> *str {
    match *self {
      ValueKind::Argument => "Argument",
      ValueKind::BasicBlock => "BasicBlock",
      ValueKind::MemoryUse => "MemoryUse",
      ValueKind::MemoryDef => "MemoryDef",
      ValueKind::MemoryPhi => "MemoryPhi",
      ValueKind::Function => "Function",
      ValueKind::GlobalAlias => "GlobalAlias",
      ValueKind::GlobalIFunc => "GlobalIFunc",
      ValueKind::GlobalVariable => "GlobalVariable",
      ValueKind::BlockAddress => "BlockAddress",
      ValueKind::ConstantExpr => "ConstantExpr",
      ValueKind::ConstantArray => "ConstantArray",
      ValueKind::ConstantStruct => "ConstantStruct",
      ValueKind::ConstantVector => "ConstantVector",
      ValueKind::Undef => "Undef",
      ValueKind::AggregateZero => "AggregateZero",
      ValueKind::DataArray => "DataArray",
      ValueKind::DataVector => "DataVector",
      ValueKind::ConstantInt => "ConstantInt",
      ValueKind::ConstantByte => "ConstantByte",
      ValueKind::ConstantFP => "ConstantFP",
      ValueKind::PointerNull => "PointerNull",
      ValueKind::TokenNone => "TokenNone",
      ValueKind::MetadataAsValue => "MetadataAsValue",
      ValueKind::InlineAsm => "InlineAsm",
      ValueKind::Instruction => "Instruction",
      ValueKind::Poison => "Poison",
      ValueKind::TargetNone => "TargetNone",
      ValueKind::PtrAuth => "PtrAuth",
      ValueKind::Unknown(_) => "Unknown",
    }
  }
}

/// Converts a raw `LLVMValueKind` code into the public enum.
internal func value_kind_from_code(code: u32) -> ValueKind {
  match code {
    0u32 => ValueKind::Argument,
    1u32 => ValueKind::BasicBlock,
    2u32 => ValueKind::MemoryUse,
    3u32 => ValueKind::MemoryDef,
    4u32 => ValueKind::MemoryPhi,
    5u32 => ValueKind::Function,
    6u32 => ValueKind::GlobalAlias,
    7u32 => ValueKind::GlobalIFunc,
    8u32 => ValueKind::GlobalVariable,
    9u32 => ValueKind::BlockAddress,
    10u32 => ValueKind::ConstantExpr,
    11u32 => ValueKind::ConstantArray,
    12u32 => ValueKind::ConstantStruct,
    13u32 => ValueKind::ConstantVector,
    14u32 => ValueKind::Undef,
    15u32 => ValueKind::AggregateZero,
    16u32 => ValueKind::DataArray,
    17u32 => ValueKind::DataVector,
    18u32 => ValueKind::ConstantInt,
    19u32 => ValueKind::ConstantByte,
    20u32 => ValueKind::ConstantFP,
    21u32 => ValueKind::PointerNull,
    22u32 => ValueKind::TokenNone,
    23u32 => ValueKind::MetadataAsValue,
    24u32 => ValueKind::InlineAsm,
    25u32 => ValueKind::Instruction,
    26u32 => ValueKind::Poison,
    27u32 => ValueKind::TargetNone,
    28u32 => ValueKind::PtrAuth,
    other => ValueKind::Unknown(other),
  }
}
