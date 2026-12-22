//! Internal LLVM basic-block wrappers.
//!
//! Basic blocks are function-owned handles; these wrappers borrow live
//! handles, copy names, validate new names through the shared value-name
//! helpers, and never touch a null or out-of-range handle.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// Appends a new basic block named `name` to `function`.
internal func raw_append_basic_block(
  context: LLVMContextRef,
  function: LLVMValueRef,
  name: *str,
) -> Result<LLVMBasicBlockRef, Error> {
  if context.is_null() || function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context and function are live and belong together, and the name
  // buffer stays alive for the call.
  let block = unsafe {
    LLVMAppendBasicBlockInContext(context, function, c_name.as_c_char_ptr())
  };
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(block)
}

/// Returns the number of basic blocks in `function`.
internal func raw_basic_block_count(function: LLVMValueRef) -> usize {
  if function.is_null() {
    return 0usize;
  }
  // The function handle is live; LLVM returns the basic-block count.
  unsafe { LLVMCountBasicBlocks(function) as usize }
}

/// Returns the first basic block of `function`, or null when it is a
/// declaration.
internal func raw_first_basic_block(function: LLVMValueRef) -> LLVMBasicBlockRef {
  if function.is_null() {
    return 0usize as LLVMBasicBlockRef;
  }
  // The function handle is live; LLVM returns the first block or null.
  unsafe { LLVMGetFirstBasicBlock(function) }
}

/// Returns the next basic block after `block`, or null at the end.
internal func raw_next_basic_block(
  block: LLVMBasicBlockRef,
) -> LLVMBasicBlockRef {
  if block.is_null() {
    return 0usize as LLVMBasicBlockRef;
  }
  // The block handle is live; LLVM returns the next block or null.
  unsafe { LLVMGetNextBasicBlock(block) }
}

/// Reports whether `block` already has a terminator instruction.
internal func raw_block_has_terminator(block: LLVMBasicBlockRef) -> bool {
  if block.is_null() {
    return false;
  }
  // The block handle is live; LLVM returns null when it has no terminator.
  let terminator = unsafe { LLVMGetBasicBlockTerminator(block) };
  !terminator.is_null()
}

/// Returns the function that owns `block`.
internal func raw_block_parent_function(
  block: LLVMBasicBlockRef,
) -> Result<LLVMValueRef, Error> {
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The block handle is live; LLVM returns its parent function value.
  let function = unsafe { LLVMGetBasicBlockParent(block) };
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(function)
}

/// Returns the basic block at `index`, or null when out of range.
internal func raw_basic_block_at(
  function: LLVMValueRef,
  index: usize,
) -> LLVMBasicBlockRef {
  let mut current = raw_first_basic_block(function);
  let mut position = 0usize;
  // The function and every yielded block handle are live during iteration.
  while !current.is_null() {
    if position == index {
      return current;
    }
    position += 1usize;
    current = raw_next_basic_block(current);
  }
  0usize as LLVMBasicBlockRef
}

/// Copies the name of `block` into a Seal `String`.
internal func raw_basic_block_name(
  block: LLVMBasicBlockRef,
) -> Result<String, Error> {
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The block is live; its value view is valid for the duration of the call.
  let value = unsafe { LLVMBasicBlockAsValue(block) };
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  raw_get_value_name(value)
}

/// Sets the name of `block` from `name`.
internal func raw_set_basic_block_name(
  block: LLVMBasicBlockRef,
  name: *str,
) -> Result<(), Error> {
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The block is live; its value view is valid for the duration of the call.
  let value = unsafe { LLVMBasicBlockAsValue(block) };
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  raw_set_value_name(value, name)
}

/// Looks up a basic block by exact name in `function`.
internal func raw_find_basic_block(
  function: LLVMValueRef,
  name: *str,
) -> Result<Option<LLVMBasicBlockRef>, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match to_c_string(name) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut current = raw_first_basic_block(function);
  // The function and every yielded block handle are live during iteration.
  while !current.is_null() {
    let block_name = match raw_basic_block_name(current) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if block_name.as_str() == name {
      return Result::Ok(Option::Some(current));
    }
    current = raw_next_basic_block(current);
  }
  Result::Ok(Option::None)
}
