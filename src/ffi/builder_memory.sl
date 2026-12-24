//! Internal memory and GEP builder wrappers.
//!
//! Public builder methods validate insertion positions, operand ownership,
//! types, indices, and options before these wrappers run. Raw wrappers still
//! reject null handles, count overflows, and invalid C names.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::ffi::CString;

func ensure_memory_name(name: *str) -> Result<CString, Error> {
  to_c_string(name)
}

func ensure_gep_count(count: usize) -> Result<c_uint, Error> {
  if count > 4_294_967_295usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many GEP indices",
    ));
  }
  Result::Ok(count as c_uint)
}

/// Builds a stack allocation of `ty`.
internal func raw_build_alloca(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and `ty` belongs to its live context.
  ensure_built_value(unsafe {
    LLVMBuildAlloca(builder, ty, c_name.as_c_char_ptr())
  })
}

/// Builds a dynamically sized stack allocation of `ty`.
internal func raw_build_array_alloca(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  count: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() || count.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `ty` is in its context, and `count` is an
  // integer in the builder's module.
  ensure_built_value(unsafe {
    LLVMBuildArrayAlloca(builder, ty, count, c_name.as_c_char_ptr())
  })
}

/// Builds a heap allocation call for `ty`.
internal func raw_build_malloc(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and `ty` belongs to its live context.
  ensure_built_value(unsafe {
    LLVMBuildMalloc(builder, ty, c_name.as_c_char_ptr())
  })
}

/// Builds a dynamic heap allocation call for `ty`.
internal func raw_build_array_malloc(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  count: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() || count.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `ty` is in its context, and `count` is an
  // integer in the builder's module.
  ensure_built_value(unsafe {
    LLVMBuildArrayMalloc(builder, ty, count, c_name.as_c_char_ptr())
  })
}

/// Builds a deallocation call for `pointer`.
internal func raw_build_free(
  builder: LLVMBuilderRef,
  pointer: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned and `pointer` is a pointer value in its module.
  ensure_built_value(unsafe { LLVMBuildFree(builder, pointer) })
}

/// Builds a memory load of `ty` from `pointer`.
internal func raw_build_load2(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  pointer: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() || pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `ty` is in its context, and `pointer` is a
  // pointer value in the builder's module.
  ensure_built_value(unsafe {
    LLVMBuildLoad2(builder, ty, pointer, c_name.as_c_char_ptr())
  })
}

/// Builds a memory store of `value` into `pointer`.
internal func raw_build_store(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  pointer: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || value.is_null() || pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned, `value` is a value in its module, and
  // `pointer` is a pointer in the same module.
  ensure_built_value(unsafe { LLVMBuildStore(builder, value, pointer) })
}

/// Builds a GEP with explicit no-wrap flags.
internal func raw_build_gep_with_flags(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  pointer: LLVMValueRef,
  indices: *raw mut LLVMValueRef,
  count: usize,
  name: *str,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() || pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if (flags & 0xFFFF_FFF8u32) != 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown GEP no-wrap flag",
    ));
  }
  let c_count = match ensure_gep_count(count) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if count != 0usize && indices.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "GEP index array is null",
    ));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw_indices: *raw mut LLVMValueRef = if count == 0usize {
    0usize as *raw mut LLVMValueRef
  } else {
    indices
  };
  // The builder is positioned, the source type and pointer belong to its
  // module, and the index walk was validated by the public layer.
  ensure_built_value(unsafe {
    LLVMBuildGEPWithNoWrapFlags(
      builder,
      ty,
      pointer,
      raw_indices,
      c_count,
      c_name.as_c_char_ptr(),
      flags as LLVMGEPNoWrapFlags,
    )
  })
}

