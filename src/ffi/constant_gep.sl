//! Internal GEP, aggregate-index, and vector constant expression wrappers.
//!
//! LLVM crashes or emits invalid IR for out-of-range struct indices,
//! non-aggregate traversal, mismatched vector shapes, and malformed shuffle
//! masks. These wrappers validate the full index walk and mask shape before
//! invoking LLVM.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

internal func merge_gep_vector_shape(
  chosen: LLVMTypeRef,
  index_type: LLVMTypeRef,
) -> Result<LLVMTypeRef, Error> {
  if !type_is_vector(index_type) {
    return Result::Ok(chosen);
  }
  if chosen.is_null() {
    return Result::Ok(index_type);
  }
  if !vector_shapes_match(chosen, index_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "GEP vector indices must have matching shapes",
    ));
  }
  Result::Ok(chosen)
}

internal func require_gep_integer_index_type(index_type: LLVMTypeRef) -> Result<(), Error> {
  if !type_is_integer_or_integer_vector(index_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "GEP indices must be integers or integer vectors",
    ));
  }
  Result::Ok(())
}

/// Creates a GEP constant expression with validated index traversal.
internal func raw_const_gep(
  context: LLVMContextRef,
  source_type: LLVMTypeRef,
  base: LLVMValueRef,
  indices: *raw mut LLVMValueRef,
  count: usize,
  flags: u32,
) -> Result<LLVMValueRef, Error> {
  if (flags & 0xFFFF_FFF8u32) != 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown GEP no-wrap flag",
    ));
  }
  match require_constant_type(context, source_type) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let base_type = match require_constant_in_context(base, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_pointer_or_pointer_vector(base_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "GEP base must be a pointer or pointer vector",
    ));
  }
  match validate_constant_values(context, indices, count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut chosen_shape = 0usize as LLVMTypeRef;
  if type_is_vector(base_type) {
    chosen_shape = base_type;
  }
  if count > 0usize {
  let slice: *[LLVMValueRef] = unsafe {
    raw_view((indices as *raw LLVMValueRef).with_len(count))
  };
  let mut current = source_type;
  let mut position = 0usize;
  while position < count {
    let index_value = slice[position];
    let index_type = match constant_value_type(index_value) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match require_gep_integer_index_type(index_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    chosen_shape = match merge_gep_vector_shape(chosen_shape, index_type) {
      Result::Ok(shape) => shape,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if position > 0usize {
      let current_kind = type_kind(current);
      if current_kind == KIND_ARRAY
        || current_kind == KIND_VECTOR
        || current_kind == KIND_SCALABLE_VECTOR
      {
        // The current type is a live sequential type; LLVM returns its
        // element type.
        let element = unsafe { LLVMGetElementType(current) };
        if element.is_null() {
          return Result::Err(Error::new(ErrorKind::NullHandle));
        }
        if !type_is_sized(element) {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "GEP cannot index into an unsized element type",
          ));
        }
        current = element;
      } else if current_kind == KIND_STRUCT {
        if type_is_vector(index_type) || !type_is_integer(index_type) {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "GEP struct index must be an i32 integer constant",
          ));
        }
        let width = match raw_integer_bit_width(index_type) {
          Result::Ok(bits) => bits,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        if width != 32u32 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "GEP struct index must be an i32 integer constant",
          ));
        }
        let value_kind = match raw_value_kind(index_value) {
          Result::Ok(code) => code,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        if value_kind != VALUE_KIND_CONSTANT_INT {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "GEP struct index must be an i32 integer constant",
          ));
        }
        // The index is a ConstantInt i32; LLVM returns its unsigned bits.
        let field_index = unsafe { LLVMConstIntGetZExtValue(index_value) };
        let field_count = unsafe {
          LLVMCountStructElementTypes(current) as u64
        };
        if field_index >= field_count {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "GEP struct index is out of range",
          ));
        }
        // The index is in range for this struct type.
        let field = unsafe {
          LLVMStructGetTypeAtIndex(current, field_index as c_uint)
        };
        if field.is_null() {
          return Result::Err(Error::new(ErrorKind::NullHandle));
        }
        if !type_is_sized(field) {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "GEP cannot index into an unsized element type",
          ));
        }
        current = field;
      } else {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "GEP cannot index into a non-aggregate type",
        ));
      }
    }
    position += 1usize;
  }
  }
  let raw_indices: *raw mut LLVMValueRef = if count == 0usize {
    0usize as *raw mut LLVMValueRef
  } else {
    indices
  };
  // The source type, base, and full index walk are validated.
  let raw = unsafe {
    LLVMConstGEPWithNoWrapFlags(
      source_type,
      base,
      raw_indices,
      count as c_uint,
      flags as LLVMGEPNoWrapFlags,
    )
  };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

func validate_vector_index_operand(
  context: LLVMContextRef,
  index: LLVMValueRef,
) -> Result<LLVMTypeRef, Error> {
  let index_type = match require_constant_in_context(index, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_integer(index_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "vector element index must be an integer scalar constant",
    ));
  }
  Result::Ok(index_type)
}

/// Creates an extractelement constant expression.
internal func raw_const_extract_element(
  context: LLVMContextRef,
  vector: LLVMValueRef,
  index: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  let vector_type = match require_constant_in_context(vector, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_vector(vector_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "extractelement requires a vector constant",
    ));
  }
  match validate_vector_index_operand(context, index) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The vector and scalar integer index are validated constants.
  let raw = unsafe { LLVMConstExtractElement(vector, index) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates an insertelement constant expression.
internal func raw_const_insert_element(
  context: LLVMContextRef,
  vector: LLVMValueRef,
  element: LLVMValueRef,
  index: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  let vector_type = match require_constant_in_context(vector, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_vector(vector_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "insertelement requires a vector constant",
    ));
  }
  let element_type = match require_constant_in_context(element, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let expected_element = vector_element_type(vector_type);
  if element_type as usize != expected_element as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "insertelement element type must match the vector element type",
    ));
  }
  match validate_vector_index_operand(context, index) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The vector, matching element, and scalar integer index are validated.
  let raw = unsafe { LLVMConstInsertElement(vector, element, index) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a shufflevector constant expression with a validated mask type.
internal func raw_const_shuffle_vector(
  context: LLVMContextRef,
  vector_a: LLVMValueRef,
  vector_b: LLVMValueRef,
  mask: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  let type_a = match require_constant_in_context(vector_a, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_vector(type_a) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "shufflevector operands must be vector constants",
    ));
  }
  let type_b = match require_constant_in_context(vector_b, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if type_a as usize != type_b as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "shufflevector operands must have the same type",
    ));
  }
  let mask_type = match require_constant_in_context(mask, context) {
    Result::Ok(ty) => ty,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_vector(mask_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "shufflevector mask must be a vector of i32 constants",
    ));
  }
  if type_is_scalable_vector_type(type_a)
    != type_is_scalable_vector_type(mask_type)
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "shufflevector mask scalability must match the operands",
    ));
  }
  let mask_element = vector_element_type(mask_type);
  if !type_is_integer(mask_element) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "shufflevector mask must be a vector of i32 constants",
    ));
  }
  let mask_width = match raw_integer_bit_width(mask_element) {
    Result::Ok(bits) => bits,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if mask_width != 32u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "shufflevector mask must be a vector of i32 constants",
    ));
  }
  // Both operands and the i32 mask are validated constants.
  let raw = unsafe { LLVMConstShuffleVector(vector_a, vector_b, mask) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}
