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

/// Returns the value view of `block`.
internal func raw_block_value(
  block: LLVMBasicBlockRef,
) -> Result<LLVMValueRef, Error> {
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The block handle is live; its value view is valid for the call.
  let value = unsafe { LLVMBasicBlockAsValue(block) };
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(value)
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

/// Returns the last basic block of `function`, or null when empty.
internal func raw_last_basic_block(
  function: LLVMValueRef,
) -> LLVMBasicBlockRef {
  if function.is_null() {
    return 0usize as LLVMBasicBlockRef;
  }
  // The function handle is live; LLVM returns the last block or null.
  unsafe { LLVMGetLastBasicBlock(function) }
}

/// Returns the previous basic block before `block`, or null at the start.
internal func raw_previous_basic_block(
  block: LLVMBasicBlockRef,
) -> LLVMBasicBlockRef {
  if block.is_null() {
    return 0usize as LLVMBasicBlockRef;
  }
  // The block handle is live; LLVM returns the previous block or null.
  unsafe { LLVMGetPreviousBasicBlock(block) }
}

/// Inserts a new basic block named `name` immediately before `before`.
internal func raw_insert_basic_block_before(
  context: LLVMContextRef,
  before: LLVMBasicBlockRef,
  name: *str,
) -> Result<LLVMBasicBlockRef, Error> {
  if context.is_null() || before.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context and block are live and belong together, and the name buffer
  // stays alive for the call.
  let block = unsafe {
    LLVMInsertBasicBlockInContext(context, before, c_name.as_c_char_ptr())
  };
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(block)
}

/// Inserts a new basic block named `name` immediately after `after`.
internal func raw_insert_basic_block_after(
  context: LLVMContextRef,
  after: LLVMBasicBlockRef,
  name: *str,
) -> Result<LLVMBasicBlockRef, Error> {
  if context.is_null() || after.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context and block are live; find the following block and either
  // insert before it or append when `after` is the last block.
  let next = unsafe { LLVMGetNextBasicBlock(after) };
  let block = if next.is_null() {
    let function = unsafe { LLVMGetBasicBlockParent(after) };
    if function.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    unsafe {
      LLVMAppendBasicBlockInContext(context, function, c_name.as_c_char_ptr())
    }
  } else {
    unsafe {
      LLVMInsertBasicBlockInContext(context, next, c_name.as_c_char_ptr())
    }
  };
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(block)
}

/// Deletes `block` from its function and frees its instructions.
internal func raw_delete_basic_block(
  block: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The caller validated that the block has no external uses.
  unsafe { LLVMDeleteBasicBlock(block); }
  Result::Ok(())
}

/// Moves `block` before `position` in the same function.
internal func raw_move_basic_block_before(
  block: LLVMBasicBlockRef,
  position: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if block.is_null() || position.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both blocks are live and belong to the same function.
  unsafe { LLVMMoveBasicBlockBefore(block, position); }
  Result::Ok(())
}

/// Moves `block` after `position` in the same function.
internal func raw_move_basic_block_after(
  block: LLVMBasicBlockRef,
  position: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if block.is_null() || position.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both blocks are live and belong to the same function.
  unsafe { LLVMMoveBasicBlockAfter(block, position); }
  Result::Ok(())
}

/// Returns the terminator of `block`, or `Option::None`.
internal func raw_block_terminator(
  block: LLVMBasicBlockRef,
) -> Result<Option<LLVMValueRef>, Error> {
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The block handle is live; LLVM returns null when no terminator exists.
  let terminator = unsafe { LLVMGetBasicBlockTerminator(block) };
  if terminator.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(terminator))
}

/// Reports whether `instruction` is a terminator instruction.
internal func raw_value_is_terminator(instruction: LLVMValueRef) -> bool {
  if instruction.is_null() {
    return false;
  }
  // The handle is live; LLVM returns null when it is not a terminator.
  let terminator = unsafe { LLVMIsATerminatorInst(instruction) };
  !terminator.is_null()
}

/// Reports whether a use of `block` is outside the block itself.
func use_is_external_to(block: LLVMBasicBlockRef, use: LLVMUseRef) -> bool {
  // Both handles are live during iteration; the user may be a non-instruction.
  let user = unsafe { LLVMGetUser(use) };
  let instruction = unsafe { LLVMIsAInstruction(user) };
  if instruction.is_null() {
    return true;
  }
  let parent = unsafe { LLVMGetInstructionParent(instruction) };
  parent as usize != block as usize
}

