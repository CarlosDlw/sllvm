// Integration tests for module IR and bitcode output plus function
// verification. They use only the public sllvm API.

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
use std::fs::metadata;
use std::fs::read;
use std::fs::remove_dir_all;
use std::fs::write;
use std::io::Error as IoError;
use std::path::Path;

const TEST_ROOT: *str = "/tmp/sllvm-5a-module-output-tests";

func prepare_dir(name: *str) -> String {
  let root = Path::new(TEST_ROOT);
  match remove_dir_all(&root) {
    Result::Ok(_) => {}
    Result::Err(_) => {}
  }
  let path = format!("{}/{}", TEST_ROOT, name);
  let view = Path::new(path.as_str());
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
    Result::Err(_) => panic("module creation must succeed"),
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

func expect_buffer(result: Result<MemoryBuffer, Error>) -> MemoryBuffer {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("bitcode buffer creation must succeed"),
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("IR printing must succeed"),
  }
}

func expect_vec(result: Result<Vec<u8>, Error>) -> Vec<u8> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("buffer copy must succeed"),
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

func read_file(path: *str) -> Vec<u8> {
  let view = Path::new(path);
  match read(&view) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("test file read must succeed"),
  }
}

func write_file(path: *str, bytes: *[u8]) {
  let view = Path::new(path);
  match write(&view, bytes) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test file write must succeed"),
  }
}

func assert_missing(path: *str) {
  let view = Path::new(path);
  match metadata(&view) {
    Result::Ok(_) => panic("the path must not exist"),
    Result::Err(_) => {}
  }
}

func assert_bytes_equal(actual: *[u8], expected: *[u8]) {
  assert_eq!(actual.len(), expected.len());
  let mut index = 0usize;
  while index < expected.len() {
    assert_eq!(actual[index], expected[index]);
    index += 1usize;
  }
}

func assert_verify_failed(error: Error) {
  let kind = error.kind();
  assert(kind == ErrorKind::VerifyFailed);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("verification failure must carry a message"),
  }
}

func build_answer_module<'ctx>(context: *'ctx Context) -> Module<'ctx> {
  let module = expect_module(Module::new(context, "output-module"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("answer", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let answer = expect_int_value(builder.int_constant(i32_type, 42));
  expect_instruction(builder.build_ret(answer));
  drop(builder);
  expect_ok(module.verify());
  module
}

@test
func module_writes_ir_and_bitcode_to_memory_and_files() {
  let dir = prepare_dir("files");
  let context = expect_context(Context::new());
  let mut module = build_answer_module(&context);
  let ir = expect_string(module.print_to_string());
  let ir_path = format!("{}/module.ll", dir.as_str());
  expect_ok(module.write_ir_to_file(ir_path.as_str()));
  let read_ir = read_file(ir_path.as_str());
  assert_bytes_equal(read_ir.as_slice(), ir.as_bytes());
  expect_ok(module.set_identifier("output-module-renamed"));
  let updated_ir = expect_string(module.print_to_string());
  expect_ok(module.write_ir_to_file(ir_path.as_str()));
  let read_updated = read_file(ir_path.as_str());
  assert_bytes_equal(read_updated.as_slice(), updated_ir.as_bytes());

  let first_buffer = expect_buffer(module.write_bitcode_to_memory_buffer());
  assert(!first_buffer.is_empty());
  let first_bytes = expect_vec(first_buffer.to_vec());
  assert(first_bytes.len() >= 4usize);
  assert_eq!(first_bytes[0], 66u8);
  assert_eq!(first_bytes[1], 67u8);
  assert_eq!(first_bytes[2], 192u8);
  assert_eq!(first_bytes[3], 222u8);
  match first_buffer.bytes() {
    Result::Ok(view) => assert_bytes_equal(view, first_bytes.as_slice()),
    Result::Err(_) => panic("bitcode buffer view must succeed"),
  }
  let second_buffer = expect_buffer(module.write_bitcode_to_memory_buffer());
  let second_bytes = expect_vec(second_buffer.to_vec());
  assert_bytes_equal(second_bytes.as_slice(), first_bytes.as_slice());

  let bitcode_path = format!("{}/module.bc", dir.as_str());
  expect_ok(module.write_bitcode_to_file(bitcode_path.as_str()));
  let read_bitcode = read_file(bitcode_path.as_str());
  assert_bytes_equal(read_bitcode.as_slice(), first_bytes.as_slice());

  let invalid_path =
    expect_error(module.write_ir_to_file(""));
  assert(invalid_path.kind() == ErrorKind::InvalidArgument);
  let nul_path = expect_error(module.write_bitcode_to_file("bad\u{0}path"));
  assert(nul_path.kind() == ErrorKind::NulInString);

  let target_dir = format!("{}/existing-dir", dir.as_str());
  let view = Path::new(target_dir.as_str());
  expect_std_ok(create_dir_all(&view));
  let sentinel = format!("{}/sentinel.txt", target_dir.as_str());
  let marker: [u8; 3] = [1u8, 2u8, 3u8];
  write_file(sentinel.as_str(), &marker[..]);
  let failed = expect_error(module.write_ir_to_file(target_dir.as_str()));
  assert(failed.kind() == ErrorKind::IoFailed);
  assert_missing(format!("{}.sllvm-tmp.0", target_dir.as_str()).as_str());
  let read_sentinel = read_file(sentinel.as_str());
  assert_bytes_equal(read_sentinel.as_slice(), &marker[..]);
  cleanup_dir(dir.as_str());
}

@test
func function_verification_reports_valid_and_invalid_functions() {
  let mut options = ContextOptions::new();
  options.capture_diagnostics = true;
  let mut context = expect_context(Context::with_options(options));
  let module = expect_module(Module::new(&context, "verify-functions"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let valid_declaration = expect_function(module.add_function("declaration", function_type));
  expect_ok(valid_declaration.verify());
  let broken = expect_function(module.add_function("broken", function_type));
  expect_block(broken.append_basic_block("entry"));
  let error = expect_error(broken.verify());
  assert_verify_failed(error);
  assert(context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);

  let valid = expect_function(module.add_function("valid", function_type));
  let entry = expect_block(valid.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let value = expect_int_value(builder.int_constant(i32_type, 7));
  expect_instruction(builder.build_ret(value));
  expect_ok(valid.verify());
  assert(context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);
  drop(builder);
  drop(module);
  match context.take_diagnostics() {
    Result::Ok(entries) => assert_eq!(entries.len(), 0usize),
    Result::Err(_) => panic("taking an empty diagnostic buffer must succeed"),
  }
}
