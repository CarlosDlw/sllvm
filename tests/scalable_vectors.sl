// Integration tests for scalable vector types. They use only the public API.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Type;
use sllvm::TypeKind;

func context() -> Context {
  match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type construction must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func printed(value: *Type) -> String {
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
func scalable_vector_types_have_expected_shape_and_queries() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let scalable = expect_type(ctx.scalable_vector_type(i32_type, 4u32));
  assert_eq!(printed(&scalable).as_str(), "<vscale x 4 x i32>");
  assert(scalable.kind() == TypeKind::ScalableVector);
  assert(scalable.is_vector());
  assert(scalable.is_scalable_vector());
  assert(scalable.is_sized());
  assert(!scalable.is_array());
  assert(!scalable.is_struct());
  assert_eq!(scalable.vector_length().unwrap(), 4u32);
  let element = scalable.element_type().unwrap();
  assert(element.is_same(i32_type));
  let again = expect_type(ctx.scalable_vector_type(i32_type, 4u32));
  assert(again.is_same(scalable));
  let fixed = expect_type(ctx.vector_type(i32_type, 4u32));
  assert(!fixed.is_scalable_vector());
  assert(fixed.is_vector());
  assert_eq!(printed(&fixed).as_str(), "<4 x i32>");
  assert(!fixed.is_same(scalable));
  let byte16 = expect_type(ctx.byte_type(16u32));
  let scalable_byte = expect_type(ctx.scalable_vector_type(byte16, 2u32));
  assert_eq!(printed(&scalable_byte).as_str(), "<vscale x 2 x b16>");
  let array = expect_type(ctx.array_type(scalable, 2u64));
  assert_eq!(printed(&array).as_str(), "[2 x <vscale x 4 x i32>]");
  assert(array.is_sized());
  let array_element = array.element_type().unwrap();
  assert(array_element.is_same(scalable));
  let fields = [scalable];
  let literal = expect_type(ctx.struct_type(&fields[..], false));
  assert_eq!(printed(&literal).as_str(), "{ <vscale x 4 x i32> }");
  let void_type = expect_type(ctx.void_type());
  let params = [scalable];
  let function = expect_type(ctx.function_type(void_type, &params[..], false));
  assert_eq!(printed(&function).as_str(), "void (<vscale x 4 x i32>)");
  let param_types = function.function_param_types().unwrap();
  assert_eq!(param_types.len(), 1usize);
  assert(param_types[0].is_same(scalable));
}

@test
func scalable_vector_creation_checks_count_element_and_context() {
  let ctx = context();
  let other = context();
  let i32_type = expect_type(ctx.int32_type());
  let void_type = expect_type(ctx.void_type());
  let pointer = expect_type(ctx.pointer_type());
  let float_type = expect_type(ctx.float_type());
  let zero = expect_error(ctx.scalable_vector_type(i32_type, 0u32));
  assert_invalid_argument(
    zero,
    "vector element count must be greater than zero",
  );
  let zero_fixed = expect_error(ctx.vector_type(i32_type, 0u32));
  assert_invalid_argument(
    zero_fixed,
    "vector element count must be greater than zero",
  );
  let invalid = expect_error(ctx.scalable_vector_type(void_type, 4u32));
  assert_invalid_argument(
    invalid,
    "vector element type must be an integer, floating-point, pointer, or byte type",
  );
  let empty: [Type; 0] = [];
  let function = expect_type(ctx.function_type(
    i32_type,
    &empty[..],
    false,
  ));
  let invalid_function = expect_error(ctx.scalable_vector_type(function, 4u32));
  assert_invalid_argument(
    invalid_function,
    "vector element type must be an integer, floating-point, pointer, or byte type",
  );
  let foreign = expect_type(other.int32_type());
  let wrong_owner = expect_error(ctx.scalable_vector_type(foreign, 4u32));
  let wrong_owner_kind = wrong_owner.kind();
  assert(wrong_owner_kind == ErrorKind::WrongOwner);
  let pointer_vector = expect_type(ctx.scalable_vector_type(pointer, 8u32));
  assert_eq!(printed(&pointer_vector).as_str(), "<vscale x 8 x ptr>");
  let float_vector = expect_type(ctx.scalable_vector_type(float_type, 4u32));
  assert_eq!(printed(&float_vector).as_str(), "<vscale x 4 x float>");
}
