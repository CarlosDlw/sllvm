// Unit tests for the private value-kind and integer-constant FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func raw_expect_value_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw value operation must fail"),
    Result::Err(error) => error,
  }
}

@test
func raw_integer_constants_and_value_queries_are_validated() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let pointer_type = match raw_pointer_type(context, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer type creation must succeed"),
  };
  let value = match raw_int_constant(i32_type, 42u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer constant creation must succeed"),
  };
  let value_type = match raw_value_type(value) {
    Result::Ok(type_handle) => type_handle,
    Result::Err(_) => panic("constant type read must succeed"),
  };
  let type_text = match raw_print_type_to_string(value_type) {
    Result::Ok(text) => text,
    Result::Err(_) => panic("type printing must succeed"),
  };
  assert(type_text.as_str() == "i32");
  assert(!raw_value_is_instruction(value));
  let not_instruction = raw_expect_value_error(raw_instruction_parent(value));
  let not_instruction_kind = not_instruction.kind();
  assert(not_instruction_kind == ErrorKind::InvalidArgument);
  match not_instruction.message() {
    Option::Some(message) => assert_eq!(message, "value is not an instruction"),
    Option::None => panic("the error must carry its message"),
  }
  let negative = match raw_int_constant(i32_type, u64::MAX, true) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("sign-extended constant creation must succeed"),
  };
  let negative_type = match raw_value_type(negative) {
    Result::Ok(type_handle) => type_handle,
    Result::Err(_) => panic("negative constant type read must succeed"),
  };
  assert((negative_type as usize) == (i32_type as usize));
  let non_integer = raw_expect_value_error(raw_int_constant(pointer_type, 1u64, false));
  let non_integer_kind = non_integer.kind();
  assert(non_integer_kind == ErrorKind::InvalidArgument);
  match non_integer.message() {
    Option::Some(message) => assert_eq!(message, "type is not an integer type"),
    Option::None => panic("the error must carry its message"),
  }
  let unsupported_name = raw_expect_value_error(raw_set_value_name(value, "named"));
  let unsupported_name_kind = unsupported_name.kind();
  assert(unsupported_name_kind == ErrorKind::InvalidArgument);
  match unsupported_name.message() {
    Option::Some(message) => assert_eq!(message, "value does not support naming"),
    Option::None => panic("the error must carry its message"),
  }
  let null_name = raw_expect_value_error(raw_set_value_name(0usize as LLVMValueRef, "x"));
  let null_name_kind = null_name.kind();
  assert(null_name_kind == ErrorKind::NullHandle);
  let null_type = raw_expect_value_error(raw_int_constant(
    0usize as LLVMTypeRef,
    1u64,
    false,
  ));
  let null_type_kind = null_type.kind();
  assert(null_type_kind == ErrorKind::NullHandle);
  let null_value = 0usize as LLVMValueRef;
  assert(!raw_value_is_instruction(null_value));
  let null_parent = raw_expect_value_error(raw_instruction_parent(null_value));
  let null_parent_kind = null_parent.kind();
  assert(null_parent_kind == ErrorKind::NullHandle);
  raw_dispose_context(context);
}
