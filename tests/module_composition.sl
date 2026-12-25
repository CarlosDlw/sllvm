// Integration tests for module cloning, linking, inline assembly, and caller
// diagnostic isolation. They use only the public sllvm API.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::ContextOptions;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::InstructionValue;
use sllvm::IntValue;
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
    Result::Err(_) => panic("module operation must succeed"),
  }
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type creation must succeed"),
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

func expect_builder<'m, 'ctx>(
  result: Result<Builder<'m, 'ctx>, Error>,
) -> Builder<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  }
}

func expect_int_value<'m, 'ctx>(
  result: Result<IntValue<'m, 'ctx>, Error>,
) -> IntValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer constant creation must succeed"),
  }
}

func expect_instruction<'m, 'ctx>(
  result: Result<InstructionValue<'m, 'ctx>, Error>,
) -> InstructionValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("instruction creation must succeed"),
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("string read must succeed"),
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(error) => {
      match error.message() {
        Option::Some(message) => panic(message),
        Option::None => panic("operation must succeed"),
      }
    }
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func assert_error(error: Error, kind: ErrorKind, expected: *str) {
  assert(error.kind() == kind);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_error_with_message(error: Error, kind: ErrorKind) {
  assert(error.kind() == kind);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("the error must carry a message"),
  }
}

func add_returning_function<'ctx>(
  module: *Module<'ctx>,
  context: *'ctx Context,
  name: *str,
  value: i64,
) {
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function(name, function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(module));
  expect_ok(builder.position_at_end(entry));
  let result = expect_int_value(builder.int_constant(i32_type, value));
  expect_instruction(builder.build_ret(result));
  drop(builder);
}

func build_single_module<'ctx>(
  context: *'ctx Context,
  module_name: *str,
  function_name: *str,
  value: i64,
) -> Module<'ctx> {
  let module = expect_module(Module::new(context, module_name));
  add_returning_function(&module, context, function_name, value);
  expect_ok(module.verify());
  module
}

@test
func cloned_modules_are_independent_in_the_same_context() {
  let context = expect_context(Context::new());
  let mut original = build_single_module(
    &context,
    "original-module",
    "original",
    5i64,
  );
  let mut cloned = expect_module(original.clone());
  expect_ok(cloned.verify());
  assert_eq!(
    expect_string(original.print_to_string()).as_str(),
    expect_string(cloned.print_to_string()).as_str(),
  );
  expect_ok(cloned.set_identifier("clone-module"));
  expect_ok(cloned.set_source_filename("clone-source"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let clone_only = expect_function(cloned.add_function("clone_only", function_type));
  assert(clone_only.is_declaration());
  expect_ok(cloned.verify());
  expect_ok(original.verify());
  assert_eq!(
    expect_string(original.identifier()).as_str(),
    "original-module",
  );
  assert_eq!(
    expect_string(original.source_filename()).as_str(),
    "original-module",
  );
  assert_eq!(expect_string(cloned.identifier()).as_str(), "clone-module");
  assert_eq!(
    expect_string(cloned.source_filename()).as_str(),
    "clone-source",
  );
  match original.named_function("clone_only") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("clone changes must not leak to the original"),
    Result::Err(_) => panic("function lookup must succeed"),
  }
  match cloned.named_function("clone_only") {
    Result::Ok(Option::Some(_)) => {}
    Result::Ok(Option::None) => panic("clone-only function must exist in the clone"),
    Result::Err(_) => panic("function lookup must succeed"),
  }
  drop(cloned);
  expect_ok(original.set_identifier("original-renamed"));
  let second_clone = expect_module(original.clone());
  assert_eq!(
    expect_string(second_clone.identifier()).as_str(),
    "original-renamed",
  );
  expect_ok(original.verify());
}

@test
func inline_assembly_round_trips_and_clears() {
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "inline-asm-module"));
  assert_eq!(expect_string(module.inline_asm()).as_str(), "");
  expect_ok(module.set_inline_asm("nop"));
  assert_eq!(expect_string(module.inline_asm()).as_str(), "nop\n");
  let first_ir = expect_string(module.print_to_string());
  assert(first_ir.as_str().contains("module asm"));
  assert(first_ir.as_str().contains("\"nop\""));

  expect_ok(module.append_inline_asm("add eax, ebx"));
  assert_eq!(
    expect_string(module.inline_asm()).as_str(),
    "nop\nadd eax, ebx\n",
  );
  let appended_ir = expect_string(module.print_to_string());
  assert(appended_ir.as_str().contains("module asm"));
  assert(appended_ir.as_str().contains("\"nop\""));
  assert(appended_ir.as_str().contains("\"add eax, ebx\""));
  expect_ok(module.append_inline_asm(""));
  assert_eq!(
    expect_string(module.inline_asm()).as_str(),
    "nop\nadd eax, ebx\n",
  );

  let nul_set = expect_error(module.set_inline_asm("bad\u{0}asm"));
  assert(nul_set.kind() == ErrorKind::NulInString);
  let nul_append = expect_error(module.append_inline_asm("bad\u{0}asm"));
  assert(nul_append.kind() == ErrorKind::NulInString);
  assert_eq!(
    expect_string(module.inline_asm()).as_str(),
    "nop\nadd eax, ebx\n",
  );

  expect_ok(module.set_inline_asm("int3"));
  assert_eq!(expect_string(module.inline_asm()).as_str(), "int3\n");
  expect_ok(module.set_inline_asm(""));
  assert_eq!(expect_string(module.inline_asm()).as_str(), "");
  let cleared_ir = expect_string(module.print_to_string());
  assert(!cleared_ir.as_str().contains("module asm"));
}

