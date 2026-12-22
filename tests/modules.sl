// Integration tests for the public Module API. They use only the public sllvm
// API and prove that no raw pointer, C handle, or unsafe block is required.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Module;

func expect_context(result: Result<Context, Error>) -> Context {
  match result {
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

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module metadata read must succeed"),
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("module metadata write must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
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

func exercise_module(context: *Context, name: *str) {
  let mut module = expect_module(Module::new(context, name));
  expect_ok(module.set_identifier("loop-module"));
  expect_ok(module.set_source_filename("loop-input.seal"));
  expect_ok(module.set_target_triple("x86_64-unknown-linux-gnu"));
  expect_ok(module.set_data_layout("e-m:e-p:64:64"));
  assert_eq!(expect_string(module.identifier()).as_str(), "loop-module");
  assert_eq!(expect_string(module.source_filename()).as_str(), "loop-input.seal");
  assert_eq!(
    expect_string(module.target_triple()).as_str(),
    "x86_64-unknown-linux-gnu",
  );
  assert_eq!(expect_string(module.data_layout()).as_str(), "e-m:e-p:64:64");
  assert(!module.context().should_discard_value_names());
}

@test
func module_defaults_are_explicit() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "unit-module"));
  assert_eq!(expect_string(module.identifier()).as_str(), "unit-module");
  assert_eq!(expect_string(module.source_filename()).as_str(), "unit-module");
  assert_eq!(expect_string(module.target_triple()).as_str(), "");
  assert_eq!(expect_string(module.data_layout()).as_str(), "");
  let owner = module.context();
  assert(!owner.should_discard_value_names());
}

@test
func module_metadata_round_trips() {
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "initial"));
  assert_eq!(expect_string(module.identifier()).as_str(), "initial");
  assert_eq!(expect_string(module.source_filename()).as_str(), "initial");
  expect_ok(module.set_identifier("renamed-module"));
  expect_ok(module.set_source_filename("src/main.seal"));
  expect_ok(module.set_target_triple("x86_64-unknown-linux-gnu"));
  let layout = "e-m:e-p270:32:32-p271:32:32-p272:64:64-i64:64-f80:128-n8:16:32:64-S128";
  expect_ok(module.set_data_layout(layout));
  assert_eq!(expect_string(module.identifier()).as_str(), "renamed-module");
  assert_eq!(expect_string(module.source_filename()).as_str(), "src/main.seal");
  assert_eq!(
    expect_string(module.target_triple()).as_str(),
    "x86_64-unknown-linux-gnu",
  );
  assert_eq!(expect_string(module.data_layout()).as_str(), layout);
  expect_ok(module.set_identifier("módulo_λ"));
  expect_ok(module.set_source_filename("fonte/arquivo_é.seal"));
  assert_eq!(expect_string(module.identifier()).as_str(), "módulo_λ");
  assert_eq!(expect_string(module.source_filename()).as_str(), "fonte/arquivo_é.seal");
  expect_ok(module.set_identifier(""));
  expect_ok(module.set_source_filename(""));
  expect_ok(module.set_target_triple(""));
  expect_ok(module.set_data_layout(""));
  assert_eq!(expect_string(module.identifier()).as_str(), "");
  assert_eq!(expect_string(module.source_filename()).as_str(), "");
  assert_eq!(expect_string(module.target_triple()).as_str(), "");
  assert_eq!(expect_string(module.data_layout()).as_str(), "");
}

@test
func module_name_rejects_interior_nul() {
  let context = expect_context(Context::new());
  let error = expect_error(Module::new(&context, "bad\u{0}name"));
  let kind = error.kind();
  assert(kind == ErrorKind::NulInString);
  match error.message() {
    Option::Some(message) => {
      assert_eq!(message, "interior zero byte at position 3");
    }
    Option::None => panic("the NUL error must carry its position"),
  }
  let empty = expect_module(Module::new(&context, ""));
  assert_eq!(expect_string(empty.identifier()).as_str(), "");
  let usable = expect_module(Module::new(&context, "after-error"));
  assert_eq!(expect_string(usable.identifier()).as_str(), "after-error");
}

