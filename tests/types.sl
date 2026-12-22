// Integration tests for the public type constructors and type handle safety.
// They use only the public sllvm API.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Type;

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type construction must succeed"),
  }
}

func expect_type_error<'ctx>(result: Result<Type<'ctx>, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("type construction must fail"),
    Result::Err(error) => error,
  }
}

func printed<'ctx>(value: *Type<'ctx>) -> String {
  match value.print_to_string() {
    Result::Ok(text) => text,
    Result::Err(_) => panic("type printing must succeed"),
  }
}

func assert_invalid_argument(error: Error, expected: *str) {
  let kind = error.kind();
  assert(kind == ErrorKind::InvalidArgument);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func scalar_types_print_expected_spellings() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let void_type = expect_type(context.void_type());
  assert_eq!(printed(&void_type).as_str(), "void");
  let int1 = expect_type(context.int1_type());
  assert_eq!(printed(&int1).as_str(), "i1");
  let int8 = expect_type(context.int8_type());
  assert_eq!(printed(&int8).as_str(), "i8");
  let int16 = expect_type(context.int16_type());
  assert_eq!(printed(&int16).as_str(), "i16");
  let int32 = expect_type(context.int32_type());
  assert_eq!(printed(&int32).as_str(), "i32");
  let int64 = expect_type(context.int64_type());
  assert_eq!(printed(&int64).as_str(), "i64");
  let int128 = expect_type(context.int128_type());
  assert_eq!(printed(&int128).as_str(), "i128");
  let odd = expect_type(context.int_type(7u32));
  assert_eq!(printed(&odd).as_str(), "i7");
  let wide = expect_type(context.int_type(24u32));
  assert_eq!(printed(&wide).as_str(), "i24");
  let widest = expect_type(context.int_type(8_388_608u32));
  assert_eq!(printed(&widest).as_str(), "i8388608");
  let float_type = expect_type(context.float_type());
  assert_eq!(printed(&float_type).as_str(), "float");
  let double_type = expect_type(context.double_type());
  assert_eq!(printed(&double_type).as_str(), "double");
}

@test
func pointer_types_include_address_spaces() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let default_pointer = expect_type(context.pointer_type());
  assert_eq!(printed(&default_pointer).as_str(), "ptr");
  let zero_space = expect_type(context.pointer_type_with_address_space(0u32));
  assert_eq!(printed(&zero_space).as_str(), "ptr");
  assert(default_pointer.is_same(zero_space));
  let addrspace5 = expect_type(context.pointer_type_with_address_space(5u32));
  assert_eq!(printed(&addrspace5).as_str(), "ptr addrspace(5)");
  assert(!default_pointer.is_same(addrspace5));
}

@test
func function_types_support_parameters_and_varargs() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let void_type = expect_type(context.void_type());
  let params = [i32_type, pointer_type];
  let function = expect_type(context.function_type(
    i32_type,
    &params[..],
    false,
  ));
  assert_eq!(printed(&function).as_str(), "i32 (i32, ptr)");
  let vararg = expect_type(context.function_type(
    i32_type,
    &params[..],
    true,
  ));
  assert_eq!(printed(&vararg).as_str(), "i32 (i32, ptr, ...)");
  let empty_params: [Type; 0] = [];
  let void_function = expect_type(context.function_type(
    void_type,
    &empty_params[..],
    false,
  ));
  assert_eq!(printed(&void_function).as_str(), "void ()");
  let field_types = [i32_type, pointer_type];
  let struct_type = expect_type(context.struct_type(&field_types[..], false));
  let struct_params = [struct_type];
  let struct_function = expect_type(context.function_type(
    void_type,
    &struct_params[..],
    false,
  ));
  assert_eq!(printed(&struct_function).as_str(), "void ({ i32, ptr })");
}

@test
func struct_types_cover_literal_packed_empty_and_opaque() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = expect_type(context.int32_type());
  let double_type = expect_type(context.double_type());
  let fields = [i32_type, double_type];
  let literal = expect_type(context.struct_type(&fields[..], false));
  assert_eq!(printed(&literal).as_str(), "{ i32, double }");
  let packed = expect_type(context.struct_type(&fields[..], true));
  assert_eq!(printed(&packed).as_str(), "<{ i32, double }>");
  let empty_fields: [Type; 0] = [];
  let empty = expect_type(context.struct_type(&empty_fields[..], false));
  assert_eq!(printed(&empty).as_str(), "{}");
  let node = expect_type(context.opaque_struct_type("Node"));
  assert_eq!(printed(&node).as_str(), "%Node = type opaque");
  let node_again = expect_type(context.opaque_struct_type("Node"));
  assert_eq!(printed(&node_again).as_str(), "%Node.0 = type opaque");
  assert(!node.is_same(node_again));
  let opaque_fields = [node];
  let wrapping = expect_type(context.struct_type(&opaque_fields[..], false));
  assert_eq!(printed(&wrapping).as_str(), "{ %Node }");
}

@test
func array_and_vector_types_print_expected_spellings() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = expect_type(context.int32_type());
  let float_type = expect_type(context.float_type());
  let pointer_type = expect_type(context.pointer_type());
  let array = expect_type(context.array_type(i32_type, 4u64));
  assert_eq!(printed(&array).as_str(), "[4 x i32]");
  let empty_array = expect_type(context.array_type(i32_type, 0u64));
  assert_eq!(printed(&empty_array).as_str(), "[0 x i32]");
  let vector = expect_type(context.vector_type(i32_type, 4u32));
  assert_eq!(printed(&vector).as_str(), "<4 x i32>");
  let float_vector = expect_type(context.vector_type(float_type, 2u32));
  assert_eq!(printed(&float_vector).as_str(), "<2 x float>");
  let pointer_vector = expect_type(context.vector_type(pointer_type, 1u32));
  assert_eq!(printed(&pointer_vector).as_str(), "<1 x ptr>");
  let array_of_structs = expect_type(context.array_type(array, 2u64));
  assert_eq!(printed(&array_of_structs).as_str(), "[2 x [4 x i32]]");
}

