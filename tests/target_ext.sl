// Integration tests for target extension types and their parameters.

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
func unknown_target_ext_types_preserve_parameters() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let i64_type = expect_type(ctx.int64_type());
  let type_params = [i32_type, i64_type];
  let int_params = [7u32, 9u32];
  let target = expect_type(ctx.target_ext_type(
    "unknown.ext",
    &type_params[..],
    &int_params[..],
  ));
  assert_eq!(
    printed(&target).as_str(),
    "target(\"unknown.ext\", i32, i64, 7, 9)",
  );
  assert(target.kind() == TypeKind::TargetExt);
  assert(target.is_target_ext());
  assert(!target.is_vector());
  assert(!target.is_struct());
  assert(!target.is_sized());
  let name = target.target_ext_name().unwrap();
  assert_eq!(name.as_str(), "unknown.ext");
  let queried_types = target.target_ext_type_params().unwrap();
  assert_eq!(queried_types.len(), 2usize);
  assert(queried_types[0].is_same(i32_type));
  assert(queried_types[1].is_same(i64_type));
  let queried_ints = target.target_ext_int_params().unwrap();
  assert_eq!(queried_ints.len(), 2usize);
  assert_eq!(queried_ints[0], 7u32);
  assert_eq!(queried_ints[1], 9u32);
  let again = expect_type(ctx.target_ext_type(
    "unknown.ext",
    &type_params[..],
    &int_params[..],
  ));
  assert(again.is_same(target));
  let different_ints = [7u32, 10u32];
  let different = expect_type(ctx.target_ext_type(
    "unknown.ext",
    &type_params[..],
    &different_ints[..],
  ));
  assert(!different.is_same(target));
  let no_types: [Type; 0] = [];
  let no_ints: [u32; 0] = [];
  let nested = expect_type(ctx.target_ext_type(
    "nested.outer",
    &type_params[..0],
    &no_ints[..],
  ));
  assert_eq!(printed(&nested).as_str(), "target(\"nested.outer\")");
  assert_eq!(nested.target_ext_name().unwrap().as_str(), "nested.outer");
  assert_eq!(nested.target_ext_type_params().unwrap().len(), 0usize);
  assert_eq!(nested.target_ext_int_params().unwrap().len(), 0usize);
  let outer_types = [nested];
  let outer = expect_type(ctx.target_ext_type(
    "wrapper.ext",
    &outer_types[..],
    &no_ints[..],
  ));
  let outer_params = outer.target_ext_type_params().unwrap();
  assert_eq!(outer_params.len(), 1usize);
  assert(outer_params[0].is_same(nested));
  let empty = expect_type(ctx.target_ext_type("", &no_types[..], &no_ints[..]));
  assert_eq!(printed(&empty).as_str(), "target(\"\")");
  let empty_name = empty.target_ext_name().unwrap();
  assert(empty_name.is_empty());
}

