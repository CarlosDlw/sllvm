//! Internal instruction-inspection and editing wrappers.
//!
//! Public instruction methods validate liveness, ownership, operands, and
//! use lists before these wrappers run.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func require_instruction_handle(value: LLVMValueRef) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !raw_value_is_instruction(value) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not an instruction",
    ));
  }
  Result::Ok(())
}

/// Reports whether an instruction is a terminator.
internal func raw_instruction_is_terminator(
  value: LLVMValueRef,
) -> Result<bool, Error> {
  match require_instruction_handle(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let terminator = unsafe { LLVMIsATerminatorInst(value) };
  Result::Ok(!terminator.is_null())
}

/// Returns the next instruction in the same block, or null.
internal func raw_instruction_next(
  value: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  match require_instruction_handle(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(unsafe { LLVMGetNextInstruction(value) })
}

/// Returns the previous instruction in the same block, or null.
internal func raw_instruction_previous(
  value: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  match require_instruction_handle(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(unsafe { LLVMGetPreviousInstruction(value) })
}

/// Erases an attached instruction from its parent block.
internal func raw_instruction_erase(value: LLVMValueRef) -> Result<(), Error> {
  match require_instruction_handle(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The instruction is live, attached, and has no remaining uses.
  unsafe { LLVMInstructionEraseFromParent(value); }
  Result::Ok(())
}

/// Replaces every use of `old_value` with `new_value`.
internal func raw_replace_all_uses(
  old_value: LLVMValueRef,
  new_value: LLVMValueRef,
) -> Result<(), Error> {
  if old_value.is_null() || new_value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both values are live, share a context and type, and were validated by the
  // public layer.
  unsafe { LLVMReplaceAllUsesWith(old_value, new_value); }
  Result::Ok(())
}

/// Returns the tail-call kind of a call instruction.
internal func raw_instruction_tail_call_kind(
  value: LLVMValueRef,
) -> Result<u32, Error> {
  match require_instruction_handle(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let code = unsafe { LLVMGetTailCallKind(value) as u32 };
  Result::Ok(code)
}

/// Sets the tail-call kind of a call instruction.
internal func raw_instruction_set_tail_call_kind(
  value: LLVMValueRef,
  kind: u32,
) -> Result<(), Error> {
  match require_instruction_handle(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The instruction is a call and the public layer validated the kind.
  unsafe { LLVMSetTailCallKind(value, kind as LLVMTailCallKind); }
  Result::Ok(())
}
