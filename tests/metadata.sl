// Integration tests for metadata strings, nodes, metadata values, and
// context ownership.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Metadata;
use sllvm::MetadataKind;
use sllvm::MetadataValue;
use sllvm::ValueKind;

func context() -> Context {
  match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func expect_metadata<'ctx>(result: Result<Metadata<'ctx>, Error>) -> Metadata<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata construction must succeed"),
  }
}

func expect_metadata_value<'ctx>(
  result: Result<MetadataValue<'ctx>, Error>,
) -> MetadataValue<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata value construction must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string query must succeed"),
  }
}

@test
func metadata_strings_roundtrip_bytes_and_values() {
  let ctx = context();
  let first = expect_metadata(ctx.md_string("hello"));
  assert(!first.context().should_discard_value_names());
  let second = expect_metadata(ctx.md_string("hello"));
  assert(first.is_same(second));
  let other = expect_metadata(ctx.md_string("world"));
  assert(!first.is_same(other));

  let value = expect_metadata_value(first.as_value());
  assert(value.kind() == ValueKind::MetadataAsValue);
  let bytes = value.string_bytes().unwrap().unwrap();
  assert_eq!(bytes.len(), 5usize);
  assert_eq!(bytes[0], 104u8);
  let text = value.string().unwrap().unwrap();
  assert_eq!(text.as_str(), "hello");
  assert(value.node_operands().unwrap().is_none());
  let metadata = expect_metadata(value.as_metadata());
  assert(metadata.is_same(first));
  let printed = expect_string(value.print_to_string());
  assert(printed.contains("hello"));
  let same_value = expect_metadata_value(ctx.metadata_as_value(first));
  assert(value.is_same(same_value));
  assert(same_value.is_same(value));

  let embedded = expect_metadata(ctx.md_string("a\u{0}b"));
  let embedded_value = expect_metadata_value(embedded.as_value());
  let embedded_bytes = embedded_value.string_bytes().unwrap().unwrap();
  assert_eq!(embedded_bytes.len(), 3usize);
  assert_eq!(embedded_bytes[1], 0u8);
  let embedded_text = embedded_value.string().unwrap().unwrap();
  assert_eq!(embedded_text.as_str(), "a\u{0}b");

  let empty = expect_metadata(ctx.md_string(""));
  let empty_value = expect_metadata_value(empty.as_value());
  let empty_bytes = empty_value.string_bytes().unwrap().unwrap();
  assert_eq!(empty_bytes.len(), 0usize);
  assert_eq!(empty_value.string().unwrap().unwrap().as_str(), "");
}

@test
func metadata_nodes_expose_operands_and_print() {
  let ctx = context();
  let left = expect_metadata(ctx.md_string("left"));
  let right = expect_metadata(ctx.md_string("right"));
  let operands = [left, right];
  let node = expect_metadata(ctx.md_node(&operands[..]));
  let node_again = expect_metadata(ctx.md_node(&operands[..]));
  assert(node.is_same(node_again));
  let value = expect_metadata_value(node.as_value());
  assert(value.kind() == ValueKind::MetadataAsValue);
  assert(value.string_bytes().unwrap().is_none());
  assert(value.string().unwrap().is_none());
  match value.node_operands().unwrap() {
    Option::Some(items) => {
      assert_eq!(items.len(), 2usize);
      match items[0].string() {
        Result::Ok(Option::Some(text)) => assert_eq!(text.as_str(), "left"),
        Result::Ok(Option::None) => panic("operand must be a string"),
        Result::Err(_) => panic("operand string query must succeed"),
      }
      match items[1].string() {
        Result::Ok(Option::Some(text)) => assert_eq!(text.as_str(), "right"),
        Result::Ok(Option::None) => panic("operand must be a string"),
        Result::Err(_) => panic("operand string query must succeed"),
      }
    }
    Option::None => panic("a metadata node must have operands"),
  }
  let printed = expect_string(value.print_to_string());
  assert(printed.contains("left"));

  let empty_operands: [Metadata; 0] = [];
  let empty_node = expect_metadata(ctx.md_node(&empty_operands[..]));
  let empty_value = expect_metadata_value(empty_node.as_value());
  match empty_value.node_operands().unwrap() {
    Option::Some(items) => assert_eq!(items.len(), 0usize),
    Option::None => panic("an empty metadata node must be a node"),
  }
  let direct = expect_metadata_value(ctx.metadata_as_value(node));
  assert(direct.is_same(value));
  assert(expect_metadata(direct.as_metadata()).is_same(node));
}

@test
func metadata_ownership_errors_are_typed() {
  let ctx = context();
  let other_ctx = context();
  let foreign = expect_metadata(other_ctx.md_string("foreign"));
  let operands = [foreign];
  let node_error = expect_error(ctx.md_node(&operands[..]));
  assert(node_error.kind() == ErrorKind::WrongOwner);
  match node_error.message() {
    Option::Some(message) => assert_eq!(message, "metadata belongs to a different LLVM context"),
    Option::None => panic("the error must carry its message"),
  }
  let value_error = expect_error(ctx.metadata_as_value(foreign));
  assert(value_error.kind() == ErrorKind::WrongOwner);
  match value_error.message() {
    Option::Some(message) => assert_eq!(message, "metadata belongs to a different LLVM context"),
    Option::None => panic("the error must carry its message"),
  }
  let foreign_value = expect_metadata_value(other_ctx.metadata_as_value(foreign));
  assert(foreign_value.is_same(foreign_value));
}

