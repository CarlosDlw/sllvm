//! Public classification for LLVM opcodes.
//!
//! [`Opcode`] mirrors `LLVMOpcode` for the LLVM 23.1 baseline. Unknown values
//! preserve their numeric code instead of being collapsed.

module values;

/// The opcode of an LLVM instruction or constant expression.
public enum Opcode {
  /// Return terminator.
  Ret,
  /// Unconditional branch terminator.
  UncondBr,
  /// Conditional branch terminator.
  CondBr,
  /// Switch terminator.
  Switch,
  /// Indirect branch terminator.
  IndirectBr,
  /// Invoke terminator.
  Invoke,
  /// Unreachable terminator.
  Unreachable,
  /// Call-branch terminator.
  CallBr,
  /// Floating-point negate.
  FNeg,
  /// Integer add.
  Add,
  /// Floating-point add.
  FAdd,
  /// Integer subtract.
  Sub,
  /// Floating-point subtract.
  FSub,
  /// Integer multiply.
  Mul,
  /// Floating-point multiply.
  FMul,
  /// Unsigned integer divide.
  UDiv,
  /// Signed integer divide.
  SDiv,
  /// Floating-point divide.
  FDiv,
  /// Unsigned integer remainder.
  URem,
  /// Signed integer remainder.
  SRem,
  /// Floating-point remainder.
  FRem,
  /// Shift left.
  Shl,
  /// Logical shift right.
  LShr,
  /// Arithmetic shift right.
  AShr,
  /// Bitwise and.
  And,
  /// Bitwise or.
  Or,
  /// Bitwise xor.
  Xor,
  /// Stack allocation.
  Alloca,
  /// Memory load.
  Load,
  /// Memory store.
  Store,
  /// Get element pointer.
  GetElementPtr,
  /// Integer truncation.
  Trunc,
  /// Integer zero extension.
  ZExt,
  /// Integer sign extension.
  SExt,
  /// Float-to-unsigned-integer conversion.
  FPToUI,
  /// Float-to-signed-integer conversion.
  FPToSI,
  /// Unsigned-integer-to-float conversion.
  UIToFP,
  /// Signed-integer-to-float conversion.
  SIToFP,
  /// Float truncation.
  FPTrunc,
  /// Float extension.
  FPExt,
  /// Pointer-to-integer conversion.
  PtrToInt,
  /// Pointer-to-address conversion.
  PtrToAddr,
  /// Integer-to-pointer conversion.
  IntToPtr,
  /// Bit cast.
  BitCast,
  /// Address-space cast.
  AddrSpaceCast,
  /// Integer comparison.
  ICmp,
  /// Floating-point comparison.
  FCmp,
  /// Phi node.
  Phi,
  /// Call.
  Call,
  /// Select.
  Select,
  /// Reserved user operation one.
  UserOp1,
  /// Reserved user operation two.
  UserOp2,
  /// Variable argument access.
  VAArg,
  /// Vector element extraction.
  ExtractElement,
  /// Vector element insertion.
  InsertElement,
  /// Vector shuffle.
  ShuffleVector,
  /// Aggregate element extraction.
  ExtractValue,
  /// Aggregate element insertion.
  InsertValue,
  /// Freeze.
  Freeze,
  /// Memory fence.
  Fence,
  /// Atomic compare-and-exchange.
  AtomicCmpXchg,
  /// Atomic read-modify-write.
  AtomicRMW,
  /// Resume.
  Resume,
  /// Landing pad.
  LandingPad,
  /// Cleanup return.
  CleanupRet,
  /// Catch return.
  CatchRet,
  /// Catch pad.
  CatchPad,
  /// Cleanup pad.
  CleanupPad,
  /// Catch switch.
  CatchSwitch,
  /// An opcode value not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for Opcode {}

impl Clone for Opcode {
  func clone(self: *Opcode) -> Opcode {
    *self
  }
}

impl PartialEq for Opcode {
  func eq(self: *Opcode, other: *Opcode) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for Opcode {}

impl Opcode {
  /// Returns the numeric `LLVMOpcode` code for this opcode.
  public func code(self: *Opcode) -> u32 {
    match *self {
      Opcode::Ret => 1u32,
      Opcode::UncondBr => 70u32,
      Opcode::CondBr => 71u32,
      Opcode::Switch => 3u32,
      Opcode::IndirectBr => 4u32,
      Opcode::Invoke => 5u32,
      Opcode::Unreachable => 7u32,
      Opcode::CallBr => 67u32,
      Opcode::FNeg => 66u32,
      Opcode::Add => 8u32,
      Opcode::FAdd => 9u32,
      Opcode::Sub => 10u32,
      Opcode::FSub => 11u32,
      Opcode::Mul => 12u32,
      Opcode::FMul => 13u32,
      Opcode::UDiv => 14u32,
      Opcode::SDiv => 15u32,
      Opcode::FDiv => 16u32,
      Opcode::URem => 17u32,
      Opcode::SRem => 18u32,
      Opcode::FRem => 19u32,
      Opcode::Shl => 20u32,
      Opcode::LShr => 21u32,
      Opcode::AShr => 22u32,
      Opcode::And => 23u32,
      Opcode::Or => 24u32,
      Opcode::Xor => 25u32,
      Opcode::Alloca => 26u32,
      Opcode::Load => 27u32,
      Opcode::Store => 28u32,
      Opcode::GetElementPtr => 29u32,
      Opcode::Trunc => 30u32,
      Opcode::ZExt => 31u32,
      Opcode::SExt => 32u32,
      Opcode::FPToUI => 33u32,
      Opcode::FPToSI => 34u32,
      Opcode::UIToFP => 35u32,
      Opcode::SIToFP => 36u32,
      Opcode::FPTrunc => 37u32,
      Opcode::FPExt => 38u32,
      Opcode::PtrToInt => 39u32,
      Opcode::PtrToAddr => 69u32,
      Opcode::IntToPtr => 40u32,
      Opcode::BitCast => 41u32,
      Opcode::AddrSpaceCast => 60u32,
      Opcode::ICmp => 42u32,
      Opcode::FCmp => 43u32,
      Opcode::Phi => 44u32,
      Opcode::Call => 45u32,
      Opcode::Select => 46u32,
      Opcode::UserOp1 => 47u32,
      Opcode::UserOp2 => 48u32,
      Opcode::VAArg => 49u32,
      Opcode::ExtractElement => 50u32,
      Opcode::InsertElement => 51u32,
      Opcode::ShuffleVector => 52u32,
      Opcode::ExtractValue => 53u32,
      Opcode::InsertValue => 54u32,
      Opcode::Freeze => 68u32,
      Opcode::Fence => 55u32,
      Opcode::AtomicCmpXchg => 56u32,
      Opcode::AtomicRMW => 57u32,
      Opcode::Resume => 58u32,
      Opcode::LandingPad => 59u32,
      Opcode::CleanupRet => 61u32,
      Opcode::CatchRet => 62u32,
      Opcode::CatchPad => 63u32,
      Opcode::CleanupPad => 64u32,
      Opcode::CatchSwitch => 65u32,
      Opcode::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name of this opcode.
  public func name(self: *Opcode) -> *str {
    match *self {
      Opcode::Ret => "Ret",
      Opcode::UncondBr => "UncondBr",
      Opcode::CondBr => "CondBr",
      Opcode::Switch => "Switch",
      Opcode::IndirectBr => "IndirectBr",
      Opcode::Invoke => "Invoke",
      Opcode::Unreachable => "Unreachable",
      Opcode::CallBr => "CallBr",
      Opcode::FNeg => "FNeg",
      Opcode::Add => "Add",
      Opcode::FAdd => "FAdd",
      Opcode::Sub => "Sub",
      Opcode::FSub => "FSub",
      Opcode::Mul => "Mul",
      Opcode::FMul => "FMul",
      Opcode::UDiv => "UDiv",
      Opcode::SDiv => "SDiv",
      Opcode::FDiv => "FDiv",
      Opcode::URem => "URem",
      Opcode::SRem => "SRem",
      Opcode::FRem => "FRem",
      Opcode::Shl => "Shl",
      Opcode::LShr => "LShr",
      Opcode::AShr => "AShr",
      Opcode::And => "And",
      Opcode::Or => "Or",
      Opcode::Xor => "Xor",
      Opcode::Alloca => "Alloca",
      Opcode::Load => "Load",
      Opcode::Store => "Store",
      Opcode::GetElementPtr => "GetElementPtr",
      Opcode::Trunc => "Trunc",
      Opcode::ZExt => "ZExt",
      Opcode::SExt => "SExt",
      Opcode::FPToUI => "FPToUI",
      Opcode::FPToSI => "FPToSI",
      Opcode::UIToFP => "UIToFP",
      Opcode::SIToFP => "SIToFP",
      Opcode::FPTrunc => "FPTrunc",
      Opcode::FPExt => "FPExt",
      Opcode::PtrToInt => "PtrToInt",
      Opcode::PtrToAddr => "PtrToAddr",
      Opcode::IntToPtr => "IntToPtr",
      Opcode::BitCast => "BitCast",
      Opcode::AddrSpaceCast => "AddrSpaceCast",
      Opcode::ICmp => "ICmp",
      Opcode::FCmp => "FCmp",
      Opcode::Phi => "Phi",
      Opcode::Call => "Call",
      Opcode::Select => "Select",
      Opcode::UserOp1 => "UserOp1",
      Opcode::UserOp2 => "UserOp2",
      Opcode::VAArg => "VAArg",
      Opcode::ExtractElement => "ExtractElement",
      Opcode::InsertElement => "InsertElement",
      Opcode::ShuffleVector => "ShuffleVector",
      Opcode::ExtractValue => "ExtractValue",
      Opcode::InsertValue => "InsertValue",
      Opcode::Freeze => "Freeze",
      Opcode::Fence => "Fence",
      Opcode::AtomicCmpXchg => "AtomicCmpXchg",
      Opcode::AtomicRMW => "AtomicRMW",
      Opcode::Resume => "Resume",
      Opcode::LandingPad => "LandingPad",
      Opcode::CleanupRet => "CleanupRet",
      Opcode::CatchRet => "CatchRet",
      Opcode::CatchPad => "CatchPad",
      Opcode::CleanupPad => "CleanupPad",
      Opcode::CatchSwitch => "CatchSwitch",
      Opcode::Unknown(_) => "Unknown",
    }
  }
}

/// Converts a raw `LLVMOpcode` code into the public enum.
internal func opcode_from_code(code: u32) -> Opcode {
  match code {
    1u32 => Opcode::Ret,
    3u32 => Opcode::Switch,
    4u32 => Opcode::IndirectBr,
    5u32 => Opcode::Invoke,
    7u32 => Opcode::Unreachable,
    8u32 => Opcode::Add,
    9u32 => Opcode::FAdd,
    10u32 => Opcode::Sub,
    11u32 => Opcode::FSub,
    12u32 => Opcode::Mul,
    13u32 => Opcode::FMul,
    14u32 => Opcode::UDiv,
    15u32 => Opcode::SDiv,
    16u32 => Opcode::FDiv,
    17u32 => Opcode::URem,
    18u32 => Opcode::SRem,
    19u32 => Opcode::FRem,
    20u32 => Opcode::Shl,
    21u32 => Opcode::LShr,
    22u32 => Opcode::AShr,
    23u32 => Opcode::And,
    24u32 => Opcode::Or,
    25u32 => Opcode::Xor,
    26u32 => Opcode::Alloca,
    27u32 => Opcode::Load,
    28u32 => Opcode::Store,
    29u32 => Opcode::GetElementPtr,
    30u32 => Opcode::Trunc,
    31u32 => Opcode::ZExt,
    32u32 => Opcode::SExt,
    33u32 => Opcode::FPToUI,
    34u32 => Opcode::FPToSI,
    35u32 => Opcode::UIToFP,
    36u32 => Opcode::SIToFP,
    37u32 => Opcode::FPTrunc,
    38u32 => Opcode::FPExt,
    39u32 => Opcode::PtrToInt,
    40u32 => Opcode::IntToPtr,
    41u32 => Opcode::BitCast,
    42u32 => Opcode::ICmp,
    43u32 => Opcode::FCmp,
    44u32 => Opcode::Phi,
    45u32 => Opcode::Call,
    46u32 => Opcode::Select,
    47u32 => Opcode::UserOp1,
    48u32 => Opcode::UserOp2,
    49u32 => Opcode::VAArg,
    50u32 => Opcode::ExtractElement,
    51u32 => Opcode::InsertElement,
    52u32 => Opcode::ShuffleVector,
    53u32 => Opcode::ExtractValue,
    54u32 => Opcode::InsertValue,
    55u32 => Opcode::Fence,
    56u32 => Opcode::AtomicCmpXchg,
    57u32 => Opcode::AtomicRMW,
    58u32 => Opcode::Resume,
    59u32 => Opcode::LandingPad,
    60u32 => Opcode::AddrSpaceCast,
    61u32 => Opcode::CleanupRet,
    62u32 => Opcode::CatchRet,
    63u32 => Opcode::CatchPad,
    64u32 => Opcode::CleanupPad,
    65u32 => Opcode::CatchSwitch,
    66u32 => Opcode::FNeg,
    67u32 => Opcode::CallBr,
    68u32 => Opcode::Freeze,
    69u32 => Opcode::PtrToAddr,
    70u32 => Opcode::UncondBr,
    71u32 => Opcode::CondBr,
    other => Opcode::Unknown(other),
  }
}