@test
func linking_merges_definitions_and_invalidates_destination_handles() {
  let context = expect_context(Context::new());
  let destination = expect_module(Module::new(&context, "destination-module"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let main_function = expect_function(destination.add_function("main", function_type));
  let main_entry = expect_block(main_function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&destination));
  expect_ok(builder.position_at_end(main_entry));
  let result = expect_int_value(builder.int_constant(i32_type, 7i64));
  let return_instruction = expect_instruction(builder.build_ret(result));
  drop(builder);
  expect_ok(destination.verify());

  let source = build_single_module(&context, "source-module", "helper", 9i64);
  expect_ok(destination.link_from(source));
  expect_ok(destination.verify());
  let ir = expect_string(destination.print_to_string());
  assert(ir.as_str().contains("define i32 @main()"));
  assert(ir.as_str().contains("define i32 @helper()"));
  match destination.named_function("main") {
    Result::Ok(Option::Some(value)) => assert(value.is_definition()),
    Result::Ok(Option::None) => panic("destination function must survive linking"),
    Result::Err(_) => panic("function lookup must succeed"),
  }
  match destination.named_function("helper") {
    Result::Ok(Option::Some(value)) => assert(value.is_definition()),
    Result::Ok(Option::None) => panic("linked function must be present"),
    Result::Err(_) => panic("function lookup must succeed"),
  }

  let stale_block = expect_error(main_entry.instruction_count());
  assert_error(
    stale_block,
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  let stale_instruction = expect_error(return_instruction.to_value());
  assert_error(
    stale_instruction,
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );
}

@test
func duplicate_link_symbols_return_link_failed_and_invalidate_destination() {
  let context = expect_context(Context::new());
  let destination = expect_module(Module::new(&context, "duplicate-destination"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let duplicate = expect_function(destination.add_function("dup", function_type));
  let entry = expect_block(duplicate.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&destination));
  expect_ok(builder.position_at_end(entry));
  let result = expect_int_value(builder.int_constant(i32_type, 1i64));
  let ret = expect_instruction(builder.build_ret(result));
  drop(builder);
  expect_ok(destination.verify());

  let source = build_single_module(&context, "duplicate-source", "dup", 2i64);
  let error = expect_error(destination.link_from(source));
  let kind = error.kind();
  assert(kind == ErrorKind::LinkFailed);
  assert_eq!(kind.name(), "LinkFailed");
  match error.message() {
    Option::Some(message) => {
      assert(!message.is_empty());
      assert(message.contains("dup"));
    }
    Option::None => panic("LinkFailed must carry LLVM's diagnostic"),
  }
  let stale_block = expect_error(entry.instruction_count());
  assert_error(
    stale_block,
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  let stale_instruction = expect_error(ret.to_value());
  assert_error(
    stale_instruction,
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );
}

@test
func cross_context_linking_returns_wrong_owner_and_keeps_destination() {
  let first = expect_context(Context::new());
  let second = expect_context(Context::new());
  let destination = expect_module(Module::new(&first, "first-module"));
  let source = build_single_module(&second, "second-module", "foreign", 3i64);
  let before = expect_string(destination.print_to_string());
  let error = expect_error(destination.link_from(source));
  assert_error(
    error,
    ErrorKind::WrongOwner,
    "source module belongs to a different LLVM context",
  );
  assert_eq!(destination.function_count(), 0usize);
  assert_eq!(
    expect_string(destination.print_to_string()).as_str(),
    before.as_str(),
  );
  expect_ok(destination.verify());
}

@test
func parsed_and_cloned_block_addresses_reject_block_deletion() {
  let context = expect_context(Context::new());
  let ir = "@slot = global ptr blockaddress(@holder, %target)\ndefine ptr @holder() {\nentry:\n  br label %target\ntarget:\n  ret ptr null\n}\ndefine ptr @meta_holder() {\nentry:\n  br label %marked\nmarked:\n  ret ptr null\n}\ndefine void @clean() {\nentry:\n  ret void\nunused:\n  ret void\n}\n!keep = !{!0}\n!0 = !{ptr blockaddress(@meta_holder, %marked)}\n!loop = !{!1}\n!1 = distinct !{!1}\n";
  let parsed = expect_module(Module::parse_ir(&context, ir));
  expect_ok(parsed.verify());

  let holder = match parsed.named_function("holder") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("holder must exist"),
    Result::Err(_) => panic("holder lookup must succeed"),
  };
  let holder_target = match holder.basic_block_at(1usize) {
    Option::Some(value) => value,
    Option::None => panic("holder target block must exist"),
  };
  assert_error(
    expect_error(holder.delete_basic_block(holder_target)),
    ErrorKind::InvalidArgument,
    "basic block has a block address",
  );
  assert_eq!(holder.basic_block_count(), 2usize);

  let meta_holder = match parsed.named_function("meta_holder") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("meta_holder must exist"),
    Result::Err(_) => panic("meta_holder lookup must succeed"),
  };
  let marked = match meta_holder.basic_block_at(1usize) {
    Option::Some(value) => value,
    Option::None => panic("metadata-marked block must exist"),
  };
  assert_error(
    expect_error(meta_holder.delete_basic_block(marked)),
    ErrorKind::InvalidArgument,
    "basic block has a block address",
  );
  assert_eq!(meta_holder.basic_block_count(), 2usize);

  let cloned = expect_module(parsed.clone());
  expect_ok(cloned.verify());
  let cloned_holder = match cloned.named_function("holder") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("cloned holder must exist"),
    Result::Err(_) => panic("cloned holder lookup must succeed"),
  };
  let cloned_target = match cloned_holder.basic_block_at(1usize) {
    Option::Some(value) => value,
    Option::None => panic("cloned target block must exist"),
  };
  assert_error(
    expect_error(cloned_holder.delete_basic_block(cloned_target)),
    ErrorKind::InvalidArgument,
    "basic block has a block address",
  );
  assert_eq!(cloned_holder.basic_block_count(), 2usize);

  let clean = match parsed.named_function("clean") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("clean must exist"),
    Result::Err(_) => panic("clean lookup must succeed"),
  };
  let unused = match clean.basic_block_at(1usize) {
    Option::Some(value) => value,
    Option::None => panic("unused block must exist"),
  };
  expect_ok(clean.delete_basic_block(unused));
  assert_eq!(clean.basic_block_count(), 1usize);
  expect_ok(parsed.verify());
}

