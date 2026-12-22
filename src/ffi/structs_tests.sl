// Unit tests for the private named-lookup and struct FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func raw_struct_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw operation must fail"),
    Result::Err(error) => error,
  }
}

func raw_struct_assert_invalid(error: Error, expected: *str) {
  let kind = error.kind();
  if kind != ErrorKind::InvalidArgument {
    panic("expected an InvalidArgument error");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("unexpected error message");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

@test
func raw_struct_queries_cover_literal_and_named_structs() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let double_type = match raw_double_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("double type creation must succeed"),
  };
  let mut literal_fields: Vec<LLVMTypeRef> = Vec::<LLVMTypeRef>::new();
  literal_fields.push(i32_type);
  literal_fields.push(double_type);
  let literal = match raw_struct_type(
    context,
    literal_fields.as_mut_ptr(),
    2u32,
    true,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("literal struct creation must succeed"),
  };
  assert(type_is_struct(literal));
  match raw_struct_is_literal(literal) {
    Result::Ok(flag) => assert(flag),
    Result::Err(_) => panic("literal query must succeed"),
  }
  match raw_struct_is_opaque(literal) {
    Result::Ok(flag) => assert(!flag),
    Result::Err(_) => panic("opaque query must succeed"),
  }
  match raw_struct_is_packed(literal) {
    Result::Ok(flag) => assert(flag),
    Result::Err(_) => panic("packed query must succeed"),
  }
  match raw_struct_name(literal) {
    Result::Ok(Option::Some(_)) => panic("literal struct must have no name"),
    Result::Ok(Option::None) => {}
    Result::Err(_) => panic("literal struct name query must succeed"),
  }
  match raw_struct_element_count(literal) {
    Result::Ok(count) => assert_eq!(count, 2usize),
    Result::Err(_) => panic("element count must succeed"),
  }
  let fields = match raw_struct_element_types(literal) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("element types must succeed"),
  };
  assert_eq!(fields.len(), 2usize);
  assert(fields[0] as usize == i32_type as usize);
  assert(fields[1] as usize == double_type as usize);
  let second = match raw_struct_element_type(literal, 1usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("element type must succeed"),
  };
  assert(second as usize == double_type as usize);
  let bound = raw_struct_expect_error(raw_struct_element_type(literal, 2usize));
  raw_struct_assert_invalid(
    bound,
    "struct element index 2 is out of bounds",
  );
  let wrong_count = raw_struct_expect_error(raw_struct_element_count(i32_type));
  raw_struct_assert_invalid(wrong_count, "type is not a struct type");
  let wrong_name = raw_struct_expect_error(raw_struct_name(i32_type));
  raw_struct_assert_invalid(wrong_name, "type is not a struct type");
  let named = match raw_opaque_struct_type(context, "Node") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("named struct creation must succeed"),
  };
  match raw_struct_name(named) {
    Result::Ok(Option::Some(name)) => assert(name.as_str() == "Node"),
    Result::Ok(Option::None) => panic("named struct must have a name"),
    Result::Err(_) => panic("named struct name query must succeed"),
  }
  match raw_struct_is_opaque(named) {
    Result::Ok(flag) => assert(flag),
    Result::Err(_) => panic("named opaque query must succeed"),
  }
  let found = match raw_named_type(context, "Node") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("named lookup must find Node"),
    Result::Err(_) => panic("named lookup must succeed"),
  };
  assert(found as usize == named as usize);
  match raw_named_type(context, "Missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing lookup must be empty"),
    Result::Err(_) => panic("missing lookup must succeed"),
  }
  let mut body_fields = [double_type];
  match raw_struct_set_body(
    named,
    &mut body_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("named struct body must be set"),
  }
  match raw_struct_is_opaque(named) {
    Result::Ok(flag) => assert(!flag),
    Result::Err(_) => panic("named opaque query must succeed"),
  }
  match raw_struct_element_count(named) {
    Result::Ok(count) => assert_eq!(count, 1usize),
    Result::Err(_) => panic("named element count must succeed"),
  }
  raw_dispose_context(context);
}

