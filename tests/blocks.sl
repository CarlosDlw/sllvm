// Integration tests for the public BasicBlock API and module verification.
// They use only the public sllvm API and prove that no raw pointer, C handle,
// or unsafe block is required.

use sllvm::BasicBlock;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Module;
use sllvm::Type;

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

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type construction must succeed"),
  }
}

func expect_function<'m, 'ctx>(
  result: Result<Function<'m, 'ctx>, Error>,
) -> Function<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

func expect_block<'m, 'ctx>(
  result: Result<BasicBlock<'m, 'ctx>, Error>,
) -> BasicBlock<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("basic block creation must succeed"),
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block name read must succeed"),
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("block name write must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_ir(module: *Module) -> String {
  match module.print_to_string() {
    Result::Ok(text) => text,
    Result::Err(_) => panic("module printing must succeed"),
  }
}

@test
func basic_blocks_append_look_up_and_rename() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "blocks-module"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("blocks", function_type));
  assert(function.is_declaration());
  assert(function.basic_block_count() == 0usize);
  assert(function.entry_block().is_none());
  let entry = expect_block(function.append_basic_block("entry"));
  assert_eq!(expect_string(entry.name()).as_str(), "entry");
  assert(function.is_definition());
  assert(function.basic_block_count() == 1usize);
  let entry_by_entry = match function.entry_block() {
    Option::Some(value) => value,
    Option::None => panic("entry_block must return the first block"),
  };
  assert(entry_by_entry.is_same(entry));
  let loop_block = expect_block(function.append_basic_block("loop"));
  assert_eq!(expect_string(loop_block.name()).as_str(), "loop");
  assert(function.basic_block_count() == 2usize);
  let at_zero = match function.basic_block_at(0usize) {
    Option::Some(value) => value,
    Option::None => panic("basic_block_at(0) must return entry"),
  };
  let at_one = match function.basic_block_at(1usize) {
    Option::Some(value) => value,
    Option::None => panic("basic_block_at(1) must return loop"),
  };
  assert(at_zero.is_same(entry));
  assert(at_one.is_same(loop_block));
  assert(function.basic_block_at(2usize).is_none());
  let by_name = match function.named_basic_block("loop") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("named_basic_block must find loop"),
    Result::Err(_) => panic("valid block lookup must succeed"),
  };
  assert(by_name.is_same(loop_block));
  let again = match function.named_basic_block("loop") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("named_basic_block must find loop again"),
    Result::Err(_) => panic("valid block lookup must succeed"),
  };
  assert(by_name.is_same(again));
  assert(!entry.is_same(loop_block));
  match function.named_basic_block("missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing block must not be found"),
    Result::Err(_) => panic("missing block lookup must not fail"),
  }
  expect_ok(loop_block.set_name("body"));
  assert_eq!(expect_string(loop_block.name()).as_str(), "body");
  assert_eq!(expect_string(entry.name()).as_str(), "entry");
  match function.named_basic_block("loop") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("old block name must be gone"),
    Result::Err(_) => panic("old block lookup must succeed"),
  }
  let renamed = match function.named_basic_block("body") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("renamed block must be found"),
    Result::Err(_) => panic("renamed block lookup must succeed"),
  };
  assert(renamed.is_same(loop_block));
}

@test
func duplicate_block_names_receive_unique_suffixes() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "duplicate-blocks"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("blocks", function_type));
  let first = expect_block(function.append_basic_block("dup"));
  let second = expect_block(function.append_basic_block("dup"));
  assert_eq!(expect_string(first.name()).as_str(), "dup");
  let second_name = expect_string(second.name());
  assert(second_name.as_str() != "dup");
  assert(second_name.as_str().starts_with("dup"));
  let found_first = match function.named_basic_block("dup") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("first duplicate block must be found"),
    Result::Err(_) => panic("block lookup must succeed"),
  };
  assert(found_first.is_same(first));
  let found_second = match function.named_basic_block(second_name.as_str()) {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("second duplicate block must be found"),
    Result::Err(_) => panic("block lookup must succeed"),
  };
  assert(found_second.is_same(second));
  expect_ok(second.set_name("unique"));
  assert_eq!(expect_string(second.name()).as_str(), "unique");
}

