// Unit tests for the private 3c builder and instruction-utility FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func raw_expect_operations_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw 3c operation must fail"),
    Result::Err(error) => error,
  }
}

func assert_raw_error<T>(result: Result<T, Error>, kind: ErrorKind) {
  let error = raw_expect_operations_error(result);
  if error.kind() != kind {
    panic("the raw 3c operation returned an unexpected error kind");
  }
}

@test
func raw_sync_scope_and_memory_atomic_aggregate_wrappers_reject_invalid_handles() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let system_scope = match raw_get_sync_scope_id(context, "") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("system scope lookup must succeed"),
  };
  assert(system_scope == 1u32);
  let singlethread_scope = match raw_get_sync_scope_id(context, "singlethread") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("singlethread scope lookup must succeed"),
  };
  assert(singlethread_scope == 0u32);
  let custom_scope = match raw_get_sync_scope_id(context, "agent") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("custom scope lookup must succeed"),
  };
  assert(custom_scope > 1u32);
  assert_raw_error(
    raw_get_sync_scope_id(0usize as LLVMContextRef, ""),
    ErrorKind::NullHandle,
  );
  assert_raw_error(
    raw_get_sync_scope_id(context, "bad\0scope"),
    ErrorKind::NulInString,
  );

  let null_builder = 0usize as LLVMBuilderRef;
  let null_value = 0usize as LLVMValueRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  assert_raw_error(raw_build_alloca(null_builder, i32_type, "x"), ErrorKind::NullHandle);
  assert_raw_error(raw_build_array_alloca(null_builder, i32_type, null_value, "x"), ErrorKind::NullHandle);
  assert_raw_error(raw_build_malloc(null_builder, i32_type, "x"), ErrorKind::NullHandle);
  assert_raw_error(raw_build_array_malloc(null_builder, i32_type, null_value, "x"), ErrorKind::NullHandle);
  assert_raw_error(raw_build_free(null_builder, null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_build_load2(null_builder, i32_type, null_value, "x"), ErrorKind::NullHandle);
  assert_raw_error(raw_build_store(null_builder, null_value, null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_build_global_string(null_builder, "x", "g"), ErrorKind::NullHandle);
  assert_raw_error(
    raw_build_memset(null_builder, null_value, null_value, null_value, 0u32),
    ErrorKind::NullHandle,
  );
  assert_raw_error(
    raw_build_memcpy(null_builder, null_value, 0u32, null_value, 0u32, null_value),
    ErrorKind::NullHandle,
  );
  assert_raw_error(
    raw_build_memmove(null_builder, null_value, 0u32, null_value, 0u32, null_value),
    ErrorKind::NullHandle,
  );
  assert_raw_error(raw_build_fence_sync_scope(null_builder, 7u32, 1u32, ""), ErrorKind::NullHandle);
  assert_raw_error(
    raw_build_atomic_rmw_sync_scope(null_builder, 1u32, null_value, null_value, 7u32, 1u32),
    ErrorKind::NullHandle,
  );
  assert_raw_error(
    raw_build_atomic_cmpxchg_sync_scope(
      null_builder,
      null_value,
      null_value,
      null_value,
      7u32,
      2u32,
      1u32,
    ),
    ErrorKind::NullHandle,
  );
  assert_raw_error(raw_build_phi(null_builder, i32_type, "p"), ErrorKind::NullHandle);
  assert_raw_error(
    raw_add_phi_incoming(null_value, null_value, null_block),
    ErrorKind::NullHandle,
  );
  assert_raw_error(raw_phi_incoming_count(null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_phi_incoming_value(null_value, 0u32), ErrorKind::NullHandle);
  assert_raw_error(raw_phi_incoming_block(null_value, 0u32), ErrorKind::NullHandle);
  assert_raw_error(raw_set_weak(null_value, true), ErrorKind::NullHandle);
  assert_raw_error(raw_get_weak(null_value), ErrorKind::NullHandle);
  raw_dispose_context(context);
}

@test
func raw_instruction_utilities_reject_null_and_non_instruction_handles() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let constant = match raw_int_constant(i32_type, 1u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };
  let null_value = 0usize as LLVMValueRef;
  assert_raw_error(raw_instruction_is_terminator(null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_instruction_next(null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_instruction_previous(null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_instruction_erase(null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_replace_all_uses(null_value, null_value), ErrorKind::NullHandle);
  assert_raw_error(raw_instruction_tail_call_kind(null_value), ErrorKind::NullHandle);
  assert_raw_error(
    raw_instruction_set_tail_call_kind(null_value, 0u32),
    ErrorKind::NullHandle,
  );
  assert_raw_error(
    raw_instruction_is_terminator(constant),
    ErrorKind::InvalidArgument,
  );
  assert_raw_error(raw_instruction_next(constant), ErrorKind::InvalidArgument);
  assert_raw_error(raw_instruction_previous(constant), ErrorKind::InvalidArgument);
  assert_raw_error(raw_instruction_erase(constant), ErrorKind::InvalidArgument);
  assert_raw_error(
    raw_instruction_tail_call_kind(constant),
    ErrorKind::InvalidArgument,
  );
  assert_raw_error(
    raw_instruction_set_tail_call_kind(constant, 0u32),
    ErrorKind::InvalidArgument,
  );
  raw_dispose_context(context);
}