/// Builds an in-bounds GEP.
internal func raw_build_in_bounds_gep2(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  pointer: LLVMValueRef,
  indices: *raw mut LLVMValueRef,
  count: usize,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() || pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_count = match ensure_gep_count(count) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if count != 0usize && indices.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "GEP index array is null",
    ));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw_indices: *raw mut LLVMValueRef = if count == 0usize {
    0usize as *raw mut LLVMValueRef
  } else {
    indices
  };
  // The builder is positioned, the source type and pointer belong to its
  // module, and the index walk was validated by the public layer.
  ensure_built_value(unsafe {
    LLVMBuildInBoundsGEP2(
      builder,
      ty,
      pointer,
      raw_indices,
      c_count,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds a struct GEP.
internal func raw_build_struct_gep2(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  pointer: LLVMValueRef,
  index: u32,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() || pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `ty` is a struct type with `index` in range,
  // and `pointer` belongs to the builder's module.
  ensure_built_value(unsafe {
    LLVMBuildStructGEP2(builder, ty, pointer, index as c_uint, c_name.as_c_char_ptr())
  })
}

/// Builds a module-level global string and returns the global handle.
internal func raw_build_global_string(
  builder: LLVMBuilderRef,
  text: *str,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_text = match to_c_string(text) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_name = match ensure_memory_name(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is live with a live module and both C strings stay alive for
  // the call.
  ensure_built_value(unsafe {
    LLVMBuildGlobalString(builder, c_text.as_c_char_ptr(), c_name.as_c_char_ptr())
  })
}

/// Builds a `memset` intrinsic call.
internal func raw_build_memset(
  builder: LLVMBuilderRef,
  pointer: LLVMValueRef,
  value: LLVMValueRef,
  length: LLVMValueRef,
  alignment: u32,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || pointer.is_null()
    || value.is_null()
    || length.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned and all operands and alignment were validated.
  ensure_built_value(unsafe {
    LLVMBuildMemSet(
      builder,
      pointer,
      value,
      length,
      alignment as c_uint,
    )
  })
}

/// Builds a `memcpy` intrinsic call.
internal func raw_build_memcpy(
  builder: LLVMBuilderRef,
  destination: LLVMValueRef,
  destination_alignment: u32,
  source: LLVMValueRef,
  source_alignment: u32,
  size: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || destination.is_null() || source.is_null() || size.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned and all operands and alignments were validated.
  ensure_built_value(unsafe {
    LLVMBuildMemCpy(
      builder,
      destination,
      destination_alignment as c_uint,
      source,
      source_alignment as c_uint,
      size,
    )
  })
}

/// Builds a `memmove` intrinsic call.
internal func raw_build_memmove(
  builder: LLVMBuilderRef,
  destination: LLVMValueRef,
  destination_alignment: u32,
  source: LLVMValueRef,
  source_alignment: u32,
  size: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || destination.is_null() || source.is_null() || size.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned and all operands and alignments were validated.
  ensure_built_value(unsafe {
    LLVMBuildMemMove(
      builder,
      destination,
      destination_alignment as c_uint,
      source,
      source_alignment as c_uint,
      size,
    )
  })
}

/// Sets the volatile flag on a memory instruction.
internal func raw_set_memory_volatile(
  instruction: LLVMValueRef,
  is_volatile: bool,
) -> Result<(), Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let flag: LLVMBool = if is_volatile { 1 } else { 0 };
  // The instruction is live and the public layer validated its opcode.
  unsafe { LLVMSetVolatile(instruction, flag); }
  Result::Ok(())
}

/// Sets the atomic ordering on a load or store instruction.
internal func raw_set_memory_ordering(
  instruction: LLVMValueRef,
  ordering: u32,
) -> Result<(), Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The instruction is live and the public layer validated the ordering.
  unsafe {
    LLVMSetOrdering(instruction, ordering as LLVMAtomicOrdering);
  }
  Result::Ok(())
}

/// Sets the alignment of an instruction in bytes.
internal func raw_set_instruction_alignment(
  instruction: LLVMValueRef,
  bytes: u32,
) -> Result<(), Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The instruction is live and the public layer validated the alignment.
  unsafe { LLVMSetAlignment(instruction, bytes as c_uint); }
  Result::Ok(())
}

/// Sets the atomic synchronization scope ID of an atomic instruction.
internal func raw_set_atomic_sync_scope(
  instruction: LLVMValueRef,
  scope: u32,
) -> Result<(), Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The instruction is live and is an atomic instruction.
  unsafe { LLVMSetAtomicSyncScopeID(instruction, scope as c_uint); }
  Result::Ok(())
}

/// Returns the volatile flag of a memory instruction.
internal func raw_get_memory_volatile(
  instruction: LLVMValueRef,
) -> Result<bool, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let flag = unsafe { LLVMGetVolatile(instruction) };
  Result::Ok(flag != 0)
}

/// Returns the alignment of an instruction in bytes.
internal func raw_get_instruction_alignment(
  instruction: LLVMValueRef,
) -> Result<u32, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let bytes = unsafe { LLVMGetAlignment(instruction) as u32 };
  Result::Ok(bytes)
}

/// Returns the allocated type of an alloca instruction.
internal func raw_get_allocated_type(
  instruction: LLVMValueRef,
) -> Result<LLVMTypeRef, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let ty = unsafe { LLVMGetAllocatedType(instruction) };
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(ty)
}

/// Returns whether a GEP instruction is inbounds.
internal func raw_gep_is_in_bounds(
  instruction: LLVMValueRef,
) -> Result<bool, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let flag = unsafe { LLVMIsInBounds(instruction) };
  Result::Ok(flag != 0)
}

/// Returns the no-wrap flags of a GEP instruction.
internal func raw_gep_no_wrap_flags(
  instruction: LLVMValueRef,
) -> Result<u32, Error> {
  if instruction.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let flags = unsafe { LLVMGEPGetNoWrapFlags(instruction) as u32 };
  Result::Ok(flags)
}
