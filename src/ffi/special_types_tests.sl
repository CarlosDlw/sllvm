// Unit tests for the private scalable-vector and target-extension wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func raw_special_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw operation must fail"),
    Result::Err(error) => error,
  }
}

func raw_special_assert_invalid(error: Error, expected: *str) {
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
func raw_scalable_vector_creation_and_queries_work() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let void_type = match raw_void_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void type creation must succeed"),
  };
  let scalable = match raw_scalable_vector_type(i32_type, 4u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("scalable vector creation must succeed"),
  };
  let printable = match raw_print_type_to_string(scalable) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("scalable vector printing must succeed"),
  };
  assert(printable.as_str() == "<vscale x 4 x i32>");
  assert(type_kind(scalable) == KIND_SCALABLE_VECTOR);
  assert(type_is_vector(scalable));
  assert(type_is_sized(scalable));
  match raw_vector_length(scalable) {
    Result::Ok(length) => assert_eq!(length, 4u32),
    Result::Err(_) => panic("scalable vector length must succeed"),
  }
  let element = match raw_element_type(scalable) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("scalable vector element must succeed"),
  };
  assert(element as usize == i32_type as usize);
  let again = match raw_scalable_vector_type(i32_type, 4u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("scalable vector recreation must succeed"),
  };
  assert(again as usize == scalable as usize);
  let zero = raw_special_expect_error(raw_scalable_vector_type(i32_type, 0u32));
  raw_special_assert_invalid(zero, "vector element count must be greater than zero");
  let invalid = raw_special_expect_error(raw_scalable_vector_type(void_type, 4u32));
  raw_special_assert_invalid(
    invalid,
    "vector element type must be an integer, floating-point, pointer, or byte type",
  );
  let null = raw_special_expect_error(raw_scalable_vector_type(
    0usize as LLVMTypeRef,
    4u32,
  ));
  assert(null.kind() == ErrorKind::NullHandle);
  raw_dispose_context(context);
}

@test
func raw_target_ext_parameters_and_queries_work() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let i64_type = match raw_integer_type(context, 64u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let mut type_params = [i32_type, i64_type];
  let int_params = [7u32, 9u32];
  let empty_ints: [u32; 0] = [];
  let target = match raw_target_ext_type(
    context,
    "unknown.ext",
    &mut type_params[0] as *raw mut LLVMTypeRef,
    2u32,
    &int_params[..],
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target extension creation must succeed"),
  };
  let printable = match raw_print_type_to_string(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target extension printing must succeed"),
  };
  assert(printable.as_str() == "target(\"unknown.ext\", i32, i64, 7, 9)");
  assert(type_kind(target) == KIND_TARGET_EXT);
  assert(type_is_target_ext(target));
  match raw_target_ext_name(target) {
    Result::Ok(name) => assert(name.as_str() == "unknown.ext"),
    Result::Err(_) => panic("target extension name query must succeed"),
  }
  let raw_types = match raw_target_ext_type_params(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target extension type params must succeed"),
  };
  assert_eq!(raw_types.len(), 2usize);
  assert(raw_types[0] as usize == i32_type as usize);
  assert(raw_types[1] as usize == i64_type as usize);
  let raw_ints = match raw_target_ext_int_params(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target extension int params must succeed"),
  };
  assert_eq!(raw_ints.len(), 2usize);
  assert_eq!(raw_ints[0], 7u32);
  assert_eq!(raw_ints[1], 9u32);
  let empty = match raw_target_ext_type(
    context,
    "",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &empty_ints[..],
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("empty target extension creation must succeed"),
  };
  let empty_text = match raw_print_type_to_string(empty) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("empty target extension printing must succeed"),
  };
  assert(empty_text.as_str() == "target(\"\")");
  match raw_target_ext_name(empty) {
    Result::Ok(name) => assert(name.is_empty()),
    Result::Err(_) => panic("empty target extension name query must succeed"),
  }
  let wrong_name = raw_special_expect_error(raw_target_ext_name(i32_type));
  raw_special_assert_invalid(wrong_name, "type is not a target extension type");
  let wrong_types = raw_special_expect_error(raw_target_ext_type_params(i32_type));
  raw_special_assert_invalid(wrong_types, "type is not a target extension type");
  let wrong_ints = raw_special_expect_error(raw_target_ext_int_params(i32_type));
  raw_special_assert_invalid(wrong_ints, "type is not a target extension type");
  let null_context = raw_special_expect_error(raw_target_ext_type(
    0usize as LLVMContextRef,
    "x",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &empty_ints[..],
  ));
  assert(null_context.kind() == ErrorKind::NullHandle);
  raw_dispose_context(context);
}

