//! LLVM calling conventions.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Calling convention of a function, mirroring `LLVMCallConv` for LLVM 23.1.
public enum CallingConv {
  C,
  Fast,
  Cold,
  GHC,
  HiPE,
  AnyReg,
  PreserveMost,
  PreserveAll,
  Swift,
  CXXFASTTLS,
  X86Stdcall,
  X86Fastcall,
  ARM_APCS,
  ARM_AAPCS,
  ARM_AAPCS_VFP,
  MSP430_INTR,
  X86_ThisCall,
  PTX_Kernel,
  PTX_Device,
  SPIR_FUNC,
  SPIR_KERNEL,
  Intel_OCL_BI,
  X86_64_SysV,
  Win64,
  X86_VectorCall,
  HHVM,
  HHVM_C,
  X86_INTR,
  AVR_INTR,
  AVR_SIGNAL,
  AVR_BUILTIN,
  AMDGPU_VS,
  AMDGPU_GS,
  AMDGPU_PS,
  AMDGPU_CS,
  AMDGPU_KERNEL,
  X86_RegCall,
  AMDGPU_HS,
  MSP430_BUILTIN,
  AMDGPU_LS,
  AMDGPU_ES,
  Unknown(u32),
}

impl Copy for CallingConv {}

impl Clone for CallingConv {
  func clone(self: *CallingConv) -> CallingConv {
    *self
  }
}