/// Reports whether `block` or an instruction it defines has an external use.
///
/// Uses by instructions inside the same block disappear with the block, so
/// they are internal; every other use would dangle after deletion.
internal func raw_block_has_external_uses(
  block: LLVMBasicBlockRef,
) -> Result<bool, Error> {
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Block-value uses: branches, switches, and phis naming the block.
  let block_value = unsafe { LLVMBasicBlockAsValue(block) };
  if block_value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut use = unsafe { LLVMGetFirstUse(block_value) };
  while !use.is_null() {
    if use_is_external_to(block, use) {
      return Result::Ok(true);
    }
    use = unsafe { LLVMGetNextUse(use) };
  }
  // Instruction uses: any external use of a value defined in the block.
  let mut instruction = unsafe { LLVMGetFirstInstruction(block) };
  while !instruction.is_null() {
    let mut instruction_use = unsafe { LLVMGetFirstUse(instruction) };
    while !instruction_use.is_null() {
      if use_is_external_to(block, instruction_use) {
        return Result::Ok(true);
      }
      instruction_use = unsafe { LLVMGetNextUse(instruction_use) };
    }
    instruction = unsafe { LLVMGetNextInstruction(instruction) };
  }
  Result::Ok(false)
}

/// Returns the first instruction of `block`, or null when empty.
internal func raw_first_instruction(
  block: LLVMBasicBlockRef,
) -> LLVMValueRef {
  if block.is_null() {
    return 0usize as LLVMValueRef;
  }
  // The block handle is live; LLVM returns the first instruction or null.
  unsafe { LLVMGetFirstInstruction(block) }
}

/// Returns the last instruction of `block`, or null when empty.
internal func raw_last_instruction(
  block: LLVMBasicBlockRef,
) -> LLVMValueRef {
  if block.is_null() {
    return 0usize as LLVMValueRef;
  }
  // The block handle is live; LLVM returns the last instruction or null.
  unsafe { LLVMGetLastInstruction(block) }
}

/// Returns the instruction after `instruction`, or null at the end.
internal func raw_next_instruction(
  instruction: LLVMValueRef,
) -> LLVMValueRef {
  if instruction.is_null() {
    return 0usize as LLVMValueRef;
  }
  // The instruction handle is live; LLVM returns the next instruction or null.
  unsafe { LLVMGetNextInstruction(instruction) }
}

/// Returns the instruction before `instruction`, or null at the start.
internal func raw_previous_instruction(
  instruction: LLVMValueRef,
) -> LLVMValueRef {
  if instruction.is_null() {
    return 0usize as LLVMValueRef;
  }
  // The instruction handle is live; LLVM returns the previous instruction or null.
  unsafe { LLVMGetPreviousInstruction(instruction) }
}

/// Counts the instructions in `block`.
internal func raw_instruction_count(block: LLVMBasicBlockRef) -> usize {
  let mut count = 0usize;
  let mut instruction = raw_first_instruction(block);
  // The block and yielded instructions are live during iteration.
  while !instruction.is_null() {
    count += 1usize;
    instruction = raw_next_instruction(instruction);
  }
  count
}

/// Returns the instruction at `index` in `block`, or null when out of range.
internal func raw_instruction_at(
  block: LLVMBasicBlockRef,
  index: usize,
) -> LLVMValueRef {
  let mut instruction = raw_first_instruction(block);
  let mut position = 0usize;
  // The block and yielded instructions are live during iteration.
  while !instruction.is_null() {
    if position == index {
      return instruction;
    }
    position += 1usize;
    instruction = raw_next_instruction(instruction);
  }
  0usize as LLVMValueRef
}

/// Returns the number of successors of `terminator`.
internal func raw_terminator_successor_count(
  terminator: LLVMValueRef,
) -> Result<usize, Error> {
  if terminator.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !raw_value_is_instruction(terminator) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not an instruction",
    ));
  }
  if !raw_value_is_terminator(terminator) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a terminator",
    ));
  }
  // The terminator is live; LLVM returns its successor count.
  Result::Ok(unsafe { LLVMGetNumSuccessors(terminator) as usize })
}

/// Returns successor `index` of `terminator`.
internal func raw_terminator_successor(
  terminator: LLVMValueRef,
  index: usize,
) -> Result<LLVMBasicBlockRef, Error> {
  let count = match raw_terminator_successor_count(terminator) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if index >= count {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "successor index is out of bounds",
    ));
  }
  // The terminator is live and the index fits the C unsigned parameter.
  let successor = unsafe { LLVMGetSuccessor(terminator, index as c_uint) };
  if successor.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(successor)
}
