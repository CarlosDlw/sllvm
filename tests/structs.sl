// Integration tests for named struct lookup, struct queries, and bodies.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Type;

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

func expect_name(result: Result<Option<String>, Error>) -> String {
  match result {
    Result::Ok(Option::Some(name)) => name,
    Result::Ok(Option::None) => panic("the struct must have a name"),
    Result::Err(_) => panic("the name query must succeed"),
  }
}

func expect_named<'ctx>(
  result: Result<Option<Type<'ctx>>, Error>,
) -> Type<'ctx> {
  match result {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("the named type must exist"),
    Result::Err(_) => panic("the named lookup must succeed"),
  }
}

func expect_missing<'ctx>(result: Result<Option<Type<'ctx>>, Error>) {
  match result {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("the named type must be absent"),
    Result::Err(_) => panic("the named lookup must succeed"),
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
func named_structs_support_body_queries_and_named_lookup() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let double_type = expect_type(ctx.double_type());
  let pointer = expect_type(ctx.pointer_type());
  let node = expect_type(ctx.opaque_struct_type("Node"));
  assert_eq!(expect_name(node.struct_name()).as_str(), "Node");
  assert(node.struct_is_opaque().unwrap());
  assert(!node.struct_is_literal().unwrap());
  assert(!node.struct_is_packed().unwrap());
  assert_eq!(node.struct_element_count().unwrap(), 0usize);
  assert_eq!(node.struct_element_types().unwrap().len(), 0usize);
  let empty_bounds = expect_error(node.struct_element_type(0usize));
  assert_invalid_argument(empty_bounds, "struct element index 0 is out of bounds");
  let found = expect_named(ctx.named_type("Node"));
  assert(found.is_same(node));
  expect_missing(ctx.named_type("Missing"));
  let duplicate = expect_type(ctx.opaque_struct_type("Node"));
  assert_eq!(expect_name(duplicate.struct_name()).as_str(), "Node.0");
  let found_duplicate = expect_named(ctx.named_type("Node.0"));
  assert(found_duplicate.is_same(duplicate));
  let first = expect_named(ctx.named_type("Node"));
  assert(first.is_same(node));
  let fields = [i32_type, double_type];
  node.set_struct_body(&fields[..], false).unwrap();
  assert_eq!(printed(&node).as_str(), "%Node = type { i32, double }");
  assert(!node.struct_is_opaque().unwrap());
  assert(!node.struct_is_packed().unwrap());
  assert_eq!(node.struct_element_count().unwrap(), 2usize);
  let queried = node.struct_element_types().unwrap();
  assert_eq!(queried.len(), 2usize);
  assert(queried[0].is_same(i32_type));
  assert(queried[1].is_same(double_type));
  assert(node.struct_element_type(0usize).unwrap().is_same(i32_type));
  assert(node.struct_element_type(1usize).unwrap().is_same(double_type));
  let bounds = expect_error(node.struct_element_type(2usize));
  assert_invalid_argument(bounds, "struct element index 2 is out of bounds");
  let lookup_after_body = expect_named(ctx.named_type("Node"));
  assert(lookup_after_body.is_same(node));
  let packed_fields = [pointer];
  node.set_struct_body(&packed_fields[..], true).unwrap();
  assert_eq!(printed(&node).as_str(), "%Node = type <{ ptr }>");
  assert(node.struct_is_packed().unwrap());
  assert_eq!(node.struct_element_count().unwrap(), 1usize);
  assert(node.struct_element_type(0usize).unwrap().is_same(pointer));
  let unpacked = expect_error(node.set_struct_body(&fields[..], false));
  assert_invalid_argument(unpacked, "packed struct cannot become unpacked");
  assert(node.struct_is_packed().unwrap());
  assert_eq!(printed(&node).as_str(), "%Node = type <{ ptr }>");
  let empty: [Type; 0] = [];
  node.set_struct_body(&empty[..], true).unwrap();
  assert_eq!(printed(&node).as_str(), "%Node = type <{}>");
  assert(!node.struct_is_opaque().unwrap());
  assert(node.struct_is_packed().unwrap());
  assert_eq!(node.struct_element_count().unwrap(), 0usize);
}

@test
func literal_struct_queries_and_wrong_kind_errors_are_explicit() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let double_type = expect_type(ctx.double_type());
  let fields = [i32_type, double_type];
  let literal = expect_type(ctx.struct_type(&fields[..], true));
  assert_eq!(printed(&literal).as_str(), "<{ i32, double }>");
  assert(literal.struct_is_literal().unwrap());
  assert(!literal.struct_is_opaque().unwrap());
  assert(literal.struct_is_packed().unwrap());
  match literal.struct_name() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("literal struct must have no name"),
    Result::Err(_) => panic("literal struct name query must succeed"),
  }
  assert_eq!(literal.struct_element_count().unwrap(), 2usize);
  let queries = literal.struct_element_types().unwrap();
  assert_eq!(queries.len(), 2usize);
  assert(queries[0].is_same(i32_type));
  assert(queries[1].is_same(double_type));
  let bounds = expect_error(literal.struct_element_type(2usize));
  assert_invalid_argument(bounds, "struct element index 2 is out of bounds");
  let no_fields: [Type; 0] = [];
  let empty = expect_type(ctx.struct_type(&no_fields[..], false));
  assert(empty.struct_is_literal().unwrap());
  assert_eq!(empty.struct_element_count().unwrap(), 0usize);
  let empty_bounds = expect_error(empty.struct_element_type(0usize));
  assert_invalid_argument(empty_bounds, "struct element index 0 is out of bounds");
  let not_struct = expect_error(i32_type.struct_name());
  assert_invalid_argument(not_struct, "type is not a struct type");
  let not_count = expect_error(i32_type.struct_element_count());
  assert_invalid_argument(not_count, "type is not a struct type");
  let not_types = expect_error(i32_type.struct_element_types());
  assert_invalid_argument(not_types, "type is not a struct type");
  let not_element = expect_error(i32_type.struct_element_type(0usize));
  assert_invalid_argument(not_element, "type is not a struct type");
  let not_packed = expect_error(i32_type.struct_is_packed());
  assert_invalid_argument(not_packed, "type is not a struct type");
  let not_opaque = expect_error(i32_type.struct_is_opaque());
  assert_invalid_argument(not_opaque, "type is not a struct type");
  let not_literal = expect_error(i32_type.struct_is_literal());
  assert_invalid_argument(not_literal, "type is not a struct type");
  let literal_body = expect_error(literal.set_struct_body(&fields[..], false));
  assert_invalid_argument(
    literal_body,
    "struct body can only be set on an identified struct",
  );
  let kind_body = expect_error(i32_type.set_struct_body(&fields[..], false));
  assert_invalid_argument(kind_body, "type is not a struct type");
}