@test
func caller_diagnostics_stay_unchanged_across_parse_verify_and_link() {
  let mut options = ContextOptions::new();
  options.capture_diagnostics = true;
  let mut context = expect_context(Context::with_options(options));
  assert(context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);

  let parse_error = expect_error(Module::parse_bitcode(
    &context,
    "not bitcode".as_bytes(),
  ));
  assert_error_with_message(parse_error, ErrorKind::InvalidArgument);

  let broken = expect_module(Module::new(&context, "broken-module"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let broken_function = expect_function(broken.add_function("broken", function_type));
  expect_block(broken_function.append_basic_block("entry"));
  let verify_error = expect_error(broken.verify());
  assert_error_with_message(verify_error, ErrorKind::VerifyFailed);
  drop(broken);

  let destination = build_single_module(
    &context,
    "link-isolation-destination",
    "dup",
    1i64,
  );
  let source = build_single_module(
    &context,
    "link-isolation-source",
    "dup",
    2i64,
  );
  let link_error = expect_error(destination.link_from(source));
  assert_error_with_message(link_error, ErrorKind::LinkFailed);
  drop(destination);

  assert(context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);
  match context.take_diagnostics() {
    Result::Ok(entries) => assert_eq!(entries.len(), 0usize),
    Result::Err(_) => panic("empty diagnostic buffer must be takeable"),
  }
}
