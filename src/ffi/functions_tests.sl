// Unit tests for the private function and parameter FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func raw_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw operation must fail"),
    Result::Err(error) => error,
  }
}

func raw_expect_function(
  module: LLVMModuleRef,
  context: LLVMContextRef,
  name: *str,
  function_type: LLVMTypeRef,
) -> LLVMValueRef {
  match raw_add_function(module, context, name, function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

@test
func raw_function_creation_lookup_and_names_work() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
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
  let module = match raw_create_module(context, "raw-functions") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let function = raw_expect_function(module, context, "first", function_type);
  let name = match raw_get_value_name(function) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function name read must succeed"),
  };
  assert(name.as_str() == "first");
  assert(raw_function_count(module) == 1usize);
  assert(raw_function_is_declaration(function));
  assert(raw_function_param_count(function) == 0usize);
  let at_zero = raw_function_at(module, 0usize);
  assert((at_zero as usize) == (function as usize));
  assert(raw_function_at(module, 1usize).is_null());
  match raw_named_function(module, "first") {
    Result::Ok(Option::Some(found)) => {
      assert((found as usize) == (function as usize));
    }
    Result::Ok(Option::None) => panic("named function must be found"),
    Result::Err(_) => panic("named function lookup must succeed"),
  }
  match raw_named_function(module, "missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing function must not be found"),
    Result::Err(_) => panic("missing lookup must not fail"),
  }
  let duplicate = raw_expect_function(module, context, "first", function_type);
  let duplicate_name = match raw_get_value_name(duplicate) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("duplicate name read must succeed"),
  };
  assert(duplicate_name.as_str() == "first.1");
  assert(raw_function_count(module) == 2usize);
  let renamed = match raw_set_value_name(duplicate, "renamed") {
    Result::Ok(_) => duplicate,
    Result::Err(_) => panic("function rename must succeed"),
  };
  let renamed_name = match raw_get_value_name(renamed) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("renamed function read must succeed"),
  };
  assert(renamed_name.as_str() == "renamed");
  let function_type_read = match raw_function_type_of(function) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type read must succeed"),
  };
  let type_text = match raw_print_type_to_string(function_type_read) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type printing must succeed"),
  };
  assert(type_text.as_str() == "i32 ()");
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_function_parameters_round_trip() {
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
  let mut params = match Vec::<LLVMTypeRef>::try_with_capacity(2usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter vector allocation must succeed"),
  };
  params.push(i32_type);
  params.push(pointer_type);
  let function_type = match raw_function_type(
    i32_type,
    params.as_mut_ptr(),
    2u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-params") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let function = raw_expect_function(module, context, "with-params", function_type);
  assert(raw_function_param_count(function) == 2usize);
  let first = match raw_function_param(function, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("first parameter read must succeed"),
  };
  let second = match raw_function_param(function, 1u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("second parameter read must succeed"),
  };
  let first_name = match raw_get_value_name(first) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter name read must succeed"),
  };
  assert(first_name.as_str() == "");
  match raw_set_value_name(first, "left") {
    Result::Ok(_) => {}
    Result::Err(_) => panic("parameter rename must succeed"),
  }
  let renamed = match raw_get_value_name(first) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("renamed parameter read must succeed"),
  };
  assert(renamed.as_str() == "left");
  let first_type = match raw_value_type(first) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter type read must succeed"),
  };
  let first_text = match raw_print_type_to_string(first_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter type printing must succeed"),
  };
  assert(first_text.as_str() == "i32");
  let second_type = match raw_value_type(second) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter type read must succeed"),
  };
  let second_text = match raw_print_type_to_string(second_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter type printing must succeed"),
  };
  assert(second_text.as_str() == "ptr");
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_function_invalid_inputs_return_typed_errors() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let other_context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let foreign_i32 = match raw_integer_type(other_context, 32u32) {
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
  let foreign_type = match raw_function_type(
    foreign_i32,
    empty_params.as_mut_ptr(),
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign function type creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-function-errors") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let not_function = raw_expect_error(raw_add_function(
    module,
    context,
    "bad",
    i32_type,
  ));
  let not_function_kind = not_function.kind();
  assert(not_function_kind == ErrorKind::InvalidArgument);
  match not_function.message() {
    Option::Some(message) => assert_eq!(message, "type is not a function type"),
    Option::None => panic("the kind error must carry its message"),
  }
  let wrong_owner = raw_expect_error(raw_add_function(
    module,
    context,
    "bad",
    foreign_type,
  ));
  let wrong_owner_kind = wrong_owner.kind();
  assert(wrong_owner_kind == ErrorKind::WrongOwner);
  let nul_name = raw_expect_error(raw_add_function(
    module,
    context,
    "bad\u{0}name",
    function_type,
  ));
  let nul_name_kind = nul_name.kind();
  assert(nul_name_kind == ErrorKind::NulInString);
  match raw_named_function(module, "bad\u{0}name") {
    Result::Ok(_) => panic("NUL in lookup name must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
    }
  }
  match raw_add_function(0usize as LLVMModuleRef, context, "x", function_type) {
    Result::Ok(_) => panic("null module must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  let null_function = 0usize as LLVMValueRef;
  match raw_function_type_of(null_function) {
    Result::Ok(_) => panic("null function must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_get_value_name(null_function) {
    Result::Ok(_) => panic("null value name must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  raw_dispose_module(module);
  raw_dispose_context(other_context);
  raw_dispose_context(context);
}