@test
func unnamed_blocks_are_addressable_by_index() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "unnamed-blocks"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("blocks", function_type));
  let unnamed = expect_block(function.append_basic_block(""));
  assert_eq!(expect_string(unnamed.name()).as_str(), "");
  let by_index = match function.basic_block_at(0usize) {
    Option::Some(value) => value,
    Option::None => panic("unnamed block must be found by index"),
  };
  assert(by_index.is_same(unnamed));
  expect_ok(unnamed.set_name("named"));
  assert_eq!(expect_string(unnamed.name()).as_str(), "named");
}

@test
func block_inputs_reject_interior_nul_and_keep_previous_state() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "block-errors"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("blocks", function_type));
  let nul_append = expect_error(function.append_basic_block("bad\u{0}name"));
  let nul_append_kind = nul_append.kind();
  assert(nul_append_kind == ErrorKind::NulInString);
  assert(function.basic_block_count() == 0usize);
  let entry = expect_block(function.append_basic_block("entry"));
  let nul_lookup = expect_error(function.named_basic_block("bad\u{0}name"));
  let nul_lookup_kind = nul_lookup.kind();
  assert(nul_lookup_kind == ErrorKind::NulInString);
  let nul_set = expect_error(entry.set_name("bad\u{0}name"));
  let nul_set_kind = nul_set.kind();
  assert(nul_set_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(entry.name()).as_str(), "entry");
  expect_ok(entry.set_name(""));
  assert_eq!(expect_string(entry.name()).as_str(), "");
}

@test
func module_verification_and_printing_cover_declarations_and_blocks() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "verification-module"));
  match module.verify() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("an empty module must verify"),
  }
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let declaration_params = [i32_type, pointer_type];
  let declaration_type = expect_type(context.function_type(
    i32_type,
    &declaration_params[..],
    false,
  ));
  let declaration = expect_function(module.add_function("declare_only", declaration_type));
  assert(declaration.is_declaration());
  match module.verify() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("a module with declarations must verify"),
  }
  let declaration_ir = expect_ir(&module);
  assert(declaration_ir.as_str().contains("declare i32 @declare_only(i32, ptr)"));
  let defined = expect_function(module.add_function("blocks", declaration_type));
  let entry = expect_block(defined.append_basic_block("entry"));
  expect_ok(entry.set_name("start"));
  let invalid = expect_error(module.verify());
  let invalid_kind = invalid.kind();
  assert(invalid_kind == ErrorKind::VerifyFailed);
  match invalid.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("verification failure must carry LLVM's message"),
  }
  let defined_ir = expect_ir(&module);
  assert(defined_ir.as_str().contains("define i32 @blocks(i32 %0, ptr %1)"));
  assert(defined_ir.as_str().contains("start:"));
  assert(defined.is_definition());
  assert(defined.basic_block_count() == 1usize);
}

@test
func function_and_block_lifecycle_loops_are_safe() {
  let context = expect_context(Context::new());
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let mut index = 0usize;
  while index < 64usize {
    {
      let module = expect_module(Module::new(&context, "loop-functions"));
      let function = expect_function(module.add_function("loop", function_type));
      let first = expect_block(function.append_basic_block("entry"));
      expect_ok(first.set_name("start"));
      let second = expect_block(function.append_basic_block("loop"));
      expect_ok(second.set_name("body"));
      assert(function.param_count() == 2usize);
      let parameter = match function.param(1usize) {
        Result::Ok(value) => value,
        Result::Err(_) => panic("parameter read must succeed"),
      };
      expect_ok(parameter.set_name("slot"));
      assert_eq!(expect_string(second.name()).as_str(), "body");
    }
    index += 1usize;
  }
  let empty = expect_module(Module::new(&context, "after-loop"));
  match empty.verify() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the context must remain usable after the loop"),
  }
}
