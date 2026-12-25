// Integration tests for module parsing from LLVM IR and bitcode. They use only
// the public sllvm API and prove round trips, typed diagnostics, buffer
// lifecycle, and context independence.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::ContextOptions;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::InstructionValue;
use sllvm::IntValue;
use sllvm::MemoryBuffer;
use sllvm::Module;
use sllvm::Type;
use std::fs::create_dir_all;
use std::fs::remove_dir_all;
use std::fs::write;
use std::io::Error as IoError;
use std::path::Path;

const TEST_ROOT: *str = "/tmp/sllvm-5b-module-input-tests";

func prepare_dir(name: *str) -> String {
  let path = format!("{}/{}", TEST_ROOT, name);
  let view = Path::new(path.as_str());
  match remove_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => {}
  }
  match create_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test directory creation must succeed"),
  }
  path
}

func cleanup_dir(path: *str) {
  let view = Path::new(path);
  match remove_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test directory cleanup must succeed"),
  }
}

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

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("operation must succeed"),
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
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_std_ok(result: Result<(), IoError>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test file operation must succeed"),
  }
}

func assert_error_has_message(error: Error, kind: ErrorKind) {
  assert(error.kind() == kind);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("the error must carry a message"),
  }
}

func build_input_module<'ctx>(context: *'ctx Context) -> Module<'ctx> {
  let module = expect_module(Module::new(context, "input-module"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("answer", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let value = expect_int_value(builder.int_constant(i32_type, 42i64));
  expect_instruction(builder.build_ret(value));
  drop(builder);
  expect_ok(module.verify());
  module
}

func assert_round_trip_module(
  module: *mut Module,
  expected_ir: *str,
  expected_identifier: *str,
) {
  expect_ok(module.verify());
  expect_ok(module.set_identifier(expected_identifier));
  let printed = expect_string(module.print_to_string());
  assert_eq!(printed.as_str(), expected_ir);
  let answer = match module.named_function("answer") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("parsed module must define answer"),
    Result::Err(_) => panic("parsed function lookup must succeed"),
  };
  assert(answer.is_definition());
}

func assert_bitcode_module(module: *Module, expected_identifier: *str) {
  expect_ok(module.verify());
  assert_eq!(expect_string(module.identifier()).as_str(), expected_identifier);
  let answer = match module.named_function("answer") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("parsed bitcode must define answer"),
    Result::Err(_) => panic("parsed bitcode function lookup must succeed"),
  };
  assert(answer.is_definition());
}

func copy_prefix(bytes: *[u8], length: usize) -> Vec<u8> {
  let mut output = match Vec::<u8>::try_with_capacity(length) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("test prefix allocation must succeed"),
  };
  let mut index = 0usize;
  while index < length {
    output.push(bytes[index]);
    index += 1usize;
  }
  output
}

@test
func ir_round_trip_from_text_buffer_and_file_prints_identical_ir() {
  let dir = prepare_dir("ir");
  let context = expect_context(Context::new());
  let source = build_input_module(&context);
  let original_ir = expect_string(source.print_to_string());

  let mut parsed_text = expect_module(Module::parse_ir(
    &context,
    original_ir.as_str(),
  ));
  assert_eq!(expect_string(parsed_text.identifier()).as_str(), "sllvm-parse-ir");
  assert_round_trip_module(&mut parsed_text, original_ir.as_str(), "input-module");

  let buffer = expect_value(MemoryBuffer::from_bytes(
    original_ir.as_bytes(),
    "input-module",
  ));
  let mut parsed_buffer = expect_module(Module::parse_ir_buffer(&context, &buffer));
  assert_round_trip_module(
    &mut parsed_buffer,
    original_ir.as_str(),
    "input-module",
  );
  drop(buffer);
  expect_ok(parsed_buffer.verify());

  let ir_path = format!("{}/module.ll", dir.as_str());
  let view = Path::new(ir_path.as_str());
  expect_std_ok(write(&view, original_ir.as_bytes()));
  let mut parsed_file = expect_module(Module::parse_ir_file(
    &context,
    ir_path.as_str(),
  ));
  assert_eq!(expect_string(parsed_file.identifier()).as_str(), ir_path.as_str());
  assert_round_trip_module(&mut parsed_file, original_ir.as_str(), "input-module");
  cleanup_dir(dir.as_str());
}

