//! Internal cast and freeze builder wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

const CAST_TRUNC: u32 = 0u32;
const CAST_ZEXT: u32 = 1u32;
const CAST_SEXT: u32 = 2u32;
const CAST_FPTRUNC: u32 = 3u32;
const CAST_FPEXT: u32 = 4u32;
const CAST_FPTOUI: u32 = 5u32;
const CAST_FPTOSI: u32 = 6u32;
const CAST_UITOFP: u32 = 7u32;
const CAST_SITOFP: u32 = 8u32;
const CAST_PTRTOINT: u32 = 9u32;
const CAST_INTTOPTR: u32 = 10u32;
const CAST_BITCAST: u32 = 11u32;
const CAST_ADDRSPACECAST: u32 = 12u32;

/// Builds a cast instruction with already validated types.
internal func raw_build_cast(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
  kind: u32,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || value.is_null() || destination_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(copy) => copy,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, the value belongs to its module, and the
  // destination type belongs to its context with a compatible kind.
  let built = if kind == CAST_TRUNC {
    unsafe {
      LLVMBuildTrunc(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_ZEXT {
    unsafe {
      LLVMBuildZExt(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_SEXT {
    unsafe {
      LLVMBuildSExt(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_FPTRUNC {
    unsafe {
      LLVMBuildFPTrunc(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_FPEXT {
    unsafe {
      LLVMBuildFPExt(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_FPTOUI {
    unsafe {
      LLVMBuildFPToUI(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_FPTOSI {
    unsafe {
      LLVMBuildFPToSI(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_UITOFP {
    unsafe {
      LLVMBuildUIToFP(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_SITOFP {
    unsafe {
      LLVMBuildSIToFP(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_PTRTOINT {
    unsafe {
      LLVMBuildPtrToInt(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_INTTOPTR {
    unsafe {
      LLVMBuildIntToPtr(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_BITCAST {
    unsafe {
      LLVMBuildBitCast(builder, value, destination_type, c_name.as_c_char_ptr())
    }
  } else if kind == CAST_ADDRSPACECAST {
    unsafe {
      LLVMBuildAddrSpaceCast(
        builder,
        value,
        destination_type,
        c_name.as_c_char_ptr(),
      )
    }
  } else {
    // Invariant: `raw_build_cast` is internal and every caller passes one of
    // the thirteen `CAST_*` constants handled above.
    panic("unknown cast builder operation")
  };
  ensure_built_value(built)
}

/// Builds a trunc instruction.
internal func raw_build_trunc(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_TRUNC)
}

/// Builds a zext instruction.
internal func raw_build_zext(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_ZEXT)
}

/// Builds a sext instruction.
internal func raw_build_sext(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_SEXT)
}

/// Builds an fptrunc instruction.
internal func raw_build_fptrunc(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_FPTRUNC)
}

/// Builds an fpext instruction.
internal func raw_build_fpext(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_FPEXT)
}

/// Builds an fptoui instruction.
internal func raw_build_fptoui(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_FPTOUI)
}

/// Builds an fptosi instruction.
internal func raw_build_fptosi(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_FPTOSI)
}

/// Builds a uitofp instruction.
internal func raw_build_uitofp(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_UITOFP)
}

/// Builds a sitofp instruction.
internal func raw_build_sitofp(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_SITOFP)
}

/// Builds a ptrtoint instruction.
internal func raw_build_ptrtoint(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_PTRTOINT)
}

/// Builds an inttoptr instruction.
internal func raw_build_inttoptr(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_INTTOPTR)
}

/// Builds a bitcast instruction.
internal func raw_build_bitcast(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_BITCAST)
}

/// Builds an addrspacecast instruction.
internal func raw_build_addrspacecast(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  raw_build_cast(builder, value, destination_type, name, CAST_ADDRSPACECAST)
}

/// Builds a freeze instruction.
internal func raw_build_freeze(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(copy) => copy,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and the value is a first-class module value.
  ensure_built_value(unsafe {
    LLVMBuildFreeze(builder, value, c_name.as_c_char_ptr())
  })
}
