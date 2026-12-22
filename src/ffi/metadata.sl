//! Internal metadata constructors and metadata-as-value queries.
//!
//! Metadata handles and metadata-as-value handles are context-owned. Every
//! query checks the value kind first because LLVM casts metadata values
//! unchecked; constructors check the context and operand handles before
//! calling LLVM.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func require_metadata_handle(metadata: LLVMMetadataRef) -> Result<(), Error> {
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(())
}

func require_metadata_value(value: LLVMValueRef) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_METADATA_AS_VALUE {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a metadata value",
    ));
  }
  Result::Ok(())
}

/// Creates a metadata string in `context`.
internal func raw_md_string(
  context: LLVMContextRef,
  text: *str,
) -> Result<LLVMMetadataRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let bytes = text.as_bytes();
  let data = (bytes as *raw [u8]).data() as *raw c_char;
  // The context is live and the string buffer covers exactly its byte count.
  let metadata = unsafe {
    LLVMMDStringInContext2(context, data, bytes.len() as size_t)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a metadata node in `context` from metadata operands.
internal func raw_md_node(
  context: LLVMContextRef,
  operands: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<LLVMMetadataRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many metadata node operands",
    ));
  }
  if count > 0usize {
    if operands.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "metadata operand array is null",
      ));
    }
    let slice: *[LLVMMetadataRef] = unsafe {
      raw_view((operands as *raw LLVMMetadataRef).with_len(count))
    };
    let mut index = 0usize;
    while index < count {
      match require_metadata_handle(slice[index]) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      index += 1usize;
    }
  }
  let raw_operands: *raw mut LLVMMetadataRef = if count == 0usize {
    0usize as *raw mut LLVMMetadataRef
  } else {
    operands
  };
  // The context is live and every metadata operand is non-null.
  let metadata = unsafe {
    LLVMMDNodeInContext2(context, raw_operands, count as size_t)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Converts metadata to a metadata-as-value handle in `context`.
internal func raw_metadata_as_value(
  context: LLVMContextRef,
  metadata: LLVMMetadataRef,
) -> Result<LLVMValueRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_metadata_handle(metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Both handles are live and metadata belongs to this context by API
  // construction.
  let value = unsafe { LLVMMetadataAsValue(context, metadata) };
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(value)
}

/// Converts a metadata-as-value handle back to metadata.
internal func raw_value_as_metadata(
  value: LLVMValueRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_metadata_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live metadata-as-value handle.
  let metadata = unsafe { LLVMValueAsMetadata(value) };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(metadata)
}

/// Copies the string bytes when a metadata-as-value is an MDString.
internal func raw_md_value_string_bytes(
  value: LLVMValueRef,
) -> Result<Option<Vec<u8>>, Error> {
  match require_metadata_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live metadata-as-value handle.
  let is_string = unsafe { LLVMIsAMDString(value) };
  if is_string.is_null() {
    return Result::Ok(Option::None);
  }
  let mut length: c_uint = 0u32;
  // The value is a metadata string; LLVM returns its exact byte count.
  let pointer = unsafe {
    LLVMGetMDString(value, &mut length as *raw mut c_uint)
  };
  let bytes = match copy_constant_bytes(pointer, length as size_t) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(Option::Some(bytes))
}

/// Returns the operand handles when a metadata-as-value is an MDNode.
internal func raw_md_value_node_operands(
  value: LLVMValueRef,
) -> Result<Option<Vec<LLVMValueRef>>, Error> {
  match require_metadata_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live metadata-as-value handle.
  let is_node = unsafe { LLVMIsAMDNode(value) };
  if is_node.is_null() {
    return Result::Ok(Option::None);
  }
  let count = unsafe { LLVMGetMDNodeNumOperands(value) as usize };
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many metadata node operands",
    ));
  }
  let mut operands = match Vec::<LLVMValueRef>::try_with_capacity(count) {
    Result::Ok(raw) => raw,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    operands.push(0usize as LLVMValueRef);
    index += 1usize;
  }
  if count > 0usize {
    // The value is a live metadata node and the vector holds `count` slots.
    unsafe {
      LLVMGetMDNodeOperands(
        value,
        operands.as_mut_ptr() as *raw mut LLVMValueRef,
      );
    }
  }
  Result::Ok(Option::Some(operands))
}
