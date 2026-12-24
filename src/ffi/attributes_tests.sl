// Unit tests for the private attribute FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func attributes_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw attribute operation must fail"),
    Result::Err(error) => error,
  }
}

func attributes_expect_attribute(
  result: Result<LLVMAttributeRef, Error>,
) -> LLVMAttributeRef {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the raw attribute operation must succeed"),
  }
}

func attributes_expect_message(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("unexpected raw attribute error kind");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("unexpected raw attribute error message");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

@test
func raw_attributes_cover_creation_queries_and_validation() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  assert(raw_enum_attribute_kind_for_name("nounwind").unwrap() == 45u32);
  assert(raw_enum_attribute_kind_for_name("align").unwrap() == 91u32);
  assert(raw_enum_attribute_kind_for_name("not-a-kind").unwrap() == 0u32);
  assert(raw_enum_attribute_kind_for_name("bad\u{0}name").is_err());

  let nounwind = attributes_expect_attribute(
    raw_create_enum_attribute(context, 45u32, 0u64),
  );
  assert(raw_attribute_is_enum(nounwind));
  assert(!raw_attribute_is_string(nounwind));
  assert(!raw_attribute_is_type(nounwind));
  assert(raw_attribute_enum_kind(nounwind).unwrap() == 45u32);
  assert(raw_attribute_enum_value(nounwind).unwrap() == 0u64);
  assert(!raw_attribute_is_enum(0usize as LLVMAttributeRef));
  assert(!raw_attribute_is_string(0usize as LLVMAttributeRef));
  assert(!raw_attribute_is_type(0usize as LLVMAttributeRef));
  assert(attributes_expect_error(raw_attribute_enum_kind(0usize as LLVMAttributeRef)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_attribute_enum_value(0usize as LLVMAttributeRef)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_attribute_string_key(0usize as LLVMAttributeRef)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_attribute_string_value(0usize as LLVMAttributeRef)).kind() == ErrorKind::NullHandle);

  let aligned = attributes_expect_attribute(
    raw_create_enum_attribute(context, 91u32, 8u64),
  );
  assert(raw_attribute_enum_value(aligned).unwrap() == 8u64);

  let string_attr = attributes_expect_attribute(
    raw_create_string_attribute(context, "target-features", "+sse2"),
  );
  assert(raw_attribute_is_string(string_attr));
  assert(!raw_attribute_is_enum(string_attr));
  assert(raw_attribute_string_key(string_attr).unwrap().as_str() == "target-features");
  assert(raw_attribute_string_value(string_attr).unwrap().as_str() == "+sse2");

  let null_context = 0usize as LLVMContextRef;
  assert(attributes_expect_error(raw_create_enum_attribute(null_context, 45u32, 0u64)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_create_string_attribute(null_context, "k", "v")).kind() == ErrorKind::NullHandle);
  let unknown_kind = attributes_expect_error(
    raw_create_enum_attribute(context, 0u32, 0u64),
  );
  attributes_expect_message(unknown_kind, ErrorKind::InvalidArgument, "unknown enum attribute kind");
  let empty_key = attributes_expect_error(
    raw_create_string_attribute(context, "", "v"),
  );
  attributes_expect_message(empty_key, ErrorKind::InvalidArgument, "string attribute key cannot be empty");
  let nul_key = attributes_expect_error(
    raw_create_string_attribute(context, "a\u{0}b", "v"),
  );
  assert(nul_key.kind() == ErrorKind::NulInString);
  let nul_value = attributes_expect_error(
    raw_create_string_attribute(context, "key", "a\u{0}b"),
  );
  assert(nul_value.kind() == ErrorKind::NulInString);
  raw_dispose_context(context);
}

