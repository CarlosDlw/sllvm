// Unit tests for the private type FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

@test
func raw_basic_types_print_expected_spellings() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let void_type = match raw_void_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void type creation must succeed"),
  };
  let int_wire = unsafe { LLVMPrintTypeToString(void_type) };
  let void_text = match take_llvm_message(int_wire) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void type printing must succeed"),
  };
  assert(void_text.as_str() == "void");
  let int32 = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let int32_text = match raw_print_type_to_string(int32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type printing must succeed"),
  };
  assert(int32_text.as_str() == "i32");
  let float_type = match raw_float_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("float type creation must succeed"),
  };
  let float_text = match raw_print_type_to_string(float_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("float type printing must succeed"),
  };
  assert(float_text.as_str() == "float");
  let double_type = match raw_double_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("double type creation must succeed"),
  };
  let double_text = match raw_print_type_to_string(double_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("double type printing must succeed"),
  };
  assert(double_text.as_str() == "double");
  let pointer = match raw_pointer_type(context, 7u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer type creation must succeed"),
  };
  let pointer_text = match raw_print_type_to_string(pointer) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer type printing must succeed"),
  };
  assert(pointer_text.as_str() == "ptr addrspace(7)");
  raw_dispose_context(context);
}

@test
func raw_integer_width_bounds_are_enforced() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  match raw_integer_type(context, 0u32) {
    Result::Ok(_) => panic("zero width must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(message, "integer bit width must be between 1 and 8388608");
        }
        Option::None => panic("the width error must carry its message"),
      }
    }
  }
  match raw_integer_type(context, 8_388_609u32) {
    Result::Ok(_) => panic("oversized width must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
    }
  }
  match raw_integer_type(context, 8_388_608u32) {
    Result::Ok(value) => {
      let text = match raw_print_type_to_string(value) {
        Result::Ok(copy) => copy,
        Result::Err(_) => panic("maximum width printing must succeed"),
      };
      assert(text.as_str() == "i8388608");
    }
    Result::Err(_) => panic("maximum width must be accepted"),
  }
  raw_dispose_context(context);
}

@test
func raw_owner_checks_detect_foreign_and_null_handles() {
  let first = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let second = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let int32 = match raw_integer_type(first, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  match require_type_context(int32, first) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("matching context must be accepted"),
  }
  match require_type_context(int32, second) {
    Result::Ok(_) => panic("foreign context must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::WrongOwner);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(message, "type belongs to a different LLVM context");
        }
        Option::None => panic("the owner error must carry its message"),
      }
    }
  }
  let null_type = 0usize as LLVMTypeRef;
  match require_type_context(null_type, first) {
    Result::Ok(_) => panic("null type must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match require_type_context(int32, 0usize as LLVMContextRef) {
    Result::Ok(_) => panic("null context must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  raw_dispose_context(first);
  raw_dispose_context(second);
}

@test
func raw_validation_helpers_classify_type_categories() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let void_type = match raw_void_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void type creation must succeed"),
  };
  let int32 = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let pointer = match raw_pointer_type(context, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer type creation must succeed"),
  };
  let opaque = match raw_opaque_struct_type(context, "Node") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("opaque struct creation must succeed"),
  };
  let mut empty_params: Vec<LLVMTypeRef> = Vec::<LLVMTypeRef>::new();
  let function = match raw_function_type(int32, empty_params.as_mut_ptr(), 0u32, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let array = match raw_array_type(int32, 2u64) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("array type creation must succeed"),
  };
  assert(!type_is_valid_struct_element(void_type));
  assert(!type_is_valid_struct_element(function));
  assert(type_is_valid_struct_element(opaque));
  assert(type_is_valid_function_return(void_type));
  assert(!type_is_valid_function_return(function));
  assert(type_is_valid_function_param(int32));
  assert(!type_is_valid_function_param(void_type));
  assert(!type_is_valid_function_param(opaque));
  assert(type_is_valid_array_element(int32));
  assert(!type_is_valid_array_element(void_type));
  assert(!type_is_valid_array_element(opaque));
  assert(type_is_valid_vector_element(int32));
  assert(type_is_valid_vector_element(pointer));
  assert(!type_is_valid_vector_element(array));
  assert(!type_is_valid_vector_element(void_type));
  let null_type = 0usize as LLVMTypeRef;
  assert(!type_is_valid_function_return(null_type));
  assert(!type_is_valid_function_param(null_type));
  assert(!type_is_valid_struct_element(null_type));
  assert(!type_is_valid_array_element(null_type));
  assert(!type_is_valid_vector_element(null_type));
  raw_dispose_context(context);
}

@test
func raw_compound_types_print_expected_spellings() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let int32 = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let double_type = match raw_double_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("double type creation must succeed"),
  };
  let opaque = match raw_opaque_struct_type(context, "Node") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("opaque struct creation must succeed"),
  };
  let mut fields: Vec<LLVMTypeRef> = match Vec::<LLVMTypeRef>::try_with_capacity(2usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("field vector allocation must succeed"),
  };
  fields.push(int32);
  fields.push(double_type);
  let struct_type = match raw_struct_type(context, fields.as_mut_ptr(), 2u32, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("struct type creation must succeed"),
  };
  let struct_text = match raw_print_type_to_string(struct_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("struct printing must succeed"),
  };
  assert(struct_text.as_str() == "{ i32, double }");
  let opaque_text = match raw_print_type_to_string(opaque) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("opaque printing must succeed"),
  };
  assert(opaque_text.as_str() == "%Node = type opaque");
  let array = match raw_array_type(int32, 3u64) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("array type creation must succeed"),
  };
  let array_text = match raw_print_type_to_string(array) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("array printing must succeed"),
  };
  assert(array_text.as_str() == "[3 x i32]");
  let vector = match raw_vector_type(int32, 4u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("vector type creation must succeed"),
  };
  let vector_text = match raw_print_type_to_string(vector) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("vector printing must succeed"),
  };
  assert(vector_text.as_str() == "<4 x i32>");
  let mut params: Vec<LLVMTypeRef> = match Vec::<LLVMTypeRef>::try_with_capacity(1usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter vector allocation must succeed"),
  };
  params.push(int32);
  let function = match raw_function_type(int32, params.as_mut_ptr(), 1u32, true) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let function_text = match raw_print_type_to_string(function) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function printing must succeed"),
  };
  assert(function_text.as_str() == "i32 (i32, ...)");
  raw_dispose_context(context);
}

@test
func raw_null_inputs_and_opaque_names_are_rejected() {
  let null_context = 0usize as LLVMContextRef;
  let null_type = 0usize as LLVMTypeRef;
  let null_params = 0usize as *raw mut LLVMTypeRef;
  match raw_void_type(null_context) {
    Result::Ok(_) => panic("null context must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_function_type(null_type, null_params, 0u32, false) {
    Result::Ok(_) => panic("null return type must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_print_type_to_string(null_type) {
    Result::Ok(_) => panic("null type printing must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  match raw_opaque_struct_type(context, "bad\u{0}name") {
    Result::Ok(_) => panic("interior NUL in name must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
    }
  }
  match raw_integer_type(null_context, 32u32) {
    Result::Ok(_) => panic("null context must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  raw_dispose_context(context);
}
