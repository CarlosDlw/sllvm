//! Internal cast constant-expression constructors and bit-width helpers.
//!
//! The C API does not check cast preconditions. Each wrapper verifies both
//! types, vector shapes, address spaces, and bit widths first so invalid
//! constant expressions cannot be built.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func scalar_nonpointer_bits(ty: LLVMTypeRef) -> Result<u64, Error> {
  let kind = type_kind(ty);
  if kind == KIND_INTEGER {
    let width = match raw_integer_bit_width(ty) {
      Result::Ok(bits) => bits,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    return Result::Ok(width as u64);
  }
  if kind == KIND_BYTE {
    let width = match raw_byte_bit_width(ty) {
      Result::Ok(bits) => bits,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    return Result::Ok(width as u64);
  }
  if kind == KIND_HALF || kind == KIND_BFLOAT {
    return Result::Ok(16u64);
  }
  if kind == KIND_FLOAT {
    return Result::Ok(32u64);
  }
  if kind == KIND_DOUBLE {
    return Result::Ok(64u64);
  }
  if kind == KIND_X86_FP80 {
    return Result::Ok(80u64);
  }
  if kind == KIND_FP128 || kind == KIND_PPC_FP128 {
    return Result::Ok(128u64);
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "bitcast requires non-aggregate first-class types",
  ))
}

func type_bits_and_scalable(ty: LLVMTypeRef) -> Result<(u64, bool), Error> {
  if type_is_vector(ty) {
    let element = vector_element_type(ty);
    let element_bits = match scalar_nonpointer_bits(element) {
      Result::Ok(bits) => bits,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = vector_count(ty) as u64;
    let total = element_bits * count;
    let scalable = type_is_scalable_vector_type(ty);
    return Result::Ok((total, scalable));
  }
  let bits = match scalar_nonpointer_bits(ty) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok((bits, false))
}

func pointer_address_space_of(ty: LLVMTypeRef) -> Result<u32, Error> {
  let pointer = if type_is_vector(ty) {
    vector_element_type(ty)
  } else {
    ty
  };
  raw_pointer_address_space(pointer)
}

func integer_or_vector_element_width(ty: LLVMTypeRef) -> Result<u32, Error> {
  let element = if type_is_vector(ty) {
    vector_element_type(ty)
  } else {
    ty
  };
  raw_integer_bit_width(element)
}

func validate_trunc_types(
  context: LLVMContextRef,
  source_type: LLVMTypeRef,
  destination_type: LLVMTypeRef,
) -> Result<(), Error> {
  match require_type_context(source_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_type_context(destination_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_integer_or_integer_vector(source_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "trunc source must be an integer or integer-vector type",
    ));
  }
  if !type_is_integer_or_integer_vector(destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "trunc destination must be an integer or integer-vector type",
    ));
  }
  if !vector_shapes_match(source_type, destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "trunc types must have the same vector shape",
    ));
  }
  let source_width = match integer_or_vector_element_width(source_type) {
    Result::Ok(width) => width,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let destination_width = match integer_or_vector_element_width(destination_type) {
    Result::Ok(width) => width,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if destination_width >= source_width {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "trunc destination width must be smaller than source width",
    ));
  }
  Result::Ok(())
}

func validate_bitcast_types(
  context: LLVMContextRef,
  source_type: LLVMTypeRef,
  destination_type: LLVMTypeRef,
) -> Result<(), Error> {
  match require_type_context(source_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_type_context(destination_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let source_pointer = type_is_pointer_or_pointer_vector(source_type);
  let destination_pointer = type_is_pointer_or_pointer_vector(destination_type);
  if source_pointer || destination_pointer {
    if !(source_pointer && destination_pointer) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bitcast cannot mix pointer and non-pointer types",
      ));
    }
    if !vector_shapes_match(source_type, destination_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bitcast pointer types must have the same vector shape",
      ));
    }
    let source_space = match pointer_address_space_of(source_type) {
      Result::Ok(space) => space,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_space = match pointer_address_space_of(destination_type) {
      Result::Ok(space) => space,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_space != destination_space {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bitcast requires pointer types in the same address space",
      ));
    }
    return Result::Ok(());
  }
  let source_bits = match type_bits_and_scalable(source_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let destination_bits = match type_bits_and_scalable(destination_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if source_bits.1 != destination_bits.1 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "bitcast cannot mix scalable vectors with fixed-size types",
    ));
  }
  if source_bits.0 != destination_bits.0 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "bitcast requires source and destination types of the same bit width",
    ));
  }
  Result::Ok(())
}

