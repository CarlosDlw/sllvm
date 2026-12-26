//! LLVM calling conventions.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Calling convention of a function, mirroring `LLVMCallConv` for LLVM 23.1.
public enum CallingConv {
  /// The standard C calling convention.
  C,
  /// The fast calling convention.
  Fast,
  /// The cold calling convention.
  Cold,
  /// The GHC calling convention.
  GHC,
  /// The HiPE calling convention.
  HiPE,
  /// The any-register calling convention.
  AnyReg,
  /// Preserve most registers across the call.
  PreserveMost,
  /// Preserve all registers across the call.
  PreserveAll,
  /// The Swift calling convention.
  Swift,
  /// The C++ fast-TLS calling convention.
  CXXFASTTLS,
  /// The 32-bit x86 stdcall calling convention.
  X86Stdcall,
  /// The 32-bit x86 fastcall calling convention.
  X86Fastcall,
  /// The ARM APCS calling convention.
  ARM_APCS,
  /// The ARM AAPCS calling convention.
  ARM_AAPCS,
  /// The ARM AAPCS VFP calling convention.
  ARM_AAPCS_VFP,
  /// The MSP430 interrupt calling convention.
  MSP430_INTR,
  /// The 32-bit x86 thiscall calling convention.
  X86_ThisCall,
  /// The PTX kernel calling convention.
  PTX_Kernel,
  /// The PTX device calling convention.
  PTX_Device,
  /// The SPIR function calling convention.
  SPIR_FUNC,
  /// The SPIR kernel calling convention.
  SPIR_KERNEL,
  /// The Intel OpenCL built-in calling convention.
  Intel_OCL_BI,
  /// The x86-64 System V calling convention.
  X86_64_SysV,
  /// The 64-bit Windows calling convention.
  Win64,
  /// The x86 vectorcall calling convention.
  X86_VectorCall,
  /// The HHVM calling convention.
  HHVM,
  /// The HHVM C calling convention.
  HHVM_C,
  /// The x86 interrupt calling convention.
  X86_INTR,
  /// The AVR interrupt calling convention.
  AVR_INTR,
  /// The AVR signal calling convention.
  AVR_SIGNAL,
  /// The AVR built-in calling convention.
  AVR_BUILTIN,
  /// The AMDGPU vertex-shader calling convention.
  AMDGPU_VS,
  /// The AMDGPU geometry-shader calling convention.
  AMDGPU_GS,
  /// The AMDGPU pixel-shader calling convention.
  AMDGPU_PS,
  /// The AMDGPU compute-shader calling convention.
  AMDGPU_CS,
  /// The AMDGPU kernel calling convention.
  AMDGPU_KERNEL,
  /// The x86 regcall calling convention.
  X86_RegCall,
  /// The AMDGPU hull-shader calling convention.
  AMDGPU_HS,
  /// The MSP430 built-in calling convention.
  MSP430_BUILTIN,
  /// The AMDGPU local-shader calling convention.
  AMDGPU_LS,
  /// The AMDGPU export-shader calling convention.
  AMDGPU_ES,
  /// A calling-convention code not defined by this LLVM baseline.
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