@test
func raw_target_ext_recognized_names_enforce_parameter_rules() {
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
  let foreign = match raw_integer_type(other, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign integer creation must succeed"),
  };
  let mut types = [i32_type];
  let one_int = [1u32];
  let two_ints = [1u32, 2u32];
  let empty_ints: [u32; 0] = [];
  let svcount = match raw_target_ext_type(
    context,
    "aarch64.svcount",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &empty_ints[..],
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("svcount creation must succeed"),
  };
  assert(type_is_target_ext(svcount));
  let barrier = match raw_target_ext_type(
    context,
    "amdgcn.named.barrier",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &one_int[..],
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("named barrier creation must succeed"),
  };
  assert(type_is_target_ext(barrier));
  let stridemark = match raw_target_ext_type(
    context,
    "amdgpu.stridemark",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &empty_ints[..],
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("stridemark creation must succeed"),
  };
  assert(type_is_target_ext(stridemark));
  let tuple = match raw_target_ext_type(
    context,
    "riscv.vector.tuple",
    &mut types[0] as *raw mut LLVMTypeRef,
    1u32,
    &one_int[..],
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("riscv tuple creation must succeed"),
  };
  assert(type_is_target_ext(tuple));
  let svcount_extra = raw_special_expect_error(raw_target_ext_type(
    context,
    "aarch64.svcount",
    &mut types[0] as *raw mut LLVMTypeRef,
    1u32,
    &empty_ints[..],
  ));
  raw_special_assert_invalid(
    svcount_extra,
    "target extension type aarch64.svcount must have no parameters",
  );
  let svcount_int = raw_special_expect_error(raw_target_ext_type(
    context,
    "aarch64.svcount",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &one_int[..],
  ));
  raw_special_assert_invalid(
    svcount_int,
    "target extension type aarch64.svcount must have no parameters",
  );
  let tuple_missing_int = raw_special_expect_error(raw_target_ext_type(
    context,
    "riscv.vector.tuple",
    &mut types[0] as *raw mut LLVMTypeRef,
    1u32,
    &empty_ints[..],
  ));
  raw_special_assert_invalid(
    tuple_missing_int,
    "target extension type riscv.vector.tuple must have one type parameter and one integer parameter",
  );
  let tuple_missing_type = raw_special_expect_error(raw_target_ext_type(
    context,
    "riscv.vector.tuple",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &one_int[..],
  ));
  raw_special_assert_invalid(
    tuple_missing_type,
    "target extension type riscv.vector.tuple must have one type parameter and one integer parameter",
  );
  let barrier_missing_int = raw_special_expect_error(raw_target_ext_type(
    context,
    "amdgcn.named.barrier",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &empty_ints[..],
  ));
  raw_special_assert_invalid(
    barrier_missing_int,
    "target extension type amdgcn.named.barrier must have no type parameters and one integer parameter",
  );
  let stridemark_many = raw_special_expect_error(raw_target_ext_type(
    context,
    "amdgpu.stridemark",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &two_ints[..],
  ));
  raw_special_assert_invalid(
    stridemark_many,
    "target extension type amdgpu.stridemark must have no type parameters and at most one integer parameter",
  );
  let stridemark_type = raw_special_expect_error(raw_target_ext_type(
    context,
    "amdgpu.stridemark",
    &mut types[0] as *raw mut LLVMTypeRef,
    1u32,
    &empty_ints[..],
  ));
  raw_special_assert_invalid(
    stridemark_type,
    "target extension type amdgpu.stridemark must have no type parameters and at most one integer parameter",
  );
  let null_array = raw_special_expect_error(raw_target_ext_type(
    context,
    "unknown.ext",
    0usize as *raw mut LLVMTypeRef,
    1u32,
    &empty_ints[..],
  ));
  raw_special_assert_invalid(
    null_array,
    "target extension type parameter array is null",
  );
  let mut foreign_types = [foreign];
  let foreign_error = raw_special_expect_error(raw_target_ext_type(
    context,
    "unknown.ext",
    &mut foreign_types[0] as *raw mut LLVMTypeRef,
    1u32,
    &empty_ints[..],
  ));
  assert(foreign_error.kind() == ErrorKind::WrongOwner);
  let nul_error = raw_special_expect_error(raw_target_ext_type(
    context,
    "bad\u{0}name",
    0usize as *raw mut LLVMTypeRef,
    0u32,
    &empty_ints[..],
  ));
  assert(nul_error.kind() == ErrorKind::NulInString);
  raw_dispose_context(other);
  raw_dispose_context(context);
}