@test
func metadata_kinds_and_tuple_queries_work() {
  let ctx = context();
  let text = expect_metadata(ctx.md_string("hello"));
  assert(text.kind() == MetadataKind::MDString);
  assert_eq!(text.kind().code(), 0u32);
  assert_eq!(text.kind().name(), "MDString");
  assert(text.node_operands().unwrap().is_none());
  assert(text.operand_count().unwrap().is_none());
  assert_eq!(text.string_bytes().unwrap().unwrap().len(), 5usize);
  assert_eq!(text.string().unwrap().unwrap().as_str(), "hello");
  assert(expect_string(text.print_to_string()).contains("hello"));
  let not_node = expect_error(text.operand(0usize));
  assert(not_node.kind() == ErrorKind::InvalidArgument);
  match not_node.message() {
    Option::Some(message) => assert_eq!(message, "metadata is not a node"),
    Option::None => panic("the error must carry its message"),
  }

  let left = expect_metadata(ctx.md_string("left"));
  let right = expect_metadata(ctx.md_string("right"));
  let operands = [left, right];
  let tuple = expect_metadata(ctx.md_tuple(&operands[..]));
  let node = expect_metadata(ctx.md_node(&operands[..]));
  assert(tuple.is_same(node));
  assert(tuple.kind() == MetadataKind::MDTuple);
  assert_eq!(tuple.kind().code(), 4u32);
  assert_eq!(tuple.kind().name(), "MDTuple");
  assert_eq!(tuple.operand_count().unwrap().unwrap(), 2usize);
  assert(expect_metadata(tuple.operand(0usize)).string().unwrap().unwrap().as_str() == "left");
  assert(expect_metadata(tuple.operand(1usize)).string().unwrap().unwrap().as_str() == "right");
  match tuple.node_operands().unwrap() {
    Option::Some(items) => assert_eq!(items.len(), 2usize),
    Option::None => panic("a tuple must expose operands"),
  }
  let bounds = expect_error(tuple.operand(2usize));
  assert(bounds.kind() == ErrorKind::InvalidArgument);
  match bounds.message() {
    Option::Some(message) => assert_eq!(message, "metadata operand index 2 is out of bounds"),
    Option::None => panic("the error must carry its message"),
  }
  let printed = expect_string(tuple.print_to_string());
  assert(printed.contains("left"));
  assert(printed.contains("right"));

  let nested_operands = [tuple, left];
  let nested = expect_metadata(ctx.md_tuple(&nested_operands[..]));
  assert(nested.kind() == MetadataKind::MDTuple);
  let first = expect_metadata(nested.operand(0usize));
  assert(first.is_same(tuple));
  assert(first.kind() == MetadataKind::MDTuple);
  let empty_operands: [Metadata; 0] = [];
  let empty = expect_metadata(ctx.md_tuple(&empty_operands[..]));
  assert(empty.kind() == MetadataKind::MDTuple);
  assert_eq!(empty.operand_count().unwrap().unwrap(), 0usize);
  assert(empty.node_operands().unwrap().unwrap().len() == 0usize);

  let unknown = MetadataKind::Unknown(99u32);
  assert_eq!(unknown.code(), 99u32);
  assert_eq!(unknown.name(), "Unknown");
  assert(unknown == MetadataKind::Unknown(99u32));
  assert(unknown != MetadataKind::MDString);
  assert(MetadataKind::DIFixedPointType.code() == 37u32);
  assert_eq!(MetadataKind::DIFixedPointType.name(), "DIFixedPointType");
  assert_eq!(MetadataKind::DICompileUnit.name(), "DICompileUnit");
}

@test
func metadata_kind_ids_validate_names() {
  let ctx = context();
  let tbaa = match ctx.metadata_kind_id("tbaa") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata kind lookup must succeed"),
  };
  let tbaa_again = match ctx.metadata_kind_id("tbaa") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata kind lookup must succeed"),
  };
  assert_eq!(tbaa, tbaa_again);
  let range = match ctx.metadata_kind_id("range") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata kind lookup must succeed"),
  };
  assert(tbaa != range);
  let empty = expect_error(ctx.metadata_kind_id(""));
  assert(empty.kind() == ErrorKind::InvalidArgument);
  match empty.message() {
    Option::Some(message) => assert_eq!(message, "metadata kind name must not be empty"),
    Option::None => panic("the error must carry its message"),
  }
  let bang = expect_error(ctx.metadata_kind_id("!tbaa"));
  assert(bang.kind() == ErrorKind::InvalidArgument);
  match bang.message() {
    Option::Some(message) => assert_eq!(message, "metadata kind name must not start with '!'"),
    Option::None => panic("the error must carry its message"),
  }
  let nul = expect_error(ctx.metadata_kind_id("ta\u{0}ba"));
  assert(nul.kind() == ErrorKind::NulInString);
}
