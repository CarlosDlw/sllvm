// Unit tests for the private type-query FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

@test
func raw_scalar_types_and_queries_cover_new_kinds() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let cases: [LLVMTypeRef; 10] = [
    match raw_half_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("half type creation must succeed"),
    },
    match raw_bfloat_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("bfloat type creation must succeed"),
    },
    match raw_x86_fp80_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("x86_fp80 type creation must succeed"),
    },
    match raw_fp128_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("fp128 type creation must succeed"),
    },
    match raw_ppc_fp128_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("ppc_fp128 type creation must succeed"),
    },
    match raw_byte_type(context, 16u32) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("byte type creation must succeed"),
    },
    match raw_label_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("label type creation must succeed"),
    },
    match raw_metadata_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("metadata type creation must succeed"),
    },
    match raw_token_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("token type creation must succeed"),
    },
    match raw_x86_amx_type(context) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("x86_amx type creation must succeed"),
    },
  ];
  let expected: [*str; 10] = [
    "half",
    "bfloat",
    "x86_fp80",
    "fp128",
    "ppc_fp128",
    "b16",
    "label",
    "metadata",
    "token",
    "x86_amx",
  ];
  let expected_codes: [u32; 10] = [
    KIND_HALF,
    KIND_BFLOAT,
    KIND_X86_FP80,
    KIND_FP128,
    KIND_PPC_FP128,
    KIND_BYTE,
    KIND_LABEL,
    KIND_METADATA,
    KIND_TOKEN,
    19u32,
  ];
  let mut index = 0usize;
  while index < 10usize {
    let printed = match raw_print_type_to_string(cases[index]) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("scalar type printing must succeed"),
    };
    assert_eq!(printed.as_str(), expected[index]);
    assert_eq!(type_kind(cases[index]), expected_codes[index]);
    index += 1usize;
  }
  match raw_byte_bit_width(cases[5]) {
    Result::Ok(width) => assert_eq!(width, 16u32),
    Result::Err(_) => panic("byte width query must succeed"),
  }
  match raw_integer_bit_width(cases[0]) {
    Result::Ok(_) => panic("half is not an integer type"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert_eq!(message, "type is not an integer type"),
        Option::None => panic("the kind error must carry its message"),
      }
    }
  }
  raw_dispose_context(context);
}

@test
func raw_byte_width_bounds_are_enforced() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  match raw_byte_type(context, 0u32) {
    Result::Ok(_) => panic("zero byte width must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(message, "byte bit width must be between 1 and 8388608");
        }
        Option::None => panic("the width error must carry its message"),
      }
    }
  }
  match raw_byte_type(context, 8_388_609u32) {
    Result::Ok(_) => panic("oversized byte width must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
    }
  }
  match raw_byte_type(context, 8_388_608u32) {
    Result::Ok(value) => match raw_byte_bit_width(value) {
      Result::Ok(width) => assert_eq!(width, 8_388_608u32),
      Result::Err(_) => panic("maximum byte width query must succeed"),
    },
    Result::Err(_) => panic("maximum byte width must be accepted"),
  }
  raw_dispose_context(context);
}

@test
func raw_shape_queries_return_expected_values() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let int32 = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let pointer = match raw_pointer_type(context, 7u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer type creation must succeed"),
  };
  match raw_pointer_address_space(pointer) {
    Result::Ok(space) => assert_eq!(space, 7u32),
    Result::Err(_) => panic("pointer address-space query must succeed"),
  }
  let array = match raw_array_type(int32, 4_294_967_296u64) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("array type creation must succeed"),
  };
  match raw_array_length(array) {
    Result::Ok(length) => assert_eq!(length, 4_294_967_296u64),
    Result::Err(_) => panic("array length query must succeed"),
  }
  let element = match raw_element_type(array) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("array element query must succeed"),
  };
  assert(element as usize == int32 as usize);
  let vector = match raw_vector_type(int32, 4u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("vector type creation must succeed"),
  };
  match raw_vector_length(vector) {
    Result::Ok(length) => assert_eq!(length, 4u32),
    Result::Err(_) => panic("vector length query must succeed"),
  }
  let mut params = match Vec::<LLVMTypeRef>::try_with_capacity(2usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter allocation must succeed"),
  };
  params.push(int32);
  params.push(pointer);
  let function = match raw_function_type(int32, params.as_mut_ptr(), 2u32, true) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let return_type = match raw_function_type_return_type(function) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function return query must succeed"),
  };
  assert(return_type as usize == int32 as usize);
  match raw_function_type_param_count(function) {
    Result::Ok(count) => assert_eq!(count, 2usize),
    Result::Err(_) => panic("function parameter count query must succeed"),
  }
  match raw_function_type_is_vararg(function) {
    Result::Ok(vararg) => assert(vararg),
    Result::Err(_) => panic("function vararg query must succeed"),
  }
  raw_dispose_context(context);
}

@test
func raw_query_wrong_kinds_and_null_handles_return_errors() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let int32 = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let null_type = 0usize as LLVMTypeRef;
  match raw_integer_bit_width(null_type) {
    Result::Ok(_) => panic("null type must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_byte_bit_width(int32) {
    Result::Ok(_) => panic("integer is not a byte type"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert_eq!(message, "type is not a byte type"),
        Option::None => panic("the byte error must carry its message"),
      }
    }
  }
  match raw_pointer_address_space(int32) {
    Result::Ok(_) => panic("integer is not a pointer type"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert_eq!(message, "type is not a pointer type"),
        Option::None => panic("the pointer error must carry its message"),
      }
    }
  }
  match raw_element_type(int32) {
    Result::Ok(_) => panic("integer has no element type"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(message, "type is not an array or vector type");
        }
        Option::None => panic("the element error must carry its message"),
      }
    }
  }
  match raw_array_length(int32) {
    Result::Ok(_) => panic("integer is not an array type"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert_eq!(message, "type is not an array type"),
        Option::None => panic("the array error must carry its message"),
      }
    }
  }
  match raw_vector_length(int32) {
    Result::Ok(_) => panic("integer is not a vector type"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert_eq!(message, "type is not a vector type"),
        Option::None => panic("the vector error must carry its message"),
      }
    }
  }
  match raw_function_type_return_type(int32) {
    Result::Ok(_) => panic("integer is not a function type"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert_eq!(message, "type is not a function type"),
        Option::None => panic("the function error must carry its message"),
      }
    }
  }
  raw_dispose_context(context);
}
