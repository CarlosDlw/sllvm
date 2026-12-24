// Integration tests for module flags and typed flag behaviors.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Metadata;
use sllvm::Module;
use sllvm::ModuleFlagBehavior;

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
func module_flag_behaviors_expose_codes_and_names() {
  let cases = [
    ModuleFlagBehavior::Error,
    ModuleFlagBehavior::Warning,
    ModuleFlagBehavior::Require,
    ModuleFlagBehavior::Override,
    ModuleFlagBehavior::Append,
    ModuleFlagBehavior::AppendUnique,
  ];
  let names = ["Error", "Warning", "Require", "Override", "Append", "AppendUnique"];
  let mut index = 0usize;
  while index < cases.len() {
    let behavior = cases[index];
    assert_eq!(behavior.code(), index as u32);
    assert_eq!(behavior.name(), names[index]);
    assert(behavior == cases[index]);
    index += 1usize;
  }
  let unknown = ModuleFlagBehavior::Unknown(6u32);
  assert_eq!(unknown.code(), 6u32);
  assert_eq!(unknown.name(), "Unknown");
  assert(unknown == ModuleFlagBehavior::Unknown(6u32));
  assert(unknown != ModuleFlagBehavior::Override);
}

@test
func module_flags_add_query_and_copy_entries() {
  let ctx = expect_context();
  let mut module = expect_module(Module::new(&ctx, "module-flags"));
  assert(module.module_flags().unwrap().len() == 0usize);
  assert(module.module_flag("missing").unwrap().is_none());

  let text = expect_metadata(ctx.md_string("string-value"));
  let node_operands = [text];
  let node = expect_metadata(ctx.md_tuple(&node_operands[..]));
  module.add_module_flag(ModuleFlagBehavior::Override, "sllvm.text", text).unwrap();
  module.add_module_flag(ModuleFlagBehavior::Warning, "sllvm.node", node).unwrap();
  module.add_module_flag(ModuleFlagBehavior::Append, "sllvm.append", node).unwrap();
  module.add_module_flag(
    ModuleFlagBehavior::AppendUnique,
    "sllvm.append_unique",
    node,
  ).unwrap();
  assert(module.module_flag("sllvm.text").unwrap().unwrap().is_same(text));
  assert(module.module_flag("sllvm.node").unwrap().unwrap().is_same(node));
  let flags = module.module_flags().unwrap();
  assert_eq!(flags.len(), 4usize);
  assert(flags[0].behavior == ModuleFlagBehavior::Override);
  assert_eq!(flags[0].key.as_str(), "sllvm.text");
  assert(flags[0].value().unwrap().is_same(text));
  assert(flags[1].behavior == ModuleFlagBehavior::Warning);
  assert_eq!(flags[1].key.as_str(), "sllvm.node");
  assert(flags[1].value().unwrap().is_same(node));
  assert(flags[2].behavior == ModuleFlagBehavior::Append);
  assert_eq!(flags[2].key.as_str(), "sllvm.append");
  assert(flags[2].value().unwrap().is_same(node));
  assert(flags[3].behavior == ModuleFlagBehavior::AppendUnique);
  assert_eq!(flags[3].key.as_str(), "sllvm.append_unique");
  assert(flags[3].value().unwrap().is_same(node));

  module.verify().unwrap();
  let printed = module.print_to_string().unwrap();
  assert(printed.contains("!llvm.module.flags"));
  assert(printed.contains("sllvm.text"));
  assert(printed.contains("sllvm.node"));
  assert(printed.contains("sllvm.append"));
  assert(printed.contains("sllvm.append_unique"));
}

@test
func module_flags_duplicate_keys_append_and_query_first() {
  let ctx = expect_context();
  let mut module = expect_module(Module::new(&ctx, "module-flag-duplicates"));
  let first = expect_metadata(ctx.md_string("first"));
  let second = expect_metadata(ctx.md_string("second"));
  module.add_module_flag(ModuleFlagBehavior::Override, "dup", first).unwrap();
  module.add_module_flag(ModuleFlagBehavior::Override, "dup", second).unwrap();
  assert(module.module_flag("dup").unwrap().unwrap().is_same(first));
  let flags = module.module_flags().unwrap();
  assert_eq!(flags.len(), 2usize);
  assert_eq!(flags[0].key.as_str(), "dup");
  assert_eq!(flags[1].key.as_str(), "dup");
  assert(flags[0].value().unwrap().is_same(first));
  assert(flags[1].value().unwrap().is_same(second));
}


@test
func module_flags_reject_invalid_inputs() {
  let ctx = expect_context();
  let other_ctx = expect_context();
  let mut module = expect_module(Module::new(&ctx, "module-flag-errors"));
  let text = expect_metadata(ctx.md_string("value"));
  let foreign = expect_metadata(other_ctx.md_string("foreign"));

  let empty_key = expect_error(module.add_module_flag(
    ModuleFlagBehavior::Override,
    "",
    text,
  ));
  assert_invalid(empty_key, "module flag key must not be empty");
  let nul_key = expect_error(module.add_module_flag(
    ModuleFlagBehavior::Override,
    "bad\u{0}key",
    text,
  ));
  assert(nul_key.kind() == ErrorKind::NulInString);
  let empty_query = expect_error(module.module_flag(""));
  assert_invalid(empty_query, "module flag key must not be empty");
  let bang_query = expect_error(module.module_flag("!key"));
  assert_invalid(bang_query, "module flag key must not start with '!'");
  let nul_query = expect_error(module.module_flag("bad\u{0}key"));
  assert(nul_query.kind() == ErrorKind::NulInString);

  let foreign_error = expect_error(module.add_module_flag(
    ModuleFlagBehavior::Override,
    "sllvm.foreign",
    foreign,
  ));
  assert(foreign_error.kind() == ErrorKind::WrongOwner);
  match foreign_error.message() {
    Option::Some(message) => assert_eq!(message, "metadata belongs to a different LLVM context"),
    Option::None => panic("the error must carry its message"),
  }
  let unknown_error = expect_error(module.add_module_flag(
    ModuleFlagBehavior::Unknown(9u32),
    "sllvm.unknown",
    text,
  ));
  assert_invalid(unknown_error, "module flag behavior code is not supported");
  let append_error = expect_error(module.add_module_flag(
    ModuleFlagBehavior::Append,
    "sllvm.append",
    text,
  ));
  assert_invalid(append_error, "append module flag value must be an MDNode");
  let append_unique_error = expect_error(module.add_module_flag(
    ModuleFlagBehavior::AppendUnique,
    "sllvm.append_unique",
    text,
  ));
  assert_invalid(
    append_unique_error,
    "append module flag value must be an MDNode",
  );
  assert_eq!(module.module_flags().unwrap().len(), 0usize);
}
