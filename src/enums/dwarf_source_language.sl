//! DWARF source languages for compile units.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Source language of a DWARF compile unit.
///
/// The numeric codes mirror `LLVMDWARFSourceLanguage` for LLVM 23.1. Unknown
/// codes are preserved through `Unknown(u32)` on getters; compile-unit
/// construction rejects them with a typed `InvalidArgument` error before
/// calling LLVM.
public enum DWARFSourceLanguage {
  /// The C89 language code.
  C89,
  /// The C language code.
  C,
  /// The Ada 83 language code.
  Ada83,
  /// The C++ language code.
  CPlusPlus,
  /// The COBOL 74 language code.
  Cobol74,
  /// The COBOL 85 language code.
  Cobol85,
  /// The Fortran 77 language code.
  Fortran77,
  /// The Fortran 90 language code.
  Fortran90,
  /// The Pascal 83 language code.
  Pascal83,
  /// The Modula-2 language code.
  Modula2,
  /// The Java language code.
  Java,
  /// The C99 language code.
  C99,
  /// The Ada 95 language code.
  Ada95,
  /// The Fortran 95 language code.
  Fortran95,
  /// The PL/I language code.
  PLI,
  /// The Objective-C language code.
  ObjC,
  /// The Objective-C++ language code.
  ObjCPlusPlus,
  /// The Unified Parallel C language code.
  UPC,
  /// The D language code.
  D,
  /// The Python language code.
  Python,
  /// The OpenCL language code.
  OpenCL,
  /// The Go language code.
  Go,
  /// The Modula-3 language code.
  Modula3,
  /// The Haskell language code.
  Haskell,
  /// The C++ 2003 language code.
  CPlusPlus03,
  /// The C++11 language code.
  CPlusPlus11,
  /// The OCaml language code.
  OCaml,
  /// The Rust language code.
  Rust,
  /// The C11 language code.
  C11,
  /// The Swift language code.
  Swift,
  /// The Julia language code.
  Julia,
  /// The Dylan language code.
  Dylan,
  /// The C++14 language code.
  CPlusPlus14,
  /// The Fortran 2003 language code.
  Fortran03,
  /// The Fortran 2008 language code.
  Fortran08,
  /// The RenderScript language code.
  RenderScript,
  /// The BLISS language code.
  BLISS,
  /// The Kotlin language code.
  Kotlin,
  /// The Zig language code.
  Zig,
  /// The Crystal language code.
  Crystal,
  /// The C++17 language code.
  CPlusPlus17,
  /// The C++20 language code.
  CPlusPlus20,
  /// The C17 language code.
  C17,
  /// The Fortran 2018 language code.
  Fortran18,
  /// The Ada 2005 language code.
  Ada2005,
  /// The Ada 2012 language code.
  Ada2012,
  /// The HIP language code.
  HIP,
  /// The assembly language code.
  Assembly,
  /// The C# language code.
  CSharp,
  /// The Mojo language code.
  Mojo,
  /// The GLSL language code.
  GLSL,
  /// The GLSL ES language code.
  GLSLES,
  /// The HLSL language code.
  HLSL,
  /// The OpenCL C++ language code.
  OpenCLCPP,
  /// The C++ for OpenCL language code.
  CPPForOpenCL,
  /// The SYCL language code.
  SYCL,
  /// The Ruby language code.
  Ruby,
  /// The Move language code.
  Move,
  /// The Hylo language code.
  Hylo,
  /// The Metal language code.
  Metal,
  /// The MIPS assembler language code.
  MipsAssembler,
  /// The Google RenderScript language code.
  GoogleRenderScript,
  /// The Borland Delphi language code.
  BorlandDelphi,
  /// A language code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for DWARFSourceLanguage {}

impl Clone for DWARFSourceLanguage {
  func clone(self: *DWARFSourceLanguage) -> DWARFSourceLanguage {
    *self
  }
}

impl PartialEq for DWARFSourceLanguage {
  func eq(self: *DWARFSourceLanguage, other: *DWARFSourceLanguage) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for DWARFSourceLanguage {}

impl DWARFSourceLanguage {
  /// Returns the numeric `LLVMDWARFSourceLanguage` code.
  public func code(self: *DWARFSourceLanguage) -> u32 {
    match *self {
      DWARFSourceLanguage::C89 => 0u32,
      DWARFSourceLanguage::C => 1u32,
      DWARFSourceLanguage::Ada83 => 2u32,
      DWARFSourceLanguage::CPlusPlus => 3u32,
      DWARFSourceLanguage::Cobol74 => 4u32,
      DWARFSourceLanguage::Cobol85 => 5u32,
      DWARFSourceLanguage::Fortran77 => 6u32,
      DWARFSourceLanguage::Fortran90 => 7u32,
      DWARFSourceLanguage::Pascal83 => 8u32,
      DWARFSourceLanguage::Modula2 => 9u32,
      DWARFSourceLanguage::Java => 10u32,
      DWARFSourceLanguage::C99 => 11u32,
      DWARFSourceLanguage::Ada95 => 12u32,
      DWARFSourceLanguage::Fortran95 => 13u32,
      DWARFSourceLanguage::PLI => 14u32,
      DWARFSourceLanguage::ObjC => 15u32,
      DWARFSourceLanguage::ObjCPlusPlus => 16u32,
      DWARFSourceLanguage::UPC => 17u32,
      DWARFSourceLanguage::D => 18u32,
      DWARFSourceLanguage::Python => 19u32,
      DWARFSourceLanguage::OpenCL => 20u32,
      DWARFSourceLanguage::Go => 21u32,
      DWARFSourceLanguage::Modula3 => 22u32,
      DWARFSourceLanguage::Haskell => 23u32,
      DWARFSourceLanguage::CPlusPlus03 => 24u32,
      DWARFSourceLanguage::CPlusPlus11 => 25u32,
      DWARFSourceLanguage::OCaml => 26u32,
      DWARFSourceLanguage::Rust => 27u32,
      DWARFSourceLanguage::C11 => 28u32,
      DWARFSourceLanguage::Swift => 29u32,
      DWARFSourceLanguage::Julia => 30u32,
      DWARFSourceLanguage::Dylan => 31u32,
      DWARFSourceLanguage::CPlusPlus14 => 32u32,
      DWARFSourceLanguage::Fortran03 => 33u32,
      DWARFSourceLanguage::Fortran08 => 34u32,
      DWARFSourceLanguage::RenderScript => 35u32,
      DWARFSourceLanguage::BLISS => 36u32,
      DWARFSourceLanguage::Kotlin => 37u32,
      DWARFSourceLanguage::Zig => 38u32,
      DWARFSourceLanguage::Crystal => 39u32,
      DWARFSourceLanguage::CPlusPlus17 => 40u32,
      DWARFSourceLanguage::CPlusPlus20 => 41u32,
      DWARFSourceLanguage::C17 => 42u32,
      DWARFSourceLanguage::Fortran18 => 43u32,
      DWARFSourceLanguage::Ada2005 => 44u32,
      DWARFSourceLanguage::Ada2012 => 45u32,
      DWARFSourceLanguage::HIP => 46u32,
      DWARFSourceLanguage::Assembly => 47u32,
      DWARFSourceLanguage::CSharp => 48u32,
      DWARFSourceLanguage::Mojo => 49u32,
      DWARFSourceLanguage::GLSL => 50u32,
      DWARFSourceLanguage::GLSLES => 51u32,
      DWARFSourceLanguage::HLSL => 52u32,
      DWARFSourceLanguage::OpenCLCPP => 53u32,
      DWARFSourceLanguage::CPPForOpenCL => 54u32,
      DWARFSourceLanguage::SYCL => 55u32,
      DWARFSourceLanguage::Ruby => 56u32,
      DWARFSourceLanguage::Move => 57u32,
      DWARFSourceLanguage::Hylo => 58u32,
      DWARFSourceLanguage::Metal => 59u32,
      DWARFSourceLanguage::MipsAssembler => 60u32,
      DWARFSourceLanguage::GoogleRenderScript => 61u32,
      DWARFSourceLanguage::BorlandDelphi => 62u32,
      DWARFSourceLanguage::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *DWARFSourceLanguage) -> *str {
    match *self {
      DWARFSourceLanguage::C89 => "C89",
      DWARFSourceLanguage::C => "C",
      DWARFSourceLanguage::Ada83 => "Ada83",
      DWARFSourceLanguage::CPlusPlus => "CPlusPlus",
      DWARFSourceLanguage::Cobol74 => "Cobol74",
      DWARFSourceLanguage::Cobol85 => "Cobol85",
      DWARFSourceLanguage::Fortran77 => "Fortran77",
      DWARFSourceLanguage::Fortran90 => "Fortran90",
      DWARFSourceLanguage::Pascal83 => "Pascal83",
      DWARFSourceLanguage::Modula2 => "Modula2",
      DWARFSourceLanguage::Java => "Java",
      DWARFSourceLanguage::C99 => "C99",
      DWARFSourceLanguage::Ada95 => "Ada95",
      DWARFSourceLanguage::Fortran95 => "Fortran95",
      DWARFSourceLanguage::PLI => "PLI",
      DWARFSourceLanguage::ObjC => "ObjC",
      DWARFSourceLanguage::ObjCPlusPlus => "ObjCPlusPlus",
      DWARFSourceLanguage::UPC => "UPC",
      DWARFSourceLanguage::D => "D",
      DWARFSourceLanguage::Python => "Python",
      DWARFSourceLanguage::OpenCL => "OpenCL",
      DWARFSourceLanguage::Go => "Go",
      DWARFSourceLanguage::Modula3 => "Modula3",
      DWARFSourceLanguage::Haskell => "Haskell",
      DWARFSourceLanguage::CPlusPlus03 => "CPlusPlus03",
      DWARFSourceLanguage::CPlusPlus11 => "CPlusPlus11",
      DWARFSourceLanguage::OCaml => "OCaml",
      DWARFSourceLanguage::Rust => "Rust",
      DWARFSourceLanguage::C11 => "C11",
      DWARFSourceLanguage::Swift => "Swift",
      DWARFSourceLanguage::Julia => "Julia",
      DWARFSourceLanguage::Dylan => "Dylan",
      DWARFSourceLanguage::CPlusPlus14 => "CPlusPlus14",
      DWARFSourceLanguage::Fortran03 => "Fortran03",
      DWARFSourceLanguage::Fortran08 => "Fortran08",
      DWARFSourceLanguage::RenderScript => "RenderScript",
      DWARFSourceLanguage::BLISS => "BLISS",
      DWARFSourceLanguage::Kotlin => "Kotlin",
      DWARFSourceLanguage::Zig => "Zig",
      DWARFSourceLanguage::Crystal => "Crystal",
      DWARFSourceLanguage::CPlusPlus17 => "CPlusPlus17",
      DWARFSourceLanguage::CPlusPlus20 => "CPlusPlus20",
      DWARFSourceLanguage::C17 => "C17",
      DWARFSourceLanguage::Fortran18 => "Fortran18",
      DWARFSourceLanguage::Ada2005 => "Ada2005",
      DWARFSourceLanguage::Ada2012 => "Ada2012",
      DWARFSourceLanguage::HIP => "HIP",
      DWARFSourceLanguage::Assembly => "Assembly",
      DWARFSourceLanguage::CSharp => "CSharp",
      DWARFSourceLanguage::Mojo => "Mojo",
      DWARFSourceLanguage::GLSL => "GLSL",
      DWARFSourceLanguage::GLSLES => "GLSLES",
      DWARFSourceLanguage::HLSL => "HLSL",
      DWARFSourceLanguage::OpenCLCPP => "OpenCLCPP",
      DWARFSourceLanguage::CPPForOpenCL => "CPPForOpenCL",
      DWARFSourceLanguage::SYCL => "SYCL",
      DWARFSourceLanguage::Ruby => "Ruby",
      DWARFSourceLanguage::Move => "Move",
      DWARFSourceLanguage::Hylo => "Hylo",
      DWARFSourceLanguage::Metal => "Metal",
      DWARFSourceLanguage::MipsAssembler => "MipsAssembler",
      DWARFSourceLanguage::GoogleRenderScript => "GoogleRenderScript",
      DWARFSourceLanguage::BorlandDelphi => "BorlandDelphi",
      DWARFSourceLanguage::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM source language code, preserving unknown codes.
  internal func from_code(code: u32) -> DWARFSourceLanguage {
    match code {
      0u32 => DWARFSourceLanguage::C89,
      1u32 => DWARFSourceLanguage::C,
      2u32 => DWARFSourceLanguage::Ada83,
      3u32 => DWARFSourceLanguage::CPlusPlus,
      4u32 => DWARFSourceLanguage::Cobol74,
      5u32 => DWARFSourceLanguage::Cobol85,
      6u32 => DWARFSourceLanguage::Fortran77,
      7u32 => DWARFSourceLanguage::Fortran90,
      8u32 => DWARFSourceLanguage::Pascal83,
      9u32 => DWARFSourceLanguage::Modula2,
      10u32 => DWARFSourceLanguage::Java,
      11u32 => DWARFSourceLanguage::C99,
      12u32 => DWARFSourceLanguage::Ada95,
      13u32 => DWARFSourceLanguage::Fortran95,
      14u32 => DWARFSourceLanguage::PLI,
      15u32 => DWARFSourceLanguage::ObjC,
      16u32 => DWARFSourceLanguage::ObjCPlusPlus,
      17u32 => DWARFSourceLanguage::UPC,
      18u32 => DWARFSourceLanguage::D,
      19u32 => DWARFSourceLanguage::Python,
      20u32 => DWARFSourceLanguage::OpenCL,
      21u32 => DWARFSourceLanguage::Go,
      22u32 => DWARFSourceLanguage::Modula3,
      23u32 => DWARFSourceLanguage::Haskell,
      24u32 => DWARFSourceLanguage::CPlusPlus03,
      25u32 => DWARFSourceLanguage::CPlusPlus11,
      26u32 => DWARFSourceLanguage::OCaml,
      27u32 => DWARFSourceLanguage::Rust,
      28u32 => DWARFSourceLanguage::C11,
      29u32 => DWARFSourceLanguage::Swift,
      30u32 => DWARFSourceLanguage::Julia,
      31u32 => DWARFSourceLanguage::Dylan,
      32u32 => DWARFSourceLanguage::CPlusPlus14,
      33u32 => DWARFSourceLanguage::Fortran03,
      34u32 => DWARFSourceLanguage::Fortran08,
      35u32 => DWARFSourceLanguage::RenderScript,
      36u32 => DWARFSourceLanguage::BLISS,
      37u32 => DWARFSourceLanguage::Kotlin,
      38u32 => DWARFSourceLanguage::Zig,
      39u32 => DWARFSourceLanguage::Crystal,
      40u32 => DWARFSourceLanguage::CPlusPlus17,
      41u32 => DWARFSourceLanguage::CPlusPlus20,
      42u32 => DWARFSourceLanguage::C17,
      43u32 => DWARFSourceLanguage::Fortran18,
      44u32 => DWARFSourceLanguage::Ada2005,
      45u32 => DWARFSourceLanguage::Ada2012,
      46u32 => DWARFSourceLanguage::HIP,
      47u32 => DWARFSourceLanguage::Assembly,
      48u32 => DWARFSourceLanguage::CSharp,
      49u32 => DWARFSourceLanguage::Mojo,
      50u32 => DWARFSourceLanguage::GLSL,
      51u32 => DWARFSourceLanguage::GLSLES,
      52u32 => DWARFSourceLanguage::HLSL,
      53u32 => DWARFSourceLanguage::OpenCLCPP,
      54u32 => DWARFSourceLanguage::CPPForOpenCL,
      55u32 => DWARFSourceLanguage::SYCL,
      56u32 => DWARFSourceLanguage::Ruby,
      57u32 => DWARFSourceLanguage::Move,
      58u32 => DWARFSourceLanguage::Hylo,
      59u32 => DWARFSourceLanguage::Metal,
      60u32 => DWARFSourceLanguage::MipsAssembler,
      61u32 => DWARFSourceLanguage::GoogleRenderScript,
      62u32 => DWARFSourceLanguage::BorlandDelphi,
      other => DWARFSourceLanguage::Unknown(other),
    }
  }

  /// Requires a known language code for compile-unit construction.
  internal func to_llvm_code(self: *DWARFSourceLanguage) -> Result<u32, Error> {
    match *self {
      DWARFSourceLanguage::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "DWARF source language code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }

  /// Parses an LLVM IR source-language spelling such as `DW_LANG_Rust`.
  internal func from_ir_name(name: *str) -> Result<DWARFSourceLanguage, Error> {
    if name == "DW_LANG_C89" {
      return Result::Ok(DWARFSourceLanguage::C89);
    } else if name == "DW_LANG_C" {
      return Result::Ok(DWARFSourceLanguage::C);
    } else if name == "DW_LANG_Ada83" {
      return Result::Ok(DWARFSourceLanguage::Ada83);
    } else if name == "DW_LANG_C_plus_plus" {
      return Result::Ok(DWARFSourceLanguage::CPlusPlus);
    } else if name == "DW_LANG_Cobol74" {
      return Result::Ok(DWARFSourceLanguage::Cobol74);
    } else if name == "DW_LANG_Cobol85" {
      return Result::Ok(DWARFSourceLanguage::Cobol85);
    } else if name == "DW_LANG_Fortran77" {
      return Result::Ok(DWARFSourceLanguage::Fortran77);
    } else if name == "DW_LANG_Fortran90" {
      return Result::Ok(DWARFSourceLanguage::Fortran90);
    } else if name == "DW_LANG_Pascal83" {
      return Result::Ok(DWARFSourceLanguage::Pascal83);
    } else if name == "DW_LANG_Modula2" {
      return Result::Ok(DWARFSourceLanguage::Modula2);
    } else if name == "DW_LANG_Java" {
      return Result::Ok(DWARFSourceLanguage::Java);
    } else if name == "DW_LANG_C99" {
      return Result::Ok(DWARFSourceLanguage::C99);
    } else if name == "DW_LANG_Ada95" {
      return Result::Ok(DWARFSourceLanguage::Ada95);
    } else if name == "DW_LANG_Fortran95" {
      return Result::Ok(DWARFSourceLanguage::Fortran95);
    } else if name == "DW_LANG_PLI" {
      return Result::Ok(DWARFSourceLanguage::PLI);
    } else if name == "DW_LANG_ObjC" {
      return Result::Ok(DWARFSourceLanguage::ObjC);
    } else if name == "DW_LANG_ObjC_plus_plus" {
      return Result::Ok(DWARFSourceLanguage::ObjCPlusPlus);
    } else if name == "DW_LANG_UPC" {
      return Result::Ok(DWARFSourceLanguage::UPC);
    } else if name == "DW_LANG_D" {
      return Result::Ok(DWARFSourceLanguage::D);
    } else if name == "DW_LANG_Python" {
      return Result::Ok(DWARFSourceLanguage::Python);
    } else if name == "DW_LANG_OpenCL" {
      return Result::Ok(DWARFSourceLanguage::OpenCL);
    } else if name == "DW_LANG_Go" {
      return Result::Ok(DWARFSourceLanguage::Go);
    } else if name == "DW_LANG_Modula3" {
      return Result::Ok(DWARFSourceLanguage::Modula3);
    } else if name == "DW_LANG_Haskell" {
      return Result::Ok(DWARFSourceLanguage::Haskell);
    } else if name == "DW_LANG_C_plus_plus_03" {
      return Result::Ok(DWARFSourceLanguage::CPlusPlus03);
    } else if name == "DW_LANG_C_plus_plus_11" {
      return Result::Ok(DWARFSourceLanguage::CPlusPlus11);
    } else if name == "DW_LANG_OCaml" {
      return Result::Ok(DWARFSourceLanguage::OCaml);
    } else if name == "DW_LANG_Rust" {
      return Result::Ok(DWARFSourceLanguage::Rust);
    } else if name == "DW_LANG_C11" {
      return Result::Ok(DWARFSourceLanguage::C11);
    } else if name == "DW_LANG_Swift" {
      return Result::Ok(DWARFSourceLanguage::Swift);
    } else if name == "DW_LANG_Julia" {
      return Result::Ok(DWARFSourceLanguage::Julia);
    } else if name == "DW_LANG_Dylan" {
      return Result::Ok(DWARFSourceLanguage::Dylan);
    } else if name == "DW_LANG_C_plus_plus_14" {
      return Result::Ok(DWARFSourceLanguage::CPlusPlus14);
    } else if name == "DW_LANG_Fortran03" {
      return Result::Ok(DWARFSourceLanguage::Fortran03);
    } else if name == "DW_LANG_Fortran08" {
      return Result::Ok(DWARFSourceLanguage::Fortran08);
    } else if name == "DW_LANG_RenderScript" {
      return Result::Ok(DWARFSourceLanguage::RenderScript);
    } else if name == "DW_LANG_BLISS" {
      return Result::Ok(DWARFSourceLanguage::BLISS);
    } else if name == "DW_LANG_Kotlin" {
      return Result::Ok(DWARFSourceLanguage::Kotlin);
    } else if name == "DW_LANG_Zig" {
      return Result::Ok(DWARFSourceLanguage::Zig);
    } else if name == "DW_LANG_Crystal" {
      return Result::Ok(DWARFSourceLanguage::Crystal);
    } else if name == "DW_LANG_C_plus_plus_17" {
      return Result::Ok(DWARFSourceLanguage::CPlusPlus17);
    } else if name == "DW_LANG_C_plus_plus_20" {
      return Result::Ok(DWARFSourceLanguage::CPlusPlus20);
    } else if name == "DW_LANG_C17" {
      return Result::Ok(DWARFSourceLanguage::C17);
    } else if name == "DW_LANG_Fortran18" {
      return Result::Ok(DWARFSourceLanguage::Fortran18);
    } else if name == "DW_LANG_Ada2005" {
      return Result::Ok(DWARFSourceLanguage::Ada2005);
    } else if name == "DW_LANG_Ada2012" {
      return Result::Ok(DWARFSourceLanguage::Ada2012);
    } else if name == "DW_LANG_HIP" {
      return Result::Ok(DWARFSourceLanguage::HIP);
    } else if name == "DW_LANG_Assembly" {
      return Result::Ok(DWARFSourceLanguage::Assembly);
    } else if name == "DW_LANG_C_sharp" {
      return Result::Ok(DWARFSourceLanguage::CSharp);
    } else if name == "DW_LANG_Mojo" {
      return Result::Ok(DWARFSourceLanguage::Mojo);
    } else if name == "DW_LANG_GLSL" {
      return Result::Ok(DWARFSourceLanguage::GLSL);
    } else if name == "DW_LANG_GLSL_ES" {
      return Result::Ok(DWARFSourceLanguage::GLSLES);
    } else if name == "DW_LANG_HLSL" {
      return Result::Ok(DWARFSourceLanguage::HLSL);
    } else if name == "DW_LANG_OpenCL_CPP" {
      return Result::Ok(DWARFSourceLanguage::OpenCLCPP);
    } else if name == "DW_LANG_CPP_for_OpenCL" {
      return Result::Ok(DWARFSourceLanguage::CPPForOpenCL);
    } else if name == "DW_LANG_SYCL" {
      return Result::Ok(DWARFSourceLanguage::SYCL);
    } else if name == "DW_LANG_Ruby" {
      return Result::Ok(DWARFSourceLanguage::Ruby);
    } else if name == "DW_LANG_Move" {
      return Result::Ok(DWARFSourceLanguage::Move);
    } else if name == "DW_LANG_Hylo" {
      return Result::Ok(DWARFSourceLanguage::Hylo);
    } else if name == "DW_LANG_Metal" {
      return Result::Ok(DWARFSourceLanguage::Metal);
    } else if name == "DW_LANG_Mips_Assembler" {
      return Result::Ok(DWARFSourceLanguage::MipsAssembler);
    } else if name == "DW_LANG_GOOGLE_RenderScript" {
      return Result::Ok(DWARFSourceLanguage::GoogleRenderScript);
    } else if name == "DW_LANG_BORLAND_Delphi" {
      return Result::Ok(DWARFSourceLanguage::BorlandDelphi);
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unsupported DWARF source language name",
    ))
  }
}