impl PartialEq for CallingConv {
  func eq(self: *CallingConv, other: *CallingConv) -> bool {
    match *self {
      CallingConv::Unknown(code) => match *other {
        CallingConv::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        CallingConv::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for CallingConv {}

impl CallingConv {
  /// Returns the numeric `LLVMCallConv` code.
  public func code(self: *CallingConv) -> u32 {
    match *self {
      CallingConv::C => 0u32,
      CallingConv::Fast => 8u32,
      CallingConv::Cold => 9u32,
      CallingConv::GHC => 10u32,
      CallingConv::HiPE => 11u32,
      CallingConv::AnyReg => 13u32,
      CallingConv::PreserveMost => 14u32,
      CallingConv::PreserveAll => 15u32,
      CallingConv::Swift => 16u32,
      CallingConv::CXXFASTTLS => 17u32,
      CallingConv::X86Stdcall => 64u32,
      CallingConv::X86Fastcall => 65u32,
      CallingConv::ARM_APCS => 66u32,
      CallingConv::ARM_AAPCS => 67u32,
      CallingConv::ARM_AAPCS_VFP => 68u32,
      CallingConv::MSP430_INTR => 69u32,
      CallingConv::X86_ThisCall => 70u32,
      CallingConv::PTX_Kernel => 71u32,
      CallingConv::PTX_Device => 72u32,
      CallingConv::SPIR_FUNC => 75u32,
      CallingConv::SPIR_KERNEL => 76u32,
      CallingConv::Intel_OCL_BI => 77u32,
      CallingConv::X86_64_SysV => 78u32,
      CallingConv::Win64 => 79u32,
      CallingConv::X86_VectorCall => 80u32,
      CallingConv::HHVM => 81u32,
      CallingConv::HHVM_C => 82u32,
      CallingConv::X86_INTR => 83u32,
      CallingConv::AVR_INTR => 84u32,
      CallingConv::AVR_SIGNAL => 85u32,
      CallingConv::AVR_BUILTIN => 86u32,
      CallingConv::AMDGPU_VS => 87u32,
      CallingConv::AMDGPU_GS => 88u32,
      CallingConv::AMDGPU_PS => 89u32,
      CallingConv::AMDGPU_CS => 90u32,
      CallingConv::AMDGPU_KERNEL => 91u32,
      CallingConv::X86_RegCall => 92u32,
      CallingConv::AMDGPU_HS => 93u32,
      CallingConv::MSP430_BUILTIN => 94u32,
      CallingConv::AMDGPU_LS => 95u32,
      CallingConv::AMDGPU_ES => 96u32,
      CallingConv::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *CallingConv) -> *str {
    match *self {
      CallingConv::C => "C",
      CallingConv::Fast => "Fast",
      CallingConv::Cold => "Cold",
      CallingConv::GHC => "GHC",
      CallingConv::HiPE => "HiPE",
      CallingConv::AnyReg => "AnyReg",
      CallingConv::PreserveMost => "PreserveMost",
      CallingConv::PreserveAll => "PreserveAll",
      CallingConv::Swift => "Swift",
      CallingConv::CXXFASTTLS => "CXXFASTTLS",
      CallingConv::X86Stdcall => "X86Stdcall",
      CallingConv::X86Fastcall => "X86Fastcall",
      CallingConv::ARM_APCS => "ARM_APCS",
      CallingConv::ARM_AAPCS => "ARM_AAPCS",
      CallingConv::ARM_AAPCS_VFP => "ARM_AAPCS_VFP",
      CallingConv::MSP430_INTR => "MSP430_INTR",
      CallingConv::X86_ThisCall => "X86_ThisCall",
      CallingConv::PTX_Kernel => "PTX_Kernel",
      CallingConv::PTX_Device => "PTX_Device",
      CallingConv::SPIR_FUNC => "SPIR_FUNC",
      CallingConv::SPIR_KERNEL => "SPIR_KERNEL",
      CallingConv::Intel_OCL_BI => "Intel_OCL_BI",
      CallingConv::X86_64_SysV => "X86_64_SysV",
      CallingConv::Win64 => "Win64",
      CallingConv::X86_VectorCall => "X86_VectorCall",
      CallingConv::HHVM => "HHVM",
      CallingConv::HHVM_C => "HHVM_C",
      CallingConv::X86_INTR => "X86_INTR",
      CallingConv::AVR_INTR => "AVR_INTR",
      CallingConv::AVR_SIGNAL => "AVR_SIGNAL",
      CallingConv::AVR_BUILTIN => "AVR_BUILTIN",
      CallingConv::AMDGPU_VS => "AMDGPU_VS",
      CallingConv::AMDGPU_GS => "AMDGPU_GS",
      CallingConv::AMDGPU_PS => "AMDGPU_PS",
      CallingConv::AMDGPU_CS => "AMDGPU_CS",
      CallingConv::AMDGPU_KERNEL => "AMDGPU_KERNEL",
      CallingConv::X86_RegCall => "X86_RegCall",
      CallingConv::AMDGPU_HS => "AMDGPU_HS",
      CallingConv::MSP430_BUILTIN => "MSP430_BUILTIN",
      CallingConv::AMDGPU_LS => "AMDGPU_LS",
      CallingConv::AMDGPU_ES => "AMDGPU_ES",
      CallingConv::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM calling-convention code, preserving unknown codes.
  internal func from_code(code: u32) -> CallingConv {
    match code {
      0u32 => CallingConv::C,
      8u32 => CallingConv::Fast,
      9u32 => CallingConv::Cold,
      10u32 => CallingConv::GHC,
      11u32 => CallingConv::HiPE,
      13u32 => CallingConv::AnyReg,
      14u32 => CallingConv::PreserveMost,
      15u32 => CallingConv::PreserveAll,
      16u32 => CallingConv::Swift,
      17u32 => CallingConv::CXXFASTTLS,
      64u32 => CallingConv::X86Stdcall,
      65u32 => CallingConv::X86Fastcall,
      66u32 => CallingConv::ARM_APCS,
      67u32 => CallingConv::ARM_AAPCS,
      68u32 => CallingConv::ARM_AAPCS_VFP,
      69u32 => CallingConv::MSP430_INTR,
      70u32 => CallingConv::X86_ThisCall,
      71u32 => CallingConv::PTX_Kernel,
      72u32 => CallingConv::PTX_Device,
      75u32 => CallingConv::SPIR_FUNC,
      76u32 => CallingConv::SPIR_KERNEL,
      77u32 => CallingConv::Intel_OCL_BI,
      78u32 => CallingConv::X86_64_SysV,
      79u32 => CallingConv::Win64,
      80u32 => CallingConv::X86_VectorCall,
      81u32 => CallingConv::HHVM,
      82u32 => CallingConv::HHVM_C,
      83u32 => CallingConv::X86_INTR,
      84u32 => CallingConv::AVR_INTR,
      85u32 => CallingConv::AVR_SIGNAL,
      86u32 => CallingConv::AVR_BUILTIN,
      87u32 => CallingConv::AMDGPU_VS,
      88u32 => CallingConv::AMDGPU_GS,
      89u32 => CallingConv::AMDGPU_PS,
      90u32 => CallingConv::AMDGPU_CS,
      91u32 => CallingConv::AMDGPU_KERNEL,
      92u32 => CallingConv::X86_RegCall,
      93u32 => CallingConv::AMDGPU_HS,
      94u32 => CallingConv::MSP430_BUILTIN,
      95u32 => CallingConv::AMDGPU_LS,
      96u32 => CallingConv::AMDGPU_ES,
      other => CallingConv::Unknown(other),
    }
  }

  /// Requires a known calling convention for an LLVM setter.
  internal func to_llvm_code(self: *CallingConv) -> Result<u32, Error> {
    match *self {
      CallingConv::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "calling convention code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