@test
func type_identity_is_context_uniqued() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let first = expect_type(context.int32_type());
  let second = expect_type(context.int_type(32u32));
  assert(first.is_same(second));
  let other = expect_type(context.int64_type());
  assert(!first.is_same(other));
  let copied = first;
  assert(first.is_same(copied));
  let cloned = first.clone();
  assert(first.is_same(cloned));
  let owner = cloned.context();
  assert(!owner.should_discard_value_names());
  assert_eq!(printed(&first).as_str(), "i32");
}

@test
func invalid_integer_widths_return_typed_errors() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let zero = expect_type_error(context.int_type(0u32));
  assert_invalid_argument(
    zero,
    "integer bit width must be between 1 and 8388608",
  );
  let too_wide = expect_type_error(context.int_type(8_388_609u32));
  assert_invalid_argument(
    too_wide,
    "integer bit width must be between 1 and 8388608",
  );
  let still_usable = expect_type(context.int32_type());
  assert_eq!(printed(&still_usable).as_str(), "i32");
}

@test
func invalid_element_and_parameter_types_return_typed_errors() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let empty: [Type; 0] = [];
  let function = expect_type(context.function_type(
    i32_type,
    &empty[..],
    false,
  ));
  let opaque = expect_type(context.opaque_struct_type("Opaque"));
  let array = expect_type(context.array_type(i32_type, 2u64));
  let array_element_error = expect_type_error(context.array_type(void_type, 1u64));
  assert_invalid_argument(
    array_element_error,
    "array element type must be sized",
  );
  let opaque_array_error = expect_type_error(context.array_type(opaque, 1u64));
  assert_invalid_argument(
    opaque_array_error,
    "array element type must be sized",
  );
  let zero_vector_error = expect_type_error(context.vector_type(i32_type, 0u32));
  assert_invalid_argument(
    zero_vector_error,
    "vector element count must be greater than zero",
  );
  let array_vector_error = expect_type_error(context.vector_type(array, 2u32));
  assert_invalid_argument(
    array_vector_error,
    "vector element type must be an integer, floating-point, pointer, or byte type",
  );
  let return_error = expect_type_error(context.function_type(
    function,
    &empty[..],
    false,
  ));
  assert_invalid_argument(return_error, "function return type is invalid");
  let void_params = [void_type];
  let void_param_error = expect_type_error(context.function_type(
    i32_type,
    &void_params[..],
    false,
  ));
  assert_invalid_argument(
    void_param_error,
    "function parameter type at index 0 is invalid",
  );
  let opaque_params = [opaque];
  let opaque_param_error = expect_type_error(context.function_type(
    i32_type,
    &opaque_params[..],
    false,
  ));
  assert_invalid_argument(
    opaque_param_error,
    "function parameter type at index 0 is invalid",
  );
  let valid_params = [pointer_type];
  let valid_function = expect_type(context.function_type(
    i32_type,
    &valid_params[..],
    false,
  ));
  assert_eq!(printed(&valid_function).as_str(), "i32 (ptr)");
}

@test
func invalid_struct_fields_return_typed_errors() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let empty: [Type; 0] = [];
  let function = expect_type(context.function_type(
    i32_type,
    &empty[..],
    false,
  ));
  let void_fields = [void_type];
  let first_error = expect_type_error(context.struct_type(
    &void_fields[..],
    false,
  ));
  assert_invalid_argument(
    first_error,
    "struct element type at index 0 is invalid",
  );
  let mixed_fields = [i32_type, function];
  let second_error = expect_type_error(context.struct_type(
    &mixed_fields[..],
    false,
  ));
  assert_invalid_argument(
    second_error,
    "struct element type at index 1 is invalid",
  );
}

@test
func opaque_struct_names_reject_interior_nul() {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let error = expect_type_error(context.opaque_struct_type("bad\u{0}name"));
  let kind = error.kind();
  assert(kind == ErrorKind::NulInString);
  match error.message() {
    Option::Some(message) => {
      assert_eq!(message, "interior zero byte at position 3");
    }
    Option::None => panic("the NUL error must carry its position"),
  }
}

@test
func cross_context_type_misuse_returns_wrong_owner() {
  let first = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let second = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let first_i32 = expect_type(first.int32_type());
  let second_i32 = expect_type(second.int32_type());
  assert(!first_i32.is_same(second_i32));
  let empty: [Type; 0] = [];
  let result = second.function_type(first_i32, &empty[..], false);
  match result {
    Result::Ok(_) => panic("a type from another context must be rejected"),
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
  let array_result = first.array_type(second_i32, 1u64);
  match array_result {
    Result::Ok(_) => panic("a foreign array element must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::WrongOwner);
    }
  }
  let foreign_fields = [first_i32];
  let struct_error = expect_type_error(second.struct_type(
    &foreign_fields[..],
    false,
  ));
  let struct_kind = struct_error.kind();
  assert(struct_kind == ErrorKind::WrongOwner);
  let vector_error = expect_type_error(second.vector_type(first_i32, 2u32));
  let vector_kind = vector_error.kind();
  assert(vector_kind == ErrorKind::WrongOwner);
}
