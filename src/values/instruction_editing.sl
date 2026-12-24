//! Instruction inspection, PHI editing, tail-call kinds, erasure, and RAUW.
//!
//! Erasing an instruction bumps the module instruction epoch, so every
//! instruction handle created before the erasure becomes stale.

module values;

use blocks::BasicBlock;
use enums::TailCallKind;
use enums::tail_call_kind_from_code;
use error::Error;
use error::ErrorKind;
use std::result::Result;

const OPCODE_PHI: u32 = 44u32;
const OPCODE_CALL: u32 = 45u32;

func same_module(
  first: ffi::LLVMModuleRef,
  second: ffi::LLVMModuleRef,
) -> bool {
  first as usize == second as usize
}

func require_phi_instruction<'m, 'ctx>(
  instruction: *InstructionValue<'m, 'ctx>,
) -> Result<(), Error> {
  match (*instruction).ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let code = match ffi::raw_instruction_opcode((*instruction).raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code != OPCODE_PHI {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "instruction is not a phi node",
    ));
  }
  Result::Ok(())
}

func require_call_instruction<'m, 'ctx>(
  instruction: *InstructionValue<'m, 'ctx>,
) -> Result<(), Error> {
  match (*instruction).ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let code = match ffi::raw_instruction_opcode((*instruction).raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code != OPCODE_CALL {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "instruction is not a call",
    ));
  }
  Result::Ok(())
}

impl<'m, 'ctx> InstructionValue<'m, 'ctx> {
  /// Returns the opcode of this instruction.
  public func opcode(self: *InstructionValue<'m, 'ctx>) -> Result<Opcode, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_instruction_opcode((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(opcode_from_code(code))
  }

  /// Returns the basic block that contains this instruction.
  public func parent_block(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<BasicBlock<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_instruction_parent((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(BasicBlock::from_raw(raw, (*self).owner))
  }

  /// Returns the next instruction in the same basic block, if any.
  public func next_instruction(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<Option<InstructionValue<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_instruction_next((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    match InstructionValue::from_raw(raw, (*self).owner, (*self).context) {
      Result::Ok(value) => Result::Ok(Option::Some(value)),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the previous instruction in the same basic block, if any.
  public func previous_instruction(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<Option<InstructionValue<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_instruction_previous((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    match InstructionValue::from_raw(raw, (*self).owner, (*self).context) {
      Result::Ok(value) => Result::Ok(Option::Some(value)),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Reports whether this instruction is a terminator.
  public func is_terminator(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_instruction_is_terminator((*self).raw)
  }

  /// Erases this instruction from its parent basic block.
  ///
  /// An instruction that still has uses returns `ErrorKind::InvalidArgument`
  /// with `instruction is still used`. On success all instruction handles
  /// created before the erasure become stale.
  public func erase_from_parent(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let has_uses = match ffi::raw_value_has_uses((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if has_uses {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "instruction is still used",
      ));
    }
    match ffi::raw_instruction_parent((*self).raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_instruction_erase((*self).raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).owner.bump_instruction_epoch();
    Result::Ok(())
  }

  /// Replaces every use of this instruction with `replacement`.
  ///
  /// Both values must belong to the same module and have the same type. A
  /// mismatch returns `ErrorKind::InvalidArgument` with
  /// `replacement value type does not match original value type`.
  public func replace_all_uses_with(
    self: *InstructionValue<'m, 'ctx>,
    replacement: Value<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let original = match Value::from_raw((*self).raw, (*self).owner, (*self).context) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    original.replace_all_uses_with(replacement)
  }

  /// Adds one incoming value and predecessor block to this PHI node.
  ///
  /// The block must belong to the same function as the PHI node and the value
  /// type must match the PHI type.
  public func add_phi_incoming(
    self: *InstructionValue<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    match require_phi_instruction(self) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !same_module((*self).owner.raw_handle(), block.raw_owner_module().raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "basic block belongs to a different LLVM module",
      ));
    }
    match block.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let phi_parent = match ffi::raw_instruction_parent((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let phi_function = match ffi::raw_block_parent_function(phi_parent) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let block_function = match ffi::raw_block_parent_function(block.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if phi_function as usize != block_function as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "phi incoming block must be in the same function",
      ));
    }
    let value_raw = match value.raw_handle() {
      Result::Ok(handle) => handle,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !same_module((*self).owner.raw_handle(), value.raw_owner_module().raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    let phi_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let value_type = match ffi::raw_value_type(value_raw) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if phi_type as usize != value_type as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "phi incoming value type does not match phi type",
      ));
    }
    let count = match ffi::raw_phi_incoming_count((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut index = 0usize;
    while index < count {
      let existing_block = match ffi::raw_phi_incoming_block((*self).raw, index as u32) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if existing_block as usize == block.raw_handle() as usize {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "phi already has an incoming entry for this block",
        ));
      }
      index += 1usize;
    }
    ffi::raw_add_phi_incoming((*self).raw, value_raw, block.raw_handle())
  }

  /// Returns the number of incoming entries on this PHI node.
  public func phi_incoming_count(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<usize, Error> {
    match require_phi_instruction(self) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_phi_incoming_count((*self).raw)
  }

  /// Returns one incoming value by zero-based index.
  public func phi_incoming_value(
    self: *InstructionValue<'m, 'ctx>,
    index: usize,
  ) -> Result<Value<'m, 'ctx>, Error> {
    let count = match self.phi_incoming_count() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index >= count {
      let message = format!("phi incoming index {} is out of bounds", index);
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    let raw = match ffi::raw_phi_incoming_value((*self).raw, index as u32) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Returns one incoming predecessor block by zero-based index.
  public func phi_incoming_block(
    self: *InstructionValue<'m, 'ctx>,
    index: usize,
  ) -> Result<BasicBlock<'m, 'ctx>, Error> {
    let count = match self.phi_incoming_count() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index >= count {
      let message = format!("phi incoming index {} is out of bounds", index);
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    let raw = match ffi::raw_phi_incoming_block((*self).raw, index as u32) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(BasicBlock::from_raw(raw, (*self).owner))
  }

  /// Returns the tail-call kind of this call instruction.
  public func tail_call_kind(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<TailCallKind, Error> {
    match require_call_instruction(self) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_instruction_tail_call_kind((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(tail_call_kind_from_code(code))
  }

  /// Sets the tail-call kind of this call instruction.
  public func set_tail_call_kind(
    self: *InstructionValue<'m, 'ctx>,
    kind: TailCallKind,
  ) -> Result<(), Error> {
    match require_call_instruction(self) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match kind.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_instruction_set_tail_call_kind((*self).raw, code)
  }
}

impl<'m, 'ctx> Value<'m, 'ctx> {
  /// Replaces every use of this value with `replacement`.
  ///
  /// Both values must belong to the same module and have the same type. An
  /// interior mismatch returns a typed error before LLVM is called.
  public func replace_all_uses_with(
    self: *Value<'m, 'ctx>,
    replacement: Value<'m, 'ctx>,
  ) -> Result<(), Error> {
    let old_raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let new_raw = match replacement.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !same_module(
      (*self).raw_owner_module().raw_handle(),
      replacement.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "replacement value belongs to a different LLVM module",
      ));
    }
    if old_raw as usize == new_raw as usize {
      return Result::Ok(());
    }
    let old_type = match ffi::raw_value_type(old_raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let new_type = match ffi::raw_value_type(new_raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if old_type as usize != new_type as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "replacement value type does not match original value type",
      ));
    }
    ffi::raw_replace_all_uses(old_raw, new_raw)
  }
}
