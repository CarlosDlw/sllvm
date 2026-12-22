// Unit tests for the private builder, signature, and block-parent FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func raw_expect_builder_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw builder operation must fail"),
    Result::Err(error) => error,
  }
}

func raw_expect_usize(result: Result<usize, Error>) -> usize {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the raw count query must succeed"),
  }
}

func raw_expect_bool(result: Result<bool, Error>) -> bool {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the raw flag query must succeed"),
  }
}

@test
func raw_builder_lifecycle_positions_and_ret_instructions_work() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-builder") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let mut empty_params: Vec<LLVMTypeRef> = Vec::<LLVMTypeRef>::new();
  let function_type = match raw_function_type(
    i32_type,
    empty_params.as_mut_ptr(),
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let function = match raw_add_function(module, context, "answer", function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  };
  let return_type = match raw_function_return_type(function) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function return type query must succeed"),
  };
  assert((return_type as usize) == (i32_type as usize));
  assert(raw_expect_usize(raw_function_type_param_count(function_type)) == 0usize);
  assert(!raw_expect_bool(raw_function_type_is_vararg(function_type)));
  let param_types = match raw_function_type_param_types(function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function parameter types query must succeed"),
  };
  assert(param_types.len() == 0usize);
  let entry = match raw_append_basic_block(context, function, "entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("entry block creation must succeed"),
  };
  assert(!raw_block_has_terminator(entry));
  match raw_block_parent_function(entry) {
    Result::Ok(parent) => {
      assert((parent as usize) == (function as usize));
    }
    Result::Err(_) => panic("block parent read must succeed"),
  }
  let builder = match raw_create_builder(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  assert(raw_builder_insert_block(builder).is_null());
  match raw_clear_insertion_position(builder) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("clearing an empty position must succeed"),
  }
  match raw_position_builder_at_end(builder, entry) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("positioning must succeed"),
  }
  assert((raw_builder_insert_block(builder) as usize) == (entry as usize));
  let forty_two = match raw_int_constant(i32_type, 42u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };
  let nul_add = raw_expect_builder_error(raw_build_add(
    builder,
    forty_two,
    forty_two,
    "bad\u{0}name",
  ));
  let nul_add_kind = nul_add.kind();
  assert(nul_add_kind == ErrorKind::NulInString);
  let ret = match raw_build_ret(builder, forty_two) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("ret construction must succeed"),
  };
  assert(raw_value_is_instruction(ret));
  match raw_instruction_parent(ret) {
    Result::Ok(parent) => {
      assert((parent as usize) == (entry as usize));
    }
    Result::Err(_) => panic("instruction parent read must succeed"),
  }
  assert(raw_block_has_terminator(entry));
  raw_dispose_builder(builder);
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_function_signature_queries_are_validated() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let mut params = match Vec::<LLVMTypeRef>::try_with_capacity(1usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter vector allocation must succeed"),
  };
  params.push(i32_type);
  let function_type = match raw_function_type(
    i32_type,
    params.as_mut_ptr(),
    1u32,
    true,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  assert(raw_expect_usize(raw_function_type_param_count(function_type)) == 1usize);
  assert(raw_expect_bool(raw_function_type_is_vararg(function_type)));
  let param_types = match raw_function_type_param_types(function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function parameter types query must succeed"),
  };
  assert(param_types.len() == 1usize);
  let first_type = match param_types.get(0usize) {
    Option::Some(value) => *value,
    Option::None => panic("the first parameter type must exist"),
  };
  assert((first_type as usize) == (i32_type as usize));
  let null_value = 0usize as LLVMValueRef;
  assert(raw_expect_builder_error(raw_function_return_type(null_value)).kind() == ErrorKind::NullHandle);
  let non_function = raw_expect_builder_error(raw_function_type_param_count(i32_type));
  let non_function_kind = non_function.kind();
  assert(non_function_kind == ErrorKind::InvalidArgument);
  match non_function.message() {
    Option::Some(message) => assert_eq!(message, "type is not a function type"),
    Option::None => panic("the error must carry its message"),
  }
  assert(raw_expect_builder_error(raw_function_type_param_count(0usize as LLVMTypeRef)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_function_type_is_vararg(0usize as LLVMTypeRef)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_function_type_param_types(0usize as LLVMTypeRef)).kind() == ErrorKind::NullHandle);
  assert(raw_block_parent_function(0usize as LLVMBasicBlockRef).is_err());
  raw_dispose_context(context);
}

@test
func raw_builder_null_handles_are_rejected() {
  let null_builder = 0usize as LLVMBuilderRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  let null_value = 0usize as LLVMValueRef;
  let null_type = 0usize as LLVMTypeRef;
  let null_args = 0usize as *raw mut LLVMValueRef;
  let null_context = 0usize as LLVMContextRef;
  assert(raw_builder_insert_block(null_builder).is_null());
  assert(raw_expect_builder_error(raw_create_builder(null_context)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_position_builder_at_end(null_builder, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_position_builder_before(null_builder, null_value)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_clear_insertion_position(null_builder)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_ret_void(null_builder)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_ret(null_builder, null_value)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_br(null_builder, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_cond_br(null_builder, null_value, null_block, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_unreachable(null_builder)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_call(null_builder, null_type, null_value, null_args, 0usize, "call")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_add(null_builder, null_value, null_value, "add")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sub(null_builder, null_value, null_value, "sub")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_mul(null_builder, null_value, null_value, "mul")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sdiv(null_builder, null_value, null_value, "sdiv")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_udiv(null_builder, null_value, null_value, "udiv")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_srem(null_builder, null_value, null_value, "srem")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_urem(null_builder, null_value, null_value, "urem")).kind() == ErrorKind::NullHandle);
  raw_dispose_builder(null_builder);
}