@test
func invalid_ir_and_invalid_paths_return_typed_errors() {
  let dir = prepare_dir("invalid-ir");
  let mut options = ContextOptions::new();
  options.capture_diagnostics = true;
  let mut context = expect_context(Context::with_options(options));
  assert(context.diagnostics_enabled());

  let invalid = expect_error(Module::parse_ir(&context, "not valid ir\n"));
  assert_error_has_message(invalid, ErrorKind::InvalidArgument);

  let nul = expect_error(Module::parse_ir(&context, "bad\u{0}ir"));
  assert(nul.kind() == ErrorKind::NulInString);
  match nul.message() {
    Option::Some(message) => assert_eq!(message, "interior zero byte at position 3"),
    Option::None => panic("NUL error must carry its position"),
  }

  let invalid_buffer = expect_value(MemoryBuffer::from_bytes(
    "not valid ir\n".as_bytes(),
    "invalid-ir",
  ));
  let invalid_buffer_error =
    expect_error(Module::parse_ir_buffer(&context, &invalid_buffer));
  assert_error_has_message(invalid_buffer_error, ErrorKind::InvalidArgument);

  let invalid_path = format!("{}/invalid.ll", dir.as_str());
  let view = Path::new(invalid_path.as_str());
  expect_std_ok(write(&view, "not valid ir\n".as_bytes()));
  let invalid_file = expect_error(Module::parse_ir_file(
    &context,
    invalid_path.as_str(),
  ));
  assert_error_has_message(invalid_file, ErrorKind::InvalidArgument);

  let empty_path = expect_error(Module::parse_ir_file(&context, ""));
  assert(empty_path.kind() == ErrorKind::InvalidArgument);
  let nul_path = expect_error(Module::parse_ir_file(&context, "bad\u{0}path"));
  assert(nul_path.kind() == ErrorKind::NulInString);
  let missing_path = format!("{}/absent.ll", dir.as_str());
  let missing = expect_error(Module::parse_ir_file(
    &context,
    missing_path.as_str(),
  ));
  assert_error_has_message(missing, ErrorKind::IoFailed);

  assert(context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);
  match context.take_diagnostics() {
    Result::Ok(entries) => assert_eq!(entries.len(), 0usize),
    Result::Err(_) => panic("empty diagnostic buffer must be takeable"),
  }
  cleanup_dir(dir.as_str());
}

@test
func bitcode_round_trip_from_bytes_buffer_and_file_verifies() {
  let dir = prepare_dir("bitcode");
  let context = expect_context(Context::new());
  let source = build_input_module(&context);
  let bitcode_buffer = expect_value(source.write_bitcode_to_memory_buffer());
  let bitcode = expect_value(bitcode_buffer.to_vec());
  drop(bitcode_buffer);
  assert(bitcode.len() > 4usize);

  let parsed_bytes = expect_module(Module::parse_bitcode(
    &context,
    bitcode.as_slice(),
  ));
  assert_bitcode_module(&parsed_bytes, "sllvm-parse-bitcode");

  let memory = expect_value(MemoryBuffer::from_bytes(
    bitcode.as_slice(),
    "bitcode-buffer",
  ));
  let parsed_buffer = expect_module(Module::parse_bitcode_buffer(&context, &memory));
  assert_bitcode_module(&parsed_buffer, "bitcode-buffer");
  drop(memory);
  expect_ok(parsed_buffer.verify());

  let bitcode_path = format!("{}/module.bc", dir.as_str());
  expect_ok(source.write_bitcode_to_file(bitcode_path.as_str()));
  let parsed_file = expect_module(Module::parse_bitcode_file(
    &context,
    bitcode_path.as_str(),
  ));
  assert_bitcode_module(&parsed_file, bitcode_path.as_str());

  let empty_path = expect_error(Module::parse_bitcode_file(&context, ""));
  assert(empty_path.kind() == ErrorKind::InvalidArgument);
  let nul_path =
    expect_error(Module::parse_bitcode_file(&context, "bad\u{0}path"));
  assert(nul_path.kind() == ErrorKind::NulInString);
  let missing_path = format!("{}/absent.bc", dir.as_str());
  let missing = expect_error(Module::parse_bitcode_file(
    &context,
    missing_path.as_str(),
  ));
  assert_error_has_message(missing, ErrorKind::IoFailed);
  cleanup_dir(dir.as_str());
}

