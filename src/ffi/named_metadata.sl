//! Internal named-metadata lookup, insertion, iteration, and operand wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::ffi::CString;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

func named_metadata_c_string(name: *str) -> Result<CString, Error> {
  metadata_name_c_string(name, "named metadata name")
}

func copy_named_metadata_node_name(node: LLVMNamedMDNodeRef) -> Result<String, Error> {
  if node.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut length: size_t = 0usize;
  // The named metadata node is live; LLVM returns its exact name byte count.
  let pointer = unsafe {
    LLVMGetNamedMetadataName(node, &mut length as *raw mut size_t)
  };
  if pointer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  copy_c_string_length(pointer, length)
}

func named_metadata_node_name_c_string(
  node: LLVMNamedMDNodeRef,
) -> Result<CString, Error> {
  let name = match copy_named_metadata_node_name(node) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  to_c_string(name.as_str())
}

/// Requires `node` to be a live named metadata node owned by `module` and
/// returns its NUL-terminated name.
func ensure_named_metadata_node(
  module: LLVMModuleRef,
  node: LLVMNamedMDNodeRef,
) -> Result<CString, Error> {
  if module.is_null() || node.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match named_metadata_node_name_c_string(node) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module and node are live; LLVM returns the matching node or null.
  let found = unsafe {
    LLVMGetNamedMetadata(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if found.is_null() || found as usize != node as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "named metadata does not belong to this module",
    ));
  }
  Result::Ok(c_name)
}

/// Looks up a named metadata node, returning `None` when absent.
internal func raw_named_metadata(
  module: LLVMModuleRef,
  name: *str,
) -> Result<Option<LLVMNamedMDNodeRef>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match named_metadata_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and `c_name` carries the exact name length.
  let node = unsafe {
    LLVMGetNamedMetadata(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if node.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(node))
}

/// Returns the existing named metadata node or inserts a new empty one.
internal func raw_named_metadata_or_insert(
  module: LLVMModuleRef,
  name: *str,
) -> Result<LLVMNamedMDNodeRef, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match named_metadata_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and `c_name` carries the exact name length.
  let node = unsafe {
    LLVMGetOrInsertNamedMetadata(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if node.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(node)
}

/// Returns the first named metadata node, or `None` when the module has none.
internal func raw_named_metadata_first(
  module: LLVMModuleRef,
) -> Result<Option<LLVMNamedMDNodeRef>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live; LLVM returns null when no named node exists.
  let node = unsafe { LLVMGetFirstNamedMetadata(module) };
  if node.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(node))
}

/// Returns the last named metadata node, or `None` when the module has none.
internal func raw_named_metadata_last(
  module: LLVMModuleRef,
) -> Result<Option<LLVMNamedMDNodeRef>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live; LLVM returns null when no named node exists.
  let node = unsafe { LLVMGetLastNamedMetadata(module) };
  if node.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(node))
}

/// Returns the next named metadata node in module order.
internal func raw_named_metadata_next(
  node: LLVMNamedMDNodeRef,
) -> Result<Option<LLVMNamedMDNodeRef>, Error> {
  if node.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The node is live and attached to its module's named metadata list.
  let next = unsafe { LLVMGetNextNamedMetadata(node) };
  if next.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(next))
}

/// Returns the previous named metadata node in module order.
internal func raw_named_metadata_previous(
  node: LLVMNamedMDNodeRef,
) -> Result<Option<LLVMNamedMDNodeRef>, Error> {
  if node.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The node is live and attached to its module's named metadata list.
  let previous = unsafe { LLVMGetPreviousNamedMetadata(node) };
  if previous.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(previous))
}

/// Copies the name of a live named metadata node.
internal func raw_named_metadata_name(
  node: LLVMNamedMDNodeRef,
) -> Result<String, Error> {
  copy_named_metadata_node_name(node)
}

