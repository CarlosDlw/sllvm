//! Module-private validity state for handles that LLVM can delete.
//!
//! LLVM C handles are raw pointers: once a global value, basic block, or
//! instruction is deleted, reading any field through the stale pointer is
//! undefined behavior. Each module keeps monotonic epochs that advance on
//! deletion, and every public handle captures the epoch at which it was
//! created. A handle whose epoch differs from the module's current epoch is
//! rejected before any pointer dereference. Basic blocks that own a
//! block-address constant are pinned in the same state because LLVM does not
//! record blockaddress uses on the block.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::boxed::Box;
use std::result::Result;

/// A pinned basic-block address stored as an integer address.
internal struct RawBlockPin {
  block: usize,
  next: *raw mut RawBlockPin,
}

/// Per-module epoch and block-pin state owned by `Module`.
internal struct RawModuleState {
  global_epoch: u64,
  block_epoch: u64,
  instruction_epoch: u64,
  pinned_blocks: *raw mut RawBlockPin,
}

/// Allocates zero-initialized state for one module.
internal func raw_state_new() -> Result<*raw mut RawModuleState, Error> {
  let state = RawModuleState {
    global_epoch: 0u64,
    block_epoch: 0u64,
    instruction_epoch: 0u64,
    pinned_blocks: 0usize as *raw mut RawBlockPin,
  };
  let boxed = match Box::new(state) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  Result::Ok(boxed.into_raw())
}

/// Frees `state` and every block pin it owns.
internal func raw_state_free(state: *raw mut RawModuleState) {
  if state.is_null() {
    return;
  }
  // The state is live and uniquely owned by its module.
  let mut current = unsafe { (*state).pinned_blocks };
  while !current.is_null() {
    // The node is live and owned by the state list.
    let next = unsafe { (*current).next };
    // Safe because the node came from `Box::new` in `raw_state_pin_block`.
    let boxed = unsafe { Box::from_raw(current) };
    drop(boxed);
    current = next;
  }
  // Safe because the state came from `Box::new` in `raw_state_new`.
  let boxed_state = unsafe { Box::from_raw(state) };
  drop(boxed_state);
}

/// Returns the current global-value epoch of `state`.
internal func raw_state_global_epoch(state: *raw mut RawModuleState) -> u64 {
  if state.is_null() {
    return 0u64;
  }
  // The state is live for the module lifetime and single-thread confined.
  unsafe { (*state).global_epoch }
}

/// Returns the current basic-block epoch of `state`.
internal func raw_state_block_epoch(state: *raw mut RawModuleState) -> u64 {
  if state.is_null() {
    return 0u64;
  }
  // The state is live for the module lifetime and single-thread confined.
  unsafe { (*state).block_epoch }
}

/// Returns the current instruction epoch of `state`.
internal func raw_state_instruction_epoch(
  state: *raw mut RawModuleState,
) -> u64 {
  if state.is_null() {
    return 0u64;
  }
  // The state is live for the module lifetime and single-thread confined.
  unsafe { (*state).instruction_epoch }
}

/// Advances the global-value epoch after a global value deletion.
internal func raw_state_bump_global(state: *raw mut RawModuleState) {
  if !state.is_null() {
    // The state is live for the module lifetime and single-thread confined.
    unsafe { (*state).global_epoch += 1u64; }
  }
}

/// Advances the basic-block epoch after a basic-block deletion.
internal func raw_state_bump_block(state: *raw mut RawModuleState) {
  if !state.is_null() {
    // The state is live for the module lifetime and single-thread confined.
    unsafe { (*state).block_epoch += 1u64; }
  }
}

/// Advances the instruction epoch after a deletion that removes instructions.
internal func raw_state_bump_instruction(state: *raw mut RawModuleState) {
  if !state.is_null() {
    // The state is live for the module lifetime and single-thread confined.
    unsafe { (*state).instruction_epoch += 1u64; }
  }
}

/// Advances every handle category epoch after a conservative invalidation.
internal func raw_state_bump_all(state: *raw mut RawModuleState) {
  if !state.is_null() {
    // The state is live for the module lifetime and single-thread confined.
    unsafe {
      (*state).global_epoch += 1u64;
      (*state).block_epoch += 1u64;
      (*state).instruction_epoch += 1u64;
    }
  }
}

/// Pins `block` so its block-address constant cannot dangle.
internal func raw_state_pin_block(
  state: *raw mut RawModuleState,
  block: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if state.is_null() || block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if raw_state_block_is_pinned(state, block) {
    return Result::Ok(());
  }
  let head = unsafe { (*state).pinned_blocks };
  let pin = RawBlockPin {
    block: block as usize,
    next: head,
  };
  let boxed = match Box::new(pin) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let raw_pin = boxed.into_raw();
  // The state and new node are live; the node becomes the list head once.
  unsafe { (*state).pinned_blocks = raw_pin; }
  Result::Ok(())
}

/// Reports whether `block` has a block-address pin in `state`.
internal func raw_state_block_is_pinned(
  state: *raw mut RawModuleState,
  block: LLVMBasicBlockRef,
) -> bool {
  if state.is_null() || block.is_null() {
    return false;
  }
  let target = block as usize;
  let mut current = unsafe { (*state).pinned_blocks };
  // Every node is live while the module state is live.
  while !current.is_null() {
    if unsafe { (*current).block } == target {
      return true;
    }
    current = unsafe { (*current).next };
  }
  false
}