@test
func raw_struct_set_body_validates_fields_and_recursion() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let other = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("second context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let void_type = match raw_void_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void type creation must succeed"),
  };
  let pointer = match raw_pointer_type(context, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer creation must succeed"),
  };
  let foreign = match raw_integer_type(other, 64u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign integer creation must succeed"),
  };
  let named = match raw_opaque_struct_type(context, "Node") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("named struct creation must succeed"),
  };
  let literal = match raw_struct_type(context, 0usize as *raw mut LLVMTypeRef, 0u32, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("empty literal creation must succeed"),
  };
  let literal_error = raw_struct_expect_error(raw_struct_set_body(
    literal,
    0usize as *raw mut LLVMTypeRef,
    0u32,
    false,
  ));
  raw_struct_assert_invalid(
    literal_error,
    "struct body can only be set on an identified struct",
  );
  let kind_error = raw_struct_expect_error(raw_struct_set_body(
    i32_type,
    0usize as *raw mut LLVMTypeRef,
    0u32,
    false,
  ));
  raw_struct_assert_invalid(kind_error, "type is not a struct type");
  let null_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    0usize as *raw mut LLVMTypeRef,
    1u32,
    false,
  ));
  raw_struct_assert_invalid(null_error, "struct element array is null");
  let mut null_fields = [0usize as LLVMTypeRef];
  let null_field_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    &mut null_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ));
  assert(null_field_error.kind() == ErrorKind::NullHandle);
  let mut foreign_fields = [foreign];
  let foreign_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    &mut foreign_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ));
  assert(foreign_error.kind() == ErrorKind::WrongOwner);
  let mut invalid_fields = [i32_type, void_type];
  let invalid_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    &mut invalid_fields[0] as *raw mut LLVMTypeRef,
    2u32,
    false,
  ));
  raw_struct_assert_invalid(
    invalid_error,
    "struct element type at index 1 is invalid",
  );
  let mut recursive_fields = [named];
  let recursive_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    &mut recursive_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ));
  raw_struct_assert_invalid(recursive_error, "struct body would be recursive");
  let mut wrapper_fields = [named];
  let wrapper = match raw_struct_type(
    context,
    &mut wrapper_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("wrapper struct creation must succeed"),
  };
  match raw_type_contains_type(wrapper, named) {
    Result::Ok(flag) => assert(flag),
    Result::Err(_) => panic("containment query must succeed"),
  }
  match raw_type_contains_type(pointer, named) {
    Result::Ok(flag) => assert(!flag),
    Result::Err(_) => panic("pointer containment query must succeed"),
  }
  let mut indirect_fields = [wrapper];
  let indirect_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    &mut indirect_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ));
  raw_struct_assert_invalid(indirect_error, "struct body would be recursive");
  let mut pointer_fields = [pointer];
  match raw_struct_set_body(
    named,
    &mut pointer_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    true,
  ) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("pointer-to-self body must be allowed"),
  }
  match raw_struct_is_packed(named) {
    Result::Ok(flag) => assert(flag),
    Result::Err(_) => panic("packed query must succeed"),
  }
  let mut old_fields = [i32_type];
  let unpacked_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    &mut old_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ));
  raw_struct_assert_invalid(
    unpacked_error,
    "packed struct cannot become unpacked",
  );
  match raw_struct_is_packed(named) {
    Result::Ok(flag) => assert(flag),
    Result::Err(_) => panic("packed query must succeed"),
  }
  match raw_struct_set_body(
    named,
    &mut old_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    true,
  ) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("packed body replacement must succeed"),
  }
  let mut bad_fields = [void_type];
  let preserved_error = raw_struct_expect_error(raw_struct_set_body(
    named,
    &mut bad_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    true,
  ));
  raw_struct_assert_invalid(
    preserved_error,
    "struct element type at index 0 is invalid",
  );
  match raw_struct_element_count(named) {
    Result::Ok(count) => assert_eq!(count, 1usize),
    Result::Err(_) => panic("preserved body count must succeed"),
  }
  match raw_struct_element_type(named, 0usize) {
    Result::Ok(field) => assert(field as usize == i32_type as usize),
    Result::Err(_) => panic("preserved body element must succeed"),
  }
  match raw_struct_set_body(named, 0usize as *raw mut LLVMTypeRef, 0u32, true) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("packed body clearing must succeed"),
  }
  match raw_struct_element_count(named) {
    Result::Ok(count) => assert_eq!(count, 0usize),
    Result::Err(_) => panic("cleared body count must succeed"),
  }
  match raw_struct_is_opaque(named) {
    Result::Ok(flag) => assert(!flag),
    Result::Err(_) => panic("cleared body opaque query must succeed"),
  }
  match raw_struct_is_packed(named) {
    Result::Ok(flag) => assert(flag),
    Result::Err(_) => panic("packed query must succeed"),
  }
  let unpacked_named = match raw_opaque_struct_type(context, "Plain") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("plain struct creation must succeed"),
  };
  match raw_struct_set_body(
    unpacked_named,
    &mut old_fields[0] as *raw mut LLVMTypeRef,
    1u32,
    false,
  ) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("unpacked body must be set"),
  }
  match raw_struct_set_body(unpacked_named, 0usize as *raw mut LLVMTypeRef, 0u32, false) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("unpacked body clearing must succeed"),
  }
  match raw_struct_is_packed(unpacked_named) {
    Result::Ok(flag) => assert(!flag),
    Result::Err(_) => panic("unpacked query must succeed"),
  }
  let null_name_error = raw_struct_expect_error(raw_named_type(context, "bad\u{0}name"));
  assert(null_name_error.kind() == ErrorKind::NulInString);
  raw_dispose_context(other);
  raw_dispose_context(context);
}