/// Returns the number of operands of a named metadata node.
internal func raw_named_metadata_node_operand_count(
  module: LLVMModuleRef,
  node: LLVMNamedMDNodeRef,
) -> Result<usize, Error> {
  let c_name = match ensure_named_metadata_node(module, node) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and `c_name` is the node's NUL-terminated name.
  let count = unsafe {
    LLVMGetNamedMetadataNumOperands(module, c_name.as_c_char_ptr())
  };
  Result::Ok(count as usize)
}

/// Copies the metadata operands of a named metadata node.
internal func raw_named_metadata_node_operands(
  module: LLVMModuleRef,
  node: LLVMNamedMDNodeRef,
) -> Result<Vec<LLVMMetadataRef>, Error> {
  let c_name = match ensure_named_metadata_node(module, node) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and `c_name` is the node's NUL-terminated name.
  let count = unsafe {
    LLVMGetNamedMetadataNumOperands(module, c_name.as_c_char_ptr())
  } as usize;
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many named metadata operands",
    ));
  }
  let mut slots = match Vec::<LLVMValueRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    slots.push(0usize as LLVMValueRef);
    index += 1usize;
  }
  if count > 0usize {
    // The module is live and the vector holds `count` destination slots.
    unsafe {
      LLVMGetNamedMetadataOperands(
        module,
        c_name.as_c_char_ptr(),
        slots.as_mut_ptr() as *raw mut LLVMValueRef,
      );
    }
  }
  let mut operands = match Vec::<LLVMMetadataRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  index = 0usize;
  while index < count {
    let metadata = match raw_value_as_metadata(slots[index]) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    operands.push(metadata);
    index += 1usize;
  }
  Result::Ok(operands)
}

/// Copies the operands of a named metadata node when it exists.
internal func raw_named_metadata_operands(
  module: LLVMModuleRef,
  name: *str,
) -> Result<Option<Vec<LLVMMetadataRef>>, Error> {
  let node = match raw_named_metadata(module, name) {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => {
      return Result::Ok(Option::None);
    }
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw_named_metadata_node_operands(module, node) {
    Result::Ok(value) => Result::Ok(Option::Some(value)),
    Result::Err(error) => Result::Err(error),
  }
}

/// Requires a metadata handle to be an MDNode for a named-metadata operand.
func require_named_metadata_operand(metadata: LLVMMetadataRef) -> Result<(), Error> {
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = raw_metadata_kind(metadata);
  if !metadata_kind_is_mdnode(kind) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "named metadata operand must be an MDNode",
    ));
  }
  Result::Ok(())
}

/// Appends `metadata` to a named metadata node, creating the node if needed.
internal func raw_named_metadata_add_operand(
  module: LLVMModuleRef,
  name: *str,
  metadata: LLVMMetadataRef,
) -> Result<(), Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match named_metadata_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_named_metadata_operand(metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let context = match raw_module_context(module) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata_value = match raw_metadata_as_value(context, metadata) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and `c_name` carries the exact name length.
  let node = unsafe {
    LLVMGetOrInsertNamedMetadata(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if node.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  // The node is live, `c_name` is NUL-terminated, and `metadata_value` is a
  // metadata-as-value handle owned by the module context.
  unsafe {
    LLVMAddNamedMetadataOperand(
      module,
      c_name.as_c_char_ptr(),
      metadata_value,
    );
  }
  Result::Ok(())
}

/// Appends `metadata` to an existing named metadata node.
internal func raw_named_metadata_node_add_operand(
  module: LLVMModuleRef,
  node: LLVMNamedMDNodeRef,
  metadata: LLVMMetadataRef,
) -> Result<(), Error> {
  let c_name = match ensure_named_metadata_node(module, node) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_named_metadata_operand(metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let context = match raw_module_context(module) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata_value = match raw_metadata_as_value(context, metadata) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The node is live, `c_name` is NUL-terminated, and `metadata_value` is a
  // metadata-as-value handle owned by the module context.
  unsafe {
    LLVMAddNamedMetadataOperand(
      module,
      c_name.as_c_char_ptr(),
      metadata_value,
    );
  }
  Result::Ok(())
}
