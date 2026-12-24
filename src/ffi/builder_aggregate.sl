//! Internal aggregate, vector, selection, and PHI builder wrappers.
//!
//! Public builder methods validate positions, operand types, aggregate
//! indices, vector shapes, and PHI predecessors before these wrappers run.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

/// Builds a PHI node of `ty`.
internal func raw_build_phi(
  builder: LLVMBuilderRef,
  ty: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and `ty` is a live first-class type in its
  // context.
  ensure_built_value(unsafe {
    LLVMBuildPhi(builder, ty, c_name.as_c_char_ptr())
  })
}

/// Adds one incoming value and block pair to a PHI node.
internal func raw_add_phi_incoming(
  phi: LLVMValueRef,
  value: LLVMValueRef,
  block: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if phi.is_null() || value.is_null() || block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut values = match Vec::<LLVMValueRef>::try_with_capacity(1usize) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut blocks = match Vec::<LLVMBasicBlockRef>::try_with_capacity(1usize) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  values.push(value);
  blocks.push(block);
  // The PHI node, incoming value, and predecessor block are live and
  // validated by the public layer.
  unsafe {
    LLVMAddIncoming(
      phi,
      values.as_mut_ptr(),
      blocks.as_mut_ptr(),
      1u32 as c_uint,
    );
  }
  Result::Ok(())
}

/// Returns the number of incoming entries on a PHI node.
internal func raw_phi_incoming_count(phi: LLVMValueRef) -> Result<usize, Error> {
  if phi.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let count = unsafe { LLVMCountIncoming(phi) as usize };
  Result::Ok(count)
}

/// Returns an incoming value of a PHI node.
internal func raw_phi_incoming_value(
  phi: LLVMValueRef,
  index: u32,
) -> Result<LLVMValueRef, Error> {
  if phi.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let value = unsafe { LLVMGetIncomingValue(phi, index as c_uint) };
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(value)
}

/// Returns an incoming predecessor block of a PHI node.
internal func raw_phi_incoming_block(
  phi: LLVMValueRef,
  index: u32,
) -> Result<LLVMBasicBlockRef, Error> {
  if phi.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let block = unsafe { LLVMGetIncomingBlock(phi, index as c_uint) };
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(block)
}

/// Builds a select instruction.
internal func raw_build_select(
  builder: LLVMBuilderRef,
  condition: LLVMValueRef,
  then_value: LLVMValueRef,
  else_value: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || condition.is_null()
    || then_value.is_null()
    || else_value.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and all operands were validated.
  ensure_built_value(unsafe {
    LLVMBuildSelect(
      builder,
      condition,
      then_value,
      else_value,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds a `va_arg` instruction.
internal func raw_build_va_arg(
  builder: LLVMBuilderRef,
  list: LLVMValueRef,
  ty: LLVMTypeRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || list.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `list` is a pointer value, and `ty` is a valid
  // result type in the same context.
  ensure_built_value(unsafe {
    LLVMBuildVAArg(builder, list, ty, c_name.as_c_char_ptr())
  })
}

/// Builds an `extractelement` instruction.
internal func raw_build_extract_element(
  builder: LLVMBuilderRef,
  vector: LLVMValueRef,
  index: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || vector.is_null() || index.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `vector` is a vector value, and `index` is a
  // scalar integer in the same module.
  ensure_built_value(unsafe {
    LLVMBuildExtractElement(builder, vector, index, c_name.as_c_char_ptr())
  })
}

/// Builds an `insertelement` instruction.
internal func raw_build_insert_element(
  builder: LLVMBuilderRef,
  vector: LLVMValueRef,
  element: LLVMValueRef,
  index: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || vector.is_null()
    || element.is_null()
    || index.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned; the vector, matching element, and scalar
  // integer index were validated.
  ensure_built_value(unsafe {
    LLVMBuildInsertElement(
      builder,
      vector,
      element,
      index,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds a `shufflevector` instruction.
internal func raw_build_shuffle_vector(
  builder: LLVMBuilderRef,
  vector_a: LLVMValueRef,
  vector_b: LLVMValueRef,
  mask: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || vector_a.is_null()
    || vector_b.is_null()
    || mask.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and both vectors and the mask were validated.
  ensure_built_value(unsafe {
    LLVMBuildShuffleVector(
      builder,
      vector_a,
      vector_b,
      mask,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds an `extractvalue` instruction.
internal func raw_build_extract_value(
  builder: LLVMBuilderRef,
  aggregate: LLVMValueRef,
  index: u32,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || aggregate.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `aggregate` is an aggregate value, and
  // `index` is in range for its first-level element count.
  ensure_built_value(unsafe {
    LLVMBuildExtractValue(
      builder,
      aggregate,
      index as c_uint,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds an `insertvalue` instruction.
internal func raw_build_insert_value(
  builder: LLVMBuilderRef,
  aggregate: LLVMValueRef,
  element: LLVMValueRef,
  index: u32,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || aggregate.is_null() || element.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned, `aggregate` and `element` match at `index`,
  // and `index` is in range.
  ensure_built_value(unsafe {
    LLVMBuildInsertValue(
      builder,
      aggregate,
      element,
      index as c_uint,
      c_name.as_c_char_ptr(),
    )
  })
}