@test
func set_struct_body_validates_fields_recursion_and_contexts() {
  let ctx = context();
  let other = context();
  let i32_type = expect_type(ctx.int32_type());
  let void_type = expect_type(ctx.void_type());
  let pointer = expect_type(ctx.pointer_type());
  let foreign = expect_type(other.int64_type());
  let node = expect_type(ctx.opaque_struct_type("Node"));
  let invalid_fields = [i32_type, void_type];
  let invalid = expect_error(node.set_struct_body(&invalid_fields[..], false));
  assert_invalid_argument(
    invalid,
    "struct element type at index 1 is invalid",
  );
  assert(node.struct_is_opaque().unwrap());
  let foreign_fields = [i32_type, foreign];
  let wrong = expect_error(node.set_struct_body(&foreign_fields[..], false));
  assert(wrong.kind() == ErrorKind::WrongOwner);
  assert(node.struct_is_opaque().unwrap());
  let direct_fields = [node];
  let direct = expect_error(node.set_struct_body(&direct_fields[..], false));
  assert_invalid_argument(direct, "struct body would be recursive");
  let wrapper_fields = [node];
  let wrapper = expect_type(ctx.struct_type(&wrapper_fields[..], false));
  let nested_fields = [wrapper];
  let nested = expect_error(node.set_struct_body(&nested_fields[..], false));
  assert_invalid_argument(nested, "struct body would be recursive");
  assert(node.struct_is_opaque().unwrap());
  let pointer_fields = [pointer];
  node.set_struct_body(&pointer_fields[..], false).unwrap();
  assert_eq!(printed(&node).as_str(), "%Node = type { ptr }");
  assert(!node.struct_is_opaque().unwrap());
  assert_eq!(node.struct_element_count().unwrap(), 1usize);
  let a = expect_type(ctx.opaque_struct_type("A"));
  let b = expect_type(ctx.opaque_struct_type("B"));
  let b_fields = [a];
  b.set_struct_body(&b_fields[..], false).unwrap();
  let a_fields = [b];
  let indirect = expect_error(a.set_struct_body(&a_fields[..], false));
  assert_invalid_argument(indirect, "struct body would be recursive");
  assert(a.struct_is_opaque().unwrap());
  b.set_struct_body(&pointer_fields[..], false).unwrap();
  a.set_struct_body(&a_fields[..], false).unwrap();
  assert(!a.struct_is_opaque().unwrap());
  assert_eq!(a.struct_element_count().unwrap(), 1usize);
  assert(a.struct_element_type(0usize).unwrap().is_same(b));
  let old_fields = [i32_type];
  node.set_struct_body(&old_fields[..], false).unwrap();
  let bad_fields = [void_type];
  let preserved = expect_error(node.set_struct_body(&bad_fields[..], false));
  assert_invalid_argument(
    preserved,
    "struct element type at index 0 is invalid",
  );
  assert_eq!(node.struct_element_count().unwrap(), 1usize);
  assert(node.struct_element_type(0usize).unwrap().is_same(i32_type));
  let recursive_after_body = expect_error(node.set_struct_body(&direct_fields[..], false));
  assert_invalid_argument(recursive_after_body, "struct body would be recursive");
  assert(node.struct_element_type(0usize).unwrap().is_same(i32_type));
  let plain = expect_type(ctx.opaque_struct_type("Plain"));
  plain.set_struct_body(&old_fields[..], false).unwrap();
  let empty: [Type; 0] = [];
  plain.set_struct_body(&empty[..], false).unwrap();
  assert_eq!(printed(&plain).as_str(), "%Plain = type {}");
  assert(!plain.struct_is_packed().unwrap());
  assert(!plain.struct_is_opaque().unwrap());
  let nul_lookup = expect_error(ctx.named_type("a\u{0}b"));
  assert(nul_lookup.kind() == ErrorKind::NulInString);
  let empty_named = expect_type(ctx.opaque_struct_type(""));
  match empty_named.struct_name() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("empty named struct must have no name"),
    Result::Err(_) => panic("empty named struct name query must succeed"),
  }
  expect_missing(ctx.named_type(""));
  empty_named.set_struct_body(&old_fields[..], false).unwrap();
  assert(!empty_named.struct_is_opaque().unwrap());
  assert_eq!(empty_named.struct_element_count().unwrap(), 1usize);
  let other_node = expect_type(other.opaque_struct_type("Node"));
  let ctx_found = expect_named(ctx.named_type("Node"));
  let other_found = expect_named(other.named_type("Node"));
  assert(ctx_found.is_same(node));
  assert(other_found.is_same(other_node));
  assert(!ctx_found.is_same(other_found));
  expect_missing(other.named_type("Node.0"));
}