@test
func truncated_and_random_bitcode_fails_with_typed_diagnostics() {
  let dir = prepare_dir("bad-bitcode");
  let mut options = ContextOptions::new();
  options.capture_diagnostics = true;
  let mut context = expect_context(Context::with_options(options));
  let source = build_input_module(&context);
  let bitcode_buffer = expect_value(source.write_bitcode_to_memory_buffer());
  let bitcode = expect_value(bitcode_buffer.to_vec());
  drop(bitcode_buffer);

  let empty: [u8; 0] = [];
  let empty_error = expect_error(Module::parse_bitcode(&context, &empty[..]));
  assert_error_has_message(empty_error, ErrorKind::InvalidArgument);

  let truncated_bytes = copy_prefix(bitcode.as_slice(), bitcode.len() / 2usize);
  let truncated = expect_error(Module::parse_bitcode(
    &context,
    truncated_bytes.as_slice(),
  ));
  assert_error_has_message(truncated, ErrorKind::InvalidArgument);

  let random = expect_error(Module::parse_bitcode(
    &context,
    "not bitcode".as_bytes(),
  ));
  assert_error_has_message(random, ErrorKind::InvalidArgument);

  let random_buffer = expect_value(MemoryBuffer::from_bytes(
    "not bitcode".as_bytes(),
    "bad-bitcode",
  ));
  let invalid_buffer =
    expect_error(Module::parse_bitcode_buffer(&context, &random_buffer));
  assert_error_has_message(invalid_buffer, ErrorKind::InvalidArgument);

  let bad_path = format!("{}/bad.bc", dir.as_str());
  let view = Path::new(bad_path.as_str());
  expect_std_ok(write(&view, "not bitcode".as_bytes()));
  let invalid_file = expect_error(Module::parse_bitcode_file(
    &context,
    bad_path.as_str(),
  ));
  assert_error_has_message(invalid_file, ErrorKind::InvalidArgument);

  assert(context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);
  cleanup_dir(dir.as_str());
}

@test
func parsed_modules_borrow_context_and_are_independent() {
  let context = expect_context(Context::new());
  let source = build_input_module(&context);
  let ir = expect_string(source.print_to_string());
  let parsed_one = expect_module(Module::parse_ir(&context, ir.as_str()));
  let mut parsed_two = expect_module(Module::parse_ir(&context, ir.as_str()));
  expect_ok(parsed_two.set_identifier("changed-parsed"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let extra = expect_function(parsed_two.add_function("extra", function_type));
  let entry = expect_block(extra.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&parsed_two));
  expect_ok(builder.position_at_end(entry));
  let result = expect_int_value(builder.int_constant(i32_type, 7i64));
  expect_instruction(builder.build_ret(result));
  drop(builder);
  expect_ok(parsed_two.verify());
  expect_ok(parsed_one.verify());
  assert_eq!(expect_string(parsed_one.identifier()).as_str(), "sllvm-parse-ir");
  match parsed_one.named_function("extra") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("sibling parsed module must not change"),
    Result::Err(_) => panic("function lookup must succeed"),
  }
  match parsed_two.named_function("extra") {
    Result::Ok(Option::Some(_)) => {}
    Result::Ok(Option::None) => panic("mutated parsed module must keep its function"),
    Result::Err(_) => panic("function lookup must succeed"),
  }
  drop(parsed_one);
  drop(parsed_two);
  assert(!context.should_discard_value_names());
}
