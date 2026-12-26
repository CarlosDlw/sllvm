// Phase 8 hardening tests: owner lifecycle stress, edge inputs, repeated
// verification, long and Unicode names, malformed buffers, and stale handles.
// Exercises only the public sllvm API.

use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::ContextOptions;
use sllvm::DIBuilder;
use sllvm::Error;
use sllvm::ErrorKind;

use sllvm::MemoryBuffer;
use sllvm::Module;
use sllvm::PassBuilderOptions;
use sllvm::Target;
use sllvm::TargetData;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::initialize_targets;
use sllvm::targets::host_triple;

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => match error.message() {
      Option::Some(message) => panic(message),
      Option::None => panic("operation must succeed"),
    },
  }
}

func expect_ok(result: Result<(), Error>) {
  expect_value(result);
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_bytes(result: Result<Option<Vec<u8>>, Error>) -> Vec<u8> {
  match expect_value(result) {
    Option::Some(value) => value,
    Option::None => panic("constant bytes must be present"),
  }
}

func expect_error_labeled<T>(result: Result<T, Error>, label: *str) -> Error {
  match result {
    Result::Ok(_) => panic(label),
    Result::Err(error) => error,
  }
}

func assert_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the error kind must match");
  }
}

func assert_error(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("the error kind must match");
  }
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func build_small_module(context: *Context) -> Module {
  let i32_type = expect_value(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_value(
    context.function_type(i32_type, &params[..], false),
  );
  let module = expect_value(Module::new(context, "hardening"));
  let function = expect_value(module.add_function("answer", function_type));
  let entry = expect_value(function.append_basic_block("entry"));
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let value = expect_value(builder.int_constant(i32_type, 42));
  let _ = expect_value(builder.build_ret(value));
  drop(builder);
  module
}

func exercise_owner_loop(index: usize) {
  let mut options = ContextOptions::new();
  options.capture_diagnostics = index % 2usize == 0usize;
  let context = expect_value(Context::with_options(options));
  let module = build_small_module(&context);
  expect_ok(module.verify());
  let printed = expect_value(module.print_to_string());
  assert(printed.contains("define i32 @answer()"));
  drop(module);

  let data = expect_value(TargetData::from_layout("e-m:e-p:64:64-i64:64"));
  let text = expect_value(data.layout_string());
  let again = expect_value(TargetData::from_layout(text.as_str()));
  assert_eq!(expect_value(again.layout_string()).as_str(), text.as_str());
  drop(again);
  drop(data);

  let empty: [u8; 0] = [];
  let buffer = expect_value(MemoryBuffer::from_bytes(&empty[..], "empty-buffer"));
  assert_eq!(buffer.len(), 0usize);
  assert(buffer.is_empty());
  let bytes = expect_value(buffer.bytes());
  assert_eq!(bytes.len(), 0usize);
  let copied = expect_value(buffer.to_vec());
  assert_eq!(copied.len(), 0usize);
  drop(buffer);

  let mut machine_options = expect_value(TargetMachineOptions::new());
  expect_ok(machine_options.set_cpu(""));
  expect_ok(machine_options.set_features(""));
  expect_ok(machine_options.set_abi(""));
  expect_ok(machine_options.set_optimization_level(
    CodeGenOptimizationLevel::None,
  ));
  drop(machine_options);

  let mut pass_options = expect_value(PassBuilderOptions::new());
  expect_ok(pass_options.set_verify_each(false));
  expect_ok(pass_options.set_debug_logging(false));
  expect_ok(pass_options.set_aa_pipeline("basic-aa"));
  expect_ok(pass_options.set_aa_pipeline("basic-aa,globals-aa"));
  drop(pass_options);

  let parsed = expect_value(Module::parse_ir(
    &context,
    "define i32 @seven() {\nentry:\n  ret i32 7\n}\n",
  ));
  expect_ok(parsed.verify());
  let bitcode = expect_value(parsed.write_bitcode_to_memory_buffer());
  let bitcode_bytes = expect_value(bitcode.to_vec());
  let reparsed = expect_value(Module::parse_bitcode(&context, bitcode_bytes.as_slice()));
  expect_ok(reparsed.verify());
  drop(reparsed);
  drop(bitcode);
  drop(parsed);

  let di_module = expect_value(Module::new(&context, "di-empty"));
  let mut di = expect_value(DIBuilder::new(&di_module));
  expect_ok(di.finalize());
  expect_ok(di.finalize());
  drop(di);
  expect_ok(di_module.verify());
  drop(di_module);
  drop(context);
}

@test
func owner_lifecycle_stress_loops_are_clean() {
  expect_ok(initialize_targets());
  let target = expect_value(Target::host());
  let triple = expect_value(host_triple());
  let mut index = 0usize;
  while index < 32usize {
    exercise_owner_loop(index);
    let mut options = expect_value(TargetMachineOptions::new());
    expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
    let machine = expect_value(TargetMachine::new(
      target,
      triple.as_str(),
      &options,
    ));
    let data = expect_value(machine.data_layout());
    assert(expect_value(data.pointer_size()) > 0u32);
    drop(machine);
    drop(options);
    index += 1usize;
  }
}

@test
func edge_empty_modules_and_repeated_verification() {
  let context = expect_value(Context::new());
  let module = expect_value(Module::new(&context, ""));
  let empty_ir = expect_value(module.print_to_string());
  let mut round = 0usize;
  while round < 16usize {
    expect_ok(module.verify());
    let again = expect_value(module.print_to_string());
    assert_eq!(again.as_str(), empty_ir.as_str());
    round += 1usize;
  }
  let void_type = expect_value(context.void_type());
  let no_params: [Type; 0] = [];
  let void_fn_type = expect_value(
    context.function_type(void_type, &no_params[..], false),
  );
  let declaration = expect_value(module.add_function("", void_fn_type));
  expect_ok(declaration.verify());
  expect_ok(module.verify());

  let i32_type = expect_value(context.int32_type());
  let i32_fn_type = expect_value(
    context.function_type(i32_type, &no_params[..], false),
  );
  let broken = expect_value(module.add_function("broken", i32_fn_type));
  let broken_entry = expect_value(broken.append_basic_block("entry"));
  assert_error(
    expect_error(module.verify()),
    ErrorKind::VerifyFailed,
    "Basic Block in function 'broken' does not have terminator!\nlabel %entry\n",
  );
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(broken_entry));
  let zero = expect_value(builder.int_constant(i32_type, 0));
  let _ = expect_value(builder.build_ret(zero));
  drop(builder);
  let mut fixes = 0usize;
  while fixes < 8usize {
    expect_ok(module.verify());
    fixes += 1usize;
  }
}

