// Unit tests for the private module-epoch and block-pin state wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func epoch_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the epoch operation must fail"),
    Result::Err(error) => error,
  }
}

func epoch_expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the epoch operation must succeed"),
  }
}

@test
func raw_epoch_state_bumps_and_tracks_block_pins() {
  let state = match raw_state_new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("state allocation must succeed"),
  };
  assert_eq!(raw_state_global_epoch(state), 0u64);
  assert_eq!(raw_state_block_epoch(state), 0u64);
  assert_eq!(raw_state_instruction_epoch(state), 0u64);
  raw_state_bump_global(state);
  raw_state_bump_global(state);
  raw_state_bump_block(state);
  raw_state_bump_block(state);
  raw_state_bump_block(state);
  raw_state_bump_instruction(state);
  raw_state_bump_instruction(state);
  raw_state_bump_instruction(state);
  raw_state_bump_instruction(state);
  assert_eq!(raw_state_global_epoch(state), 2u64);
  assert_eq!(raw_state_block_epoch(state), 3u64);
  assert_eq!(raw_state_instruction_epoch(state), 4u64);

  let first_block = 1000usize as LLVMBasicBlockRef;
  let second_block = 2000usize as LLVMBasicBlockRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  let null_state = 0usize as *raw mut RawModuleState;
  assert(!raw_state_block_is_pinned(state, first_block));
  assert(!raw_state_block_is_pinned(state, null_block));
  assert(!raw_state_block_is_pinned(null_state, first_block));

  epoch_expect_ok(raw_state_pin_block(state, first_block));
  epoch_expect_ok(raw_state_pin_block(state, first_block));
  assert(raw_state_block_is_pinned(state, first_block));
  assert(!raw_state_block_is_pinned(state, second_block));
  assert(!raw_state_block_is_pinned(state, null_block));

  epoch_expect_ok(raw_state_pin_block(state, second_block));
  assert(raw_state_block_is_pinned(state, first_block));
  assert(raw_state_block_is_pinned(state, second_block));

  let null_state_pin = epoch_expect_error(raw_state_pin_block(null_state, first_block));
  assert(null_state_pin.kind() == ErrorKind::NullHandle);
  let null_block_pin = epoch_expect_error(raw_state_pin_block(state, null_block));
  assert(null_block_pin.kind() == ErrorKind::NullHandle);

  raw_state_bump_global(null_state);
  raw_state_bump_block(null_state);
  raw_state_bump_instruction(null_state);
  assert_eq!(raw_state_global_epoch(null_state), 0u64);
  assert_eq!(raw_state_block_epoch(null_state), 0u64);
  assert_eq!(raw_state_instruction_epoch(null_state), 0u64);

  raw_state_free(state);
  raw_state_free(null_state);
}
