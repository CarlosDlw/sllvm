// Integration tests for named metadata lookup, insertion, iteration, and
// operand appends.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Metadata;
use sllvm::Module;
use sllvm::NamedMetadata;

func expect_context() -> Context {
  match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func expect_module<'ctx>(result: Result<Module<'ctx>, Error>) -> Module<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  }
}

func expect_metadata<'ctx>(result: Result<Metadata<'ctx>, Error>) -> Metadata<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata creation must succeed"),
  }
}

func expect_named<'m, 'ctx>(
  result: Result<NamedMetadata<'m, 'ctx>, Error>,
) -> NamedMetadata<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("named metadata creation must succeed"),
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("string query must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("operation must fail"),
    Result::Err(error) => error,
  }
}

func assert_invalid(error: Error, expected: *str) {
  assert(error.kind() == ErrorKind::InvalidArgument);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func named_metadata_creation_lookup_and_operands_work() {
  let ctx = expect_context();
  let mut module = expect_module(Module::new(&ctx, "named-metadata"));
  assert(module.named_metadata("missing").unwrap().is_none());
  assert(module.named_metadata_operands("missing").unwrap().is_none());
  assert(module.named_metadata_first().unwrap().is_none());
  assert(module.named_metadata_last().unwrap().is_none());

  let first = expect_named(module.named_metadata_or_insert("sllvm.first"));
  let duplicate = expect_named(module.named_metadata_or_insert("sllvm.first"));
  assert(first.is_same(duplicate));
  assert_eq!(expect_string(first.name()).as_str(), "sllvm.first");
  assert_eq!(first.operand_count().unwrap(), 0usize);
  assert_eq!(first.operands().unwrap().len(), 0usize);
  let lookup = module.named_metadata("sllvm.first").unwrap().unwrap();
  assert(lookup.is_same(first));

  let empty_operands: [Metadata; 0] = [];
  let empty_node = expect_metadata(ctx.md_tuple(&empty_operands[..]));
  let label = expect_metadata(ctx.md_string("label"));
  let node_operands = [label];
  let label_node = expect_metadata(ctx.md_tuple(&node_operands[..]));
  first.append(empty_node).unwrap();
  first.append(label_node).unwrap();
  assert_eq!(first.operand_count().unwrap(), 2usize);
  let operands = first.operands().unwrap();
  assert_eq!(operands.len(), 2usize);
  assert(operands[0].is_same(empty_node));
  assert(operands[1].is_same(label_node));
  assert(first.operand(0usize).unwrap().is_same(empty_node));
  assert(first.operand(1usize).unwrap().is_same(label_node));
  let bounds = expect_error(first.operand(2usize));
  assert_invalid(bounds, "named metadata operand index 2 is out of bounds");

  let second = expect_named(module.named_metadata_or_insert("sllvm.second"));
  module.add_named_metadata_operand("sllvm.second", empty_node).unwrap();
  assert_eq!(second.operand_count().unwrap(), 1usize);
  module.add_named_metadata_operand("sllvm.third", label_node).unwrap();
  let third = module.named_metadata("sllvm.third").unwrap().unwrap();
  assert_eq!(third.operand_count().unwrap(), 1usize);
  assert(third.operand(0usize).unwrap().is_same(label_node));

  let module_operands = module.named_metadata_operands("sllvm.first").unwrap().unwrap();
  assert_eq!(module_operands.len(), 2usize);
  assert(module_operands[0].is_same(empty_node));

  let head = module.named_metadata_first().unwrap().unwrap();
  let tail = module.named_metadata_last().unwrap().unwrap();
  assert(head.is_same(first) || head.is_same(second) || head.is_same(third));
  assert(tail.is_same(first) || tail.is_same(second) || tail.is_same(third));
  assert(head.previous().unwrap().is_none());
  assert(tail.next().unwrap().is_none());
  let head_next = head.next().unwrap().unwrap();
  assert(head_next.previous().unwrap().unwrap().is_same(head));
  assert(head_next.next().unwrap().unwrap().is_same(tail));

  let printed = expect_string(module.print_to_string());
  assert(printed.contains("!sllvm.first = !{!"));
  assert(printed.contains("!sllvm.second = !{!"));
  assert(printed.contains("!sllvm.third = !{!"));
}

@test
func named_metadata_rejects_invalid_names_and_operands() {
  let ctx = expect_context();
  let other_ctx = expect_context();
  let module = expect_module(Module::new(&ctx, "named-errors"));
  let foreign_module = expect_module(Module::new(&other_ctx, "foreign"));
  let foreign = expect_metadata(other_ctx.md_string("foreign"));
  let foreign_operands = [foreign];
  let foreign_node = expect_metadata(other_ctx.md_tuple(&foreign_operands[..]));
  let label = expect_metadata(ctx.md_string("label"));
  let operands = [label];
  let node = expect_metadata(ctx.md_tuple(&operands[..]));

  let empty_lookup = expect_error(module.named_metadata(""));
  assert_invalid(empty_lookup, "named metadata name must not be empty");
  let bang_lookup = expect_error(module.named_metadata("!sllvm.name"));
  assert_invalid(bang_lookup, "named metadata name must not start with '!'");
  let nul_lookup = expect_error(module.named_metadata("bad\u{0}name"));
  assert(nul_lookup.kind() == ErrorKind::NulInString);
  let empty_insert = expect_error(module.named_metadata_or_insert(""));
  assert_invalid(empty_insert, "named metadata name must not be empty");
  let bang_insert = expect_error(module.named_metadata_or_insert("!sllvm.name"));
  assert_invalid(bang_insert, "named metadata name must not start with '!'");
  let nul_insert = expect_error(module.named_metadata_or_insert("bad\u{0}name"));
  assert(nul_insert.kind() == ErrorKind::NulInString);

  let empty_name = expect_error(module.add_named_metadata_operand("", node));
  assert_invalid(empty_name, "named metadata name must not be empty");
  let bang_name = expect_error(module.add_named_metadata_operand("!sllvm.name", node));
  assert_invalid(bang_name, "named metadata name must not start with '!'");
  let nul_name = expect_error(module.add_named_metadata_operand("bad\u{0}name", node));
  assert(nul_name.kind() == ErrorKind::NulInString);
  let foreign_error = expect_error(
    module.add_named_metadata_operand("sllvm.name", foreign),
  );
  assert(foreign_error.kind() == ErrorKind::WrongOwner);
  match foreign_error.message() {
    Option::Some(message) => assert_eq!(message, "metadata belongs to a different LLVM context"),
    Option::None => panic("the error must carry its message"),
  }
  let non_node = expect_error(module.add_named_metadata_operand("sllvm.name", label));
  assert_invalid(non_node, "named metadata operand must be an MDNode");

  let named = expect_named(module.named_metadata_or_insert("sllvm.name"));
  let append_foreign = expect_error(named.append(foreign));
  assert(append_foreign.kind() == ErrorKind::WrongOwner);
  let append_non_node = expect_error(named.append(label));
  assert_invalid(append_non_node, "named metadata operand must be an MDNode");

  let foreign_named = expect_named(foreign_module.named_metadata_or_insert("sllvm.name"));
  foreign_module.add_named_metadata_operand("sllvm.name", foreign_node).unwrap();
  assert_eq!(foreign_named.operand_count().unwrap(), 1usize);
  let local_foreign = expect_metadata(ctx.md_tuple(&operands[..]));
  let wrong_module_operand = expect_error(foreign_module.add_named_metadata_operand(
    "sllvm.name",
    local_foreign,
  ));
  assert(wrong_module_operand.kind() == ErrorKind::WrongOwner);
  let wrong_append = expect_error(foreign_named.append(local_foreign));
  assert(wrong_append.kind() == ErrorKind::WrongOwner);
}