@test
func edge_huge_widths_zero_lengths_and_long_unicode_names() {
  let context = expect_value(Context::new());
  let huge = expect_value(context.int_type(4096u32));
  assert_eq!(expect_value(huge.integer_bit_width()), 4096u32);
  let huge_value = expect_value(context.const_int(huge, 7u64, false));
  assert(expect_value(huge_value.value_type()).is_same(huge));
  assert(expect_value(huge_value.print_to_string()).contains("4096"));
  let i8_type = expect_value(context.int8_type());
  let zero_array_type = expect_value(context.array_type(i8_type, 0u64));
  assert_eq!(expect_value(zero_array_type.array_length()), 0u64);
  let empty_elements: [sllvm::ConstantValue; 0] = [];
  let empty_array = expect_value(context.const_array(i8_type, &empty_elements[..]));
  let empty_array_text = expect_value(empty_array.print_to_string());
  assert(empty_array_text.as_str().contains("zeroinitializer") || empty_array_text.as_str().contains("[]"));
  let empty_fields: [sllvm::ConstantValue; 0] = [];
  let empty_struct = expect_value(context.const_struct(&empty_fields[..], true));
  let empty_struct_type = expect_value(empty_struct.value_type());
  assert_eq!(empty_struct_type.struct_element_count().unwrap(), 0usize);
  let empty_string_bytes: [u8; 0] = [];
  let empty_text = expect_value(context.const_string(&empty_string_bytes[..], false));
  assert_eq!(expect_bytes(empty_text.string_bytes()).len(), 0usize);

  let module = expect_value(Module::new(&context, "names"));
  let i32_type = expect_value(context.int32_type());
  let no_params: [Type; 0] = [];
  let fn_type = expect_value(
    context.function_type(i32_type, &no_params[..], false),
  );
  let unicode_fn = expect_value(module.add_function("λ \"quoted\" \\ path", fn_type));
  assert_eq!(expect_value(unicode_fn.name()).as_str(), "λ \"quoted\" \\ path");
  let entry = expect_value(unicode_fn.append_basic_block("entrée_🦀"));
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let value = expect_value(builder.int_constant(i32_type, 7));
  let _ = expect_value(builder.build_ret(value));
  drop(builder);
  expect_ok(module.verify());
  assert_eq!(expect_value(entry.name()).as_str(), "entrée_🦀");
  let ir = expect_value(module.print_to_string());
  assert(ir.contains("define i32"));

  let mut long_name = String::with_capacity(8192usize);
  let chunk = "abcdefghijklmnopqrstuvwxyz0123456789";
  let mut index = 0usize;
  while index < 100usize {
    long_name.push_str(chunk);
    index += 1usize;
  }
  assert_eq!(long_name.len(), 3600usize);
  let long_fn = expect_value(module.add_function(long_name.as_str(), fn_type));
  assert_eq!(expect_value(long_fn.name()).as_str(), long_name.as_str());
  let long_entry = expect_value(long_fn.append_basic_block("entry"));
  let mut builder2 = expect_value(Builder::new(&module));
  expect_ok(builder2.position_at_end(long_entry));
  let value2 = expect_value(builder2.int_constant(i32_type, 9));
  let _ = expect_value(builder2.build_ret(value2));
  drop(builder2);
  expect_ok(module.verify());

  let long_metadata = expect_value(context.md_string(long_name.as_str()));
  assert_eq!(
    expect_bytes(long_metadata.string_bytes()).len(),
    long_name.len(),
  );
  let metadata_text = expect_value(long_metadata.print_to_string());
  assert(metadata_text.len() > 3600usize);
}