func cast_result(raw: LLVMValueRef) -> Result<LLVMValueRef, Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a trunc constant expression with validated types.
internal func raw_const_trunc(
  context: LLVMContextRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  let source_type = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_trunc_types(context, source_type, destination_type) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Source and destination are validated integer types of matching shape.
  cast_result(unsafe { LLVMConstTrunc(value, destination_type) })
}

/// Creates a pointer-to-integer constant expression.
internal func raw_const_ptr_to_int(
  context: LLVMContextRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  let source_type = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_type_context(destination_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_pointer_or_pointer_vector(source_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ptrtoint source must be a pointer or pointer vector",
    ));
  }
  if !type_is_integer_or_integer_vector(destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ptrtoint destination must be an integer or integer-vector type",
    ));
  }
  if !vector_shapes_match(source_type, destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ptrtoint types must have the same vector shape",
    ));
  }
  // Source and destination types match ptrtoint preconditions.
  cast_result(unsafe { LLVMConstPtrToInt(value, destination_type) })
}

/// Creates an integer-to-pointer constant expression.
internal func raw_const_int_to_ptr(
  context: LLVMContextRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  let source_type = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_type_context(destination_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_integer_or_integer_vector(source_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "inttoptr source must be an integer or integer-vector type",
    ));
  }
  if !type_is_pointer_or_pointer_vector(destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "inttoptr destination must be a pointer or pointer vector",
    ));
  }
  if !vector_shapes_match(source_type, destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "inttoptr types must have the same vector shape",
    ));
  }
  // Source and destination types match inttoptr preconditions.
  cast_result(unsafe { LLVMConstIntToPtr(value, destination_type) })
}

/// Creates a bitcast constant expression with validated bit widths.
internal func raw_const_bit_cast(
  context: LLVMContextRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  let source_type = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_bitcast_types(context, source_type, destination_type) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Source and destination types are bitcast-compatible.
  cast_result(unsafe { LLVMConstBitCast(value, destination_type) })
}

/// Creates an address-space cast constant expression.
internal func raw_const_addr_space_cast(
  context: LLVMContextRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  let source_type = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_type_context(destination_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_pointer_or_pointer_vector(source_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "addrspacecast source must be a pointer or pointer vector",
    ));
  }
  if !type_is_pointer_or_pointer_vector(destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "addrspacecast destination must be a pointer or pointer vector",
    ));
  }
  if !vector_shapes_match(source_type, destination_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "addrspacecast types must have the same vector shape",
    ));
  }
  let source_space = match pointer_address_space_of(source_type) {
    Result::Ok(space) => space,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let destination_space = match pointer_address_space_of(destination_type) {
    Result::Ok(space) => space,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if source_space == destination_space {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "addrspacecast requires different address spaces",
    ));
  }
  // Source and destination are pointer types with different address spaces.
  cast_result(unsafe { LLVMConstAddrSpaceCast(value, destination_type) })
}

/// Creates a trunc or bitcast expression chosen from validated types.
internal func raw_const_trunc_or_bit_cast(
  context: LLVMContextRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  let source_type = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_type_context(destination_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let both_integer = type_is_integer_or_integer_vector(source_type)
    && type_is_integer_or_integer_vector(destination_type)
    && vector_shapes_match(source_type, destination_type);
  let mut use_trunc = false;
  if both_integer {
    let source_width = match integer_or_vector_element_width(source_type) {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_width = match integer_or_vector_element_width(destination_type) {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if destination_width < source_width {
      match validate_trunc_types(context, source_type, destination_type) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      use_trunc = true;
    }
  }
  if !use_trunc {
    match validate_bitcast_types(context, source_type, destination_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  // The chosen trunc or bitcast operation has validated operands.
  cast_result(unsafe {
    LLVMConstTruncOrBitCast(value, destination_type)
  })
}

/// Creates a pointer cast expression for pointers or pointer-to-integer casts.
internal func raw_const_pointer_cast(
  context: LLVMContextRef,
  value: LLVMValueRef,
  destination_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  let source_type = match require_constant_in_context(value, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_type_context(destination_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_pointer_or_pointer_vector(source_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "pointer cast source must be a pointer or pointer vector",
    ));
  }
  if type_is_pointer_or_pointer_vector(destination_type) {
    if !vector_shapes_match(source_type, destination_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "pointer cast types must have the same vector shape",
      ));
    }
  } else if type_is_integer_or_integer_vector(destination_type) {
    if !vector_shapes_match(source_type, destination_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "pointer cast types must have the same vector shape",
      ));
    }
  } else {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "pointer cast destination must be a pointer, pointer vector, integer, or integer vector",
    ));
  }
  // Source and destination match pointer-cast preconditions.
  cast_result(unsafe { LLVMConstPointerCast(value, destination_type) })
}