@test
func recognized_target_ext_names_enforce_parameter_counts() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let type_params = [i32_type];
  let one_int = [1u32];
  let two_ints = [1u32, 2u32];
  let no_types: [Type; 0] = [];
  let no_ints: [u32; 0] = [];
  let svcount = expect_type(ctx.target_ext_type(
    "aarch64.svcount",
    &no_types[..],
    &no_ints[..],
  ));
  assert(svcount.is_target_ext());
  let barrier = expect_type(ctx.target_ext_type(
    "amdgcn.named.barrier",
    &no_types[..],
    &one_int[..],
  ));
  assert(barrier.is_target_ext());
  let stridemark = expect_type(ctx.target_ext_type(
    "amdgpu.stridemark",
    &no_types[..],
    &no_ints[..],
  ));
  assert(stridemark.is_target_ext());
  let stridemark_one = expect_type(ctx.target_ext_type(
    "amdgpu.stridemark",
    &no_types[..],
    &one_int[..],
  ));
  assert(stridemark_one.is_target_ext());
  let tuple = expect_type(ctx.target_ext_type(
    "riscv.vector.tuple",
    &type_params[..],
    &one_int[..],
  ));
  assert(tuple.is_target_ext());
  let svcount_type = expect_error(ctx.target_ext_type(
    "aarch64.svcount",
    &type_params[..],
    &no_ints[..],
  ));
  assert_invalid_argument(
    svcount_type,
    "target extension type aarch64.svcount must have no parameters",
  );
  let svcount_int = expect_error(ctx.target_ext_type(
    "aarch64.svcount",
    &no_types[..],
    &one_int[..],
  ));
  assert_invalid_argument(
    svcount_int,
    "target extension type aarch64.svcount must have no parameters",
  );
  let tuple_no_int = expect_error(ctx.target_ext_type(
    "riscv.vector.tuple",
    &type_params[..],
    &no_ints[..],
  ));
  assert_invalid_argument(
    tuple_no_int,
    "target extension type riscv.vector.tuple must have one type parameter and one integer parameter",
  );
  let tuple_no_type = expect_error(ctx.target_ext_type(
    "riscv.vector.tuple",
    &no_types[..],
    &one_int[..],
  ));
  assert_invalid_argument(
    tuple_no_type,
    "target extension type riscv.vector.tuple must have one type parameter and one integer parameter",
  );
  let tuple_extra = expect_error(ctx.target_ext_type(
    "riscv.vector.tuple",
    &type_params[..],
    &two_ints[..],
  ));
  assert_invalid_argument(
    tuple_extra,
    "target extension type riscv.vector.tuple must have one type parameter and one integer parameter",
  );
  let barrier_no_int = expect_error(ctx.target_ext_type(
    "amdgcn.named.barrier",
    &no_types[..],
    &no_ints[..],
  ));
  assert_invalid_argument(
    barrier_no_int,
    "target extension type amdgcn.named.barrier must have no type parameters and one integer parameter",
  );
  let barrier_type = expect_error(ctx.target_ext_type(
    "amdgcn.named.barrier",
    &type_params[..],
    &one_int[..],
  ));
  assert_invalid_argument(
    barrier_type,
    "target extension type amdgcn.named.barrier must have no type parameters and one integer parameter",
  );
  let stridemark_many = expect_error(ctx.target_ext_type(
    "amdgpu.stridemark",
    &no_types[..],
    &two_ints[..],
  ));
  assert_invalid_argument(
    stridemark_many,
    "target extension type amdgpu.stridemark must have no type parameters and at most one integer parameter",
  );
  let stridemark_type = expect_error(ctx.target_ext_type(
    "amdgpu.stridemark",
    &type_params[..],
    &no_ints[..],
  ));
  assert_invalid_argument(
    stridemark_type,
    "target extension type amdgpu.stridemark must have no type parameters and at most one integer parameter",
  );
  let unknown = expect_type(ctx.target_ext_type(
    "unknown.ext",
    &type_params[..],
    &two_ints[..],
  ));
  assert(unknown.is_target_ext());
}

@test
func target_ext_queries_and_creation_reject_invalid_inputs() {
  let ctx = context();
  let other = context();
  let i32_type = expect_type(ctx.int32_type());
  let foreign = expect_type(other.int32_type());
  let no_types: [Type; 0] = [];
  let no_ints: [u32; 0] = [];
  let nul_name = expect_error(ctx.target_ext_type(
    "bad\u{0}name",
    &no_types[..],
    &no_ints[..],
  ));
  assert(nul_name.kind() == ErrorKind::NulInString);
  let foreign_types = [foreign];
  let wrong_owner = expect_error(ctx.target_ext_type(
    "unknown.ext",
    &foreign_types[..],
    &no_ints[..],
  ));
  assert(wrong_owner.kind() == ErrorKind::WrongOwner);
  let wrong_name = expect_error(i32_type.target_ext_name());
  assert_invalid_argument(wrong_name, "type is not a target extension type");
  let wrong_types = expect_error(i32_type.target_ext_type_params());
  assert_invalid_argument(wrong_types, "type is not a target extension type");
  let wrong_ints = expect_error(i32_type.target_ext_int_params());
  assert_invalid_argument(wrong_ints, "type is not a target extension type");
  let struct_type = expect_type(ctx.opaque_struct_type("Box"));
  let wrong_struct = expect_error(struct_type.target_ext_name());
  assert_invalid_argument(wrong_struct, "type is not a target extension type");
  let target = expect_type(ctx.target_ext_type(
    "unknown.ext",
    &no_types[..],
    &no_ints[..],
  ));
  assert_eq!(
    printed(&target).as_str(),
    "target(\"unknown.ext\")",
  );
}