@test
func raw_function_and_call_site_attributes_attach_query_and_remove() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-attributes") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i32 creation must succeed"),
  };
  let function_type = match raw_function_type(
    i32_type,
    0usize as *raw mut LLVMTypeRef,
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let callee = match raw_add_function(module, context, "callee", function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("callee creation must succeed"),
  };
  let nounwind = attributes_expect_attribute(
    raw_create_enum_attribute(context, 45u32, 0u64),
  );
  let string_attr = attributes_expect_attribute(
    raw_create_string_attribute(context, "custom", "value"),
  );
  let function_index = 4_294_967_295u32;

  match raw_function_add_attribute(callee, function_index, nounwind) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("function attribute add must succeed"),
  }
  match raw_function_add_attribute(callee, function_index, string_attr) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("function string attribute add must succeed"),
  }
  assert(raw_function_attribute_count(callee, function_index).unwrap() == 2usize);
  assert(raw_function_attribute_count(callee, 1u32).unwrap() == 0usize);
  match raw_function_attribute_at(callee, function_index, 0usize).unwrap() {
    Option::Some(attribute) => assert(!attribute.is_null()),
    Option::None => panic("first function attribute must exist"),
  }
  match raw_function_attribute_at(callee, function_index, 99usize).unwrap() {
    Option::Some(_) => panic("out-of-range offset must be absent"),
    Option::None => {}
  }
  assert(raw_function_enum_attribute(callee, function_index, 45u32).unwrap().is_some());
  assert(raw_function_enum_attribute(callee, function_index, 5u32).unwrap().is_none());
  let found_string = raw_function_string_attribute(callee, function_index, "custom").unwrap();
  match found_string {
    Option::Some(attribute) => {
      assert(raw_attribute_string_value(attribute).unwrap().as_str() == "value");
    }
    Option::None => panic("string attribute must exist"),
  }
  assert(raw_function_string_attribute(callee, function_index, "missing").unwrap().is_none());
  assert(attributes_expect_error(raw_function_string_attribute(callee, function_index, "")).kind() == ErrorKind::InvalidArgument);
  assert(raw_function_remove_enum_attribute(callee, function_index, 45u32).is_ok());
  assert(raw_function_attribute_count(callee, function_index).unwrap() == 1usize);
  assert(raw_function_remove_string_attribute(callee, function_index, "custom").is_ok());
  assert(raw_function_attribute_count(callee, function_index).unwrap() == 0usize);
  assert(raw_function_remove_enum_attribute(callee, function_index, 45u32).is_ok());
  assert(raw_function_remove_string_attribute(callee, function_index, "custom").is_ok());

  let caller = match raw_add_function(module, context, "caller", function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("caller creation must succeed"),
  };
  let entry = match raw_append_basic_block(context, caller, "entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("entry creation must succeed"),
  };
  let builder = match raw_create_builder(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  match raw_position_builder_at_end(builder, entry) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("builder positioning must succeed"),
  };
  let no_args = 0usize as *raw mut LLVMValueRef;
  let call = match raw_build_call(builder, function_type, callee, no_args, 0usize, "call") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("call construction must succeed"),
  };
  let zeroext = attributes_expect_attribute(
    raw_create_enum_attribute(context, 84u32, 0u64),
  );
  assert(raw_call_site_add_attribute(call, 0u32, zeroext).is_ok());
  assert(raw_call_site_add_attribute(call, function_index, string_attr).is_ok());
  assert(raw_call_site_attribute_count(call, 0u32).unwrap() == 1usize);
  assert(raw_call_site_attribute_count(call, function_index).unwrap() == 1usize);
  match raw_call_site_attribute_at(call, 0u32, 0usize).unwrap() {
    Option::Some(_) => {}
    Option::None => panic("call return attribute must exist"),
  }
  assert(raw_call_site_attribute_at(call, 0u32, 5usize).unwrap().is_none());
  assert(raw_call_site_enum_attribute(call, 0u32, 84u32).unwrap().is_some());
  assert(raw_call_site_enum_attribute(call, 0u32, 45u32).unwrap().is_none());
  assert(raw_call_site_string_attribute(call, function_index, "custom").unwrap().is_some());
  assert(raw_call_site_string_attribute(call, function_index, "missing").unwrap().is_none());
  assert(raw_call_site_remove_enum_attribute(call, 0u32, 84u32).is_ok());
  assert(raw_call_site_remove_string_attribute(call, function_index, "custom").is_ok());
  assert(raw_call_site_attribute_count(call, 0u32).unwrap() == 0usize);
  assert(raw_call_site_attribute_count(call, function_index).unwrap() == 0usize);
  assert(raw_build_ret(builder, call).is_ok());

  let null_function = 0usize as LLVMValueRef;
  let null_attribute = 0usize as LLVMAttributeRef;
  assert(attributes_expect_error(raw_function_add_attribute(null_function, 0u32, nounwind)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_function_add_attribute(callee, 0u32, null_attribute)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_function_attribute_count(null_function, 0u32)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_function_attribute_at(null_function, 0u32, 0usize)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_function_enum_attribute(null_function, 0u32, 45u32)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_function_string_attribute(null_function, 0u32, "k")).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_function_remove_enum_attribute(null_function, 0u32, 45u32)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_function_remove_string_attribute(null_function, 0u32, "k")).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_call_site_add_attribute(null_function, 0u32, nounwind)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_call_site_attribute_count(null_function, 0u32)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_call_site_attribute_at(null_function, 0u32, 0usize)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_call_site_enum_attribute(null_function, 0u32, 45u32)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_call_site_string_attribute(null_function, 0u32, "k")).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_call_site_remove_enum_attribute(null_function, 0u32, 45u32)).kind() == ErrorKind::NullHandle);
  assert(attributes_expect_error(raw_call_site_remove_string_attribute(null_function, 0u32, "k")).kind() == ErrorKind::NullHandle);

  raw_dispose_builder(builder);
  raw_dispose_module(module);
  raw_dispose_context(context);
}