@test
func edge_retarget_overwrite_and_malformed_buffers() {
  let context = expect_value(Context::new());
  let mut module = expect_value(Module::new(&context, "retarget"));
  expect_ok(module.set_target_triple("x86_64-unknown-linux-gnu"));
  expect_ok(module.set_data_layout("e-m:e-p:64:64"));
  expect_ok(module.set_target_triple("aarch64-unknown-linux-gnu"));
  expect_ok(module.set_data_layout("e-m:e-p:64:64:64-i64:64-n32:64-S128"));
  expect_ok(module.set_target_triple("x86_64-unknown-linux-gnu"));
  expect_ok(module.set_data_layout(""));
  expect_ok(module.verify());

  let empty_bytes: [u8; 0] = [];
  let empty_error = expect_error(Module::parse_bitcode(&context, &empty_bytes[..]));
  assert_kind(empty_error, ErrorKind::InvalidArgument);
  let mut random_bytes: [u8; 4] = [0u8, 1u8, 2u8, 3u8];
  let random_error = expect_error(Module::parse_bitcode(&context, &random_bytes[..]));
  assert_kind(random_error, ErrorKind::InvalidArgument);
  let invalid_ir: [u8; 3] = [0x61u8, 0xffu8, 0x62u8];
  let buffer = expect_value(MemoryBuffer::from_bytes(&invalid_ir[..], "invalid-utf8-ir"));
  let buffer_error = expect_error(Module::parse_ir_buffer(&context, &buffer));
  assert(buffer_error.kind() == ErrorKind::InvalidArgument || buffer_error.kind() == ErrorKind::InvalidUtf8);
  drop(buffer);

  let missing = expect_error(Module::parse_bitcode_file(&context, "/tmp/sllvm-hardening-absent-bitcode"));
  assert_kind(missing, ErrorKind::IoFailed);
}