@test
func module_setters_reject_interior_nul_and_keep_previous_value() {
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "original"));
  expect_ok(module.set_source_filename("original.seal"));
  expect_ok(module.set_target_triple("x86_64-unknown-linux-gnu"));
  expect_ok(module.set_data_layout("e-m:e-p:64:64"));
  let id_error = expect_error(module.set_identifier("id\u{0}bad"));
  let id_kind = id_error.kind();
  assert(id_kind == ErrorKind::NulInString);
  let source_error = expect_error(module.set_source_filename("s\u{0}bad"));
  let source_kind = source_error.kind();
  assert(source_kind == ErrorKind::NulInString);
  let triple_error = expect_error(module.set_target_triple("t\u{0}bad"));
  let triple_kind = triple_error.kind();
  assert(triple_kind == ErrorKind::NulInString);
  let layout_error = expect_error(module.set_data_layout("l\u{0}bad"));
  let layout_kind = layout_error.kind();
  assert(layout_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(module.identifier()).as_str(), "original");
  assert_eq!(expect_string(module.source_filename()).as_str(), "original.seal");
  assert_eq!(
    expect_string(module.target_triple()).as_str(),
    "x86_64-unknown-linux-gnu",
  );
  assert_eq!(expect_string(module.data_layout()).as_str(), "e-m:e-p:64:64");
}

@test
func module_data_layout_rejects_malformed_strings_safely() {
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "layout-check"));
  let valid_layout = "e-m:e-p:64:64";
  expect_ok(module.set_data_layout(valid_layout));
  let parser_error = expect_error(module.set_data_layout("not-a-layout"));
  let parser_kind = parser_error.kind();
  assert(parser_kind == ErrorKind::InvalidArgument);
  match parser_error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("LLVM parser error must keep its message"),
  }
  let quote_error = expect_error(module.set_data_layout("e-\"\n"));
  assert_invalid_argument(
    quote_error,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  let backslash_error = expect_error(module.set_data_layout("e-\\"));
  assert_invalid_argument(
    backslash_error,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  let control_error = expect_error(module.set_data_layout("e-\n"));
  assert_invalid_argument(
    control_error,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  let unicode_error = expect_error(module.set_data_layout("e-é"));
  assert_invalid_argument(
    unicode_error,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  assert_eq!(expect_string(module.data_layout()).as_str(), valid_layout);
  let still_usable = expect_module(Module::new(&context, "after-layout-error"));
  assert_eq!(expect_string(still_usable.data_layout()).as_str(), "");
}

@test
func modules_are_independent_within_and_across_contexts() {
  let first_context = expect_context(Context::new());
  let second_context = expect_context(Context::new());
  let mut first = expect_module(Module::new(&first_context, "first"));
  let mut sibling = expect_module(Module::new(&first_context, "sibling"));
  let mut foreign = expect_module(Module::new(&second_context, "foreign"));
  expect_ok(first.set_identifier("first-a"));
  expect_ok(first.set_source_filename("first.seal"));
  expect_ok(sibling.set_identifier("sibling-b"));
  expect_ok(foreign.set_identifier("foreign-c"));
  assert_eq!(expect_string(first.identifier()).as_str(), "first-a");
  assert_eq!(expect_string(sibling.identifier()).as_str(), "sibling-b");
  assert_eq!(expect_string(foreign.identifier()).as_str(), "foreign-c");
  assert_eq!(expect_string(sibling.source_filename()).as_str(), "sibling");
}

@test
func module_creation_and_drop_are_repeatable() {
  let context = expect_context(Context::new());
  let mut index = 0usize;
  while index < 128usize {
    exercise_module(&context, "loop-module");
    index += 1usize;
  }
  let mut mutable_context = expect_context(Context::new());
  {
    let module = expect_module(Module::new(&mutable_context, "scoped"));
    assert_eq!(expect_string(module.identifier()).as_str(), "scoped");
  }
  mutable_context.set_discard_value_names(true);
  assert(mutable_context.should_discard_value_names());
}