@test
func stale_handle_families_return_typed_errors() {
  expect_ok(initialize_targets());
  let context = expect_value(Context::new());
  let module = expect_value(Module::new(&context, "stale"));
  let i32_type = expect_value(context.int32_type());
  let no_params: [Type; 0] = [];
  let fn_type = expect_value(
    context.function_type(i32_type, &no_params[..], false),
  );

  let function = expect_value(module.add_function("gone", fn_type));
  let entry = expect_value(function.append_basic_block("entry"));
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let value = expect_value(builder.int_constant(i32_type, 1));
  let instruction = expect_value(builder.build_ret(value));
  drop(builder);
  let value_handle = expect_value(instruction.to_value());
  expect_ok(function.delete_basic_block(entry));
  assert_error(
    expect_error_labeled(value_handle.kind(), "stale value kind"),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error_labeled(instruction.name(), "stale instruction name"),
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );
  assert_error(
    expect_error_labeled(entry.name(), "stale block name"),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );

  let param_types: [Type; 1] = [i32_type];
  let param_fn_type = expect_value(
    context.function_type(i32_type, &param_types[..], false),
  );
  let param_fn = expect_value(module.add_function("with_param", param_fn_type));
  let parameter = expect_value(param_fn.param(0usize));
  let function_value = param_fn.as_value();
  let comdat = expect_value(module.comdat("stale.comdat"));
  let named = expect_value(module.named_metadata_or_insert("stale.named"));

  let stale_global = expect_value(module.add_global("stale_global", i32_type));
  let stale_global_value = expect_value(stale_global.to_value());
  expect_ok(stale_global.delete());
  assert_error(
    expect_error_labeled(stale_global_value.kind(), "stale global value kind"),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error_labeled(stale_global.to_value(), "stale global to_value"),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  assert_error(
    expect_error_labeled(function.name(), "stale function name"),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  assert_error(
    expect_error_labeled(function.linkage(), "stale function linkage"),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  assert_error(
    expect_error_labeled(function.function_type(), "stale function type"),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  assert_error(
    expect_error_labeled(function.param(0usize), "stale function param"),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  assert_error(
    expect_error_labeled(function.to_value(), "stale function to_value"),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  assert_error(
    expect_error_labeled(parameter.name(), "stale parameter name"),
    ErrorKind::InvalidArgument,
    "parameter is no longer valid",
  );
  assert_error(
    expect_error_labeled(parameter.param_type(), "stale parameter type"),
    ErrorKind::InvalidArgument,
    "parameter is no longer valid",
  );
  assert_error(
    expect_error_labeled(parameter.to_value(), "stale parameter to_value"),
    ErrorKind::InvalidArgument,
    "parameter is no longer valid",
  );
  assert_error(
    expect_error_labeled(function_value.name(), "stale function value name"),
    ErrorKind::InvalidArgument,
    "function value is no longer valid",
  );
  assert_error(
    expect_error_labeled(function_value.function_type(), "stale function value type"),
    ErrorKind::InvalidArgument,
    "function value is no longer valid",
  );
  assert_error(
    expect_error_labeled(comdat.selection_kind(), "stale comdat kind"),
    ErrorKind::InvalidArgument,
    "comdat is no longer valid",
  );
  assert_error(
    expect_error_labeled(named.name(), "stale named metadata name"),
    ErrorKind::InvalidArgument,
    "named metadata is no longer valid",
  );
  let address_fn = expect_value(module.add_function("address_fn", fn_type));
  let address_block = expect_value(address_fn.append_basic_block("address"));
  let removable = expect_value(address_fn.append_basic_block("removable"));
  let block_address = expect_value(address_fn.block_address(address_block));
  expect_ok(address_fn.delete_basic_block(removable));
  assert_error(
    expect_error_labeled(block_address.to_value(), "stale block address"),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error_labeled(block_address.function(), "stale block address function"),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );

  let other_context = expect_value(Context::new());
  let foreign_type = expect_value(other_context.int64_type());
  assert_kind(
    expect_error_labeled(module.add_global("foreign_type", foreign_type), "foreign global type"),
    ErrorKind::WrongOwner,
  );
  let other = expect_value(Module::new(&context, "other"));
  let foreign_func = expect_value(other.add_function("foreign", fn_type));
  let foreign_block = expect_value(foreign_func.append_basic_block("entry"));
  assert_error(
    expect_error_labeled(function.insert_basic_block_before(foreign_block, "x"), "stale function insert"),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  let sibling = expect_value(module.add_function("sibling", fn_type));
  let sibling_block = expect_value(sibling.append_basic_block("entry"));
  let fresh_gone = match expect_value(module.named_function("gone")) {
    Option::Some(value) => value,
    Option::None => panic("fresh function lookup must succeed"),
  };
  assert_error(
    expect_error_labeled(
      fresh_gone.insert_basic_block_before(foreign_block, "x"),
      "foreign module block insert",
    ),
    ErrorKind::WrongOwner,
    "basic block belongs to a different LLVM module",
  );
  assert_error(
    expect_error_labeled(
      fresh_gone.insert_basic_block_before(sibling_block, "x"),
      "other function block insert",
    ),
    ErrorKind::InvalidArgument,
    "basic block does not belong to function",
  );
  let _ = other;
  let _ = module;
}
