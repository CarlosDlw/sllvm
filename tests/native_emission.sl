// Integration tests for native target-machine emission: CodeGenFileType,
// host object/assembly output, atomic file output, configuration and
// verification gates, error preservation, determinism, combined outputs, and
// stale handle invalidation. Exercises only the public sllvm API.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::CodeGenFileType;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::InstructionValue;
use sllvm::IntPredicate;
use sllvm::IntValue;
use sllvm::MemoryBuffer;
use sllvm::Module;
use sllvm::Parameter;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::targets::host_triple;
use std::fs::read;
use std::fs::remove_dir_all;
use std::fs::write;
use std::path::Path;

const TEST_ROOT: *str = "/tmp/sllvm-6c-native-emission-tests";

func prepare_case(name: *str) -> String {
  let path = format!("{}/{}", TEST_ROOT, name);
  let view = Path::new(path.as_str());
  match remove_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => {}
  }
  match std::fs::create_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test directory creation must succeed"),
  }
  path
}

func cleanup_case(path: *str) {
  let view = Path::new(path);
  match remove_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test directory cleanup must succeed"),
  }
}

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

func assert_error(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("the error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the error message must match");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

func assert_kind_nonempty(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message.is_empty() {
        panic("the error message must not be empty");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

func assert_nul_in_string(error: Error, position: usize) {
  if error.kind() != ErrorKind::NulInString {
    panic("the error kind must be NulInString");
  }
  match error.message() {
    Option::Some(message) => {
      let expected = format!("interior zero byte at position {}", position);
      assert_eq!(message, expected.as_str());
    }
    Option::None => panic("the NUL error must carry its offset"),
  }
}

func expect_context(result: Result<Context, Error>) -> Context {
  expect_value(result)
}

func expect_module<'ctx>(result: Result<Module<'ctx>, Error>) -> Module<'ctx> {
  expect_value(result)
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  expect_value(result)
}

func expect_function<'m, 'ctx>(
  result: Result<Function<'m, 'ctx>, Error>,
) -> Function<'m, 'ctx> {
  expect_value(result)
}

func expect_parameter<'m, 'ctx>(
  result: Result<Parameter<'m, 'ctx>, Error>,
) -> Parameter<'m, 'ctx> {
  expect_value(result)
}

func expect_block<'m, 'ctx>(
  result: Result<BasicBlock<'m, 'ctx>, Error>,
) -> BasicBlock<'m, 'ctx> {
  expect_value(result)
}

func expect_builder<'m, 'ctx>(
  result: Result<Builder<'m, 'ctx>, Error>,
) -> Builder<'m, 'ctx> {
  expect_value(result)
}

func expect_instruction<'m, 'ctx>(
  result: Result<InstructionValue<'m, 'ctx>, Error>,
) -> InstructionValue<'m, 'ctx> {
  expect_value(result)
}

func expect_int_value<'m, 'ctx>(
  result: Result<IntValue<'m, 'ctx>, Error>,
) -> IntValue<'m, 'ctx> {
  expect_value(result)
}

func expect_buffer(result: Result<MemoryBuffer, Error>) -> MemoryBuffer {
  expect_value(result)
}

func expect_string(result: Result<String, Error>) -> String {
  expect_value(result)
}

func read_file(path: *str) -> Vec<u8> {
  let view = Path::new(path);
  match read(&view) {
    Result::Ok(bytes) => bytes,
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

func host_machine(level: CodeGenOptimizationLevel) -> TargetMachine {
  let target = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(level));
  expect_value(TargetMachine::new(target, triple.as_str(), &options))
}

func assert_bytes_equal(left: *[u8], right: *[u8]) {
  assert_eq!(left.len(), right.len());
  let mut index = 0usize;
  while index < left.len() {
    if left[index] != right[index] {
      panic("byte sequences must match");
    }
    index += 1usize;
  }
}

func bytes_contain(haystack: *[u8], needle: *str) -> bool {
  let wanted = needle.as_bytes();
  if wanted.len() == 0usize {
    return true;
  }
  if haystack.len() < wanted.len() {
    return false;
  }
  let limit = haystack.len() - wanted.len();
  let mut start = 0usize;
  while start <= limit {
    let mut matched = true;
    let mut offset = 0usize;
    while offset < wanted.len() {
      if haystack[start + offset] != wanted[offset] {
        matched = false;
        break;
      }
      offset += 1usize;
    }
    if matched {
      return true;
    }
    start += 1usize;
  }
  false
}

func expected_host_elf_machine(triple: *str) -> u32 {
  if triple.contains("x86_64") {
    return 62u32;
  }
  if triple.contains("aarch64") {
    return 183u32;
  }
  panic("unsupported host triple for ELF machine expectation");
}

func assert_elf_object(bytes: *[u8], expected_machine: u32) {
  assert(bytes.len() >= 64usize);
  assert_eq!(bytes[0], 127u8);
  assert_eq!(bytes[1], 69u8);
  assert_eq!(bytes[2], 76u8);
  assert_eq!(bytes[3], 70u8);
  assert_eq!(bytes[4], 2u8);
  assert_eq!(bytes[5], 1u8);
  assert_eq!(bytes[6], 1u8);
  assert_eq!(bytes[16], 1u8);
  assert_eq!(bytes[17], 0u8);
  let machine = (bytes[18] as u32) | ((bytes[19] as u32) << 8u32);
  assert_eq!(machine, expected_machine);
}

func populate_program(module: *Module) {
  let context = module.context();
  let i32_type = expect_type(context.int32_type());

  let main_params: [Type; 0] = [];
  let main_type = expect_type(context.function_type(i32_type, &main_params[..], false));
  let main_function = expect_function(module.add_function("main", main_type));
  let main_entry = expect_block(main_function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(module));
  expect_ok(builder.position_at_end(main_entry));
  let answer = expect_int_value(builder.int_constant(i32_type, 42));
  expect_instruction(builder.build_ret(answer));

  let loop_params: [Type; 1] = [i32_type];
  let loop_type = expect_type(context.function_type(i32_type, &loop_params[..], false));
  let loop_function = expect_function(module.add_function("sum_loop", loop_type));
  let n_parameter = expect_parameter(loop_function.param(0usize));
  expect_ok(n_parameter.set_name("n"));
  let n = expect_int_value(n_parameter.as_int_value());
  let entry = expect_block(loop_function.append_basic_block("entry"));
  let header = expect_block(loop_function.append_basic_block("header"));
  let body = expect_block(loop_function.append_basic_block("body"));
  let exit = expect_block(loop_function.append_basic_block("exit"));

  expect_ok(builder.position_at_end(entry));
  let zero = expect_int_value(builder.int_constant(i32_type, 0));
  let zero_value = expect_value(zero.to_value());
  expect_instruction(builder.build_br(header));

  expect_ok(builder.position_at_end(header));
  let index_phi_instruction = expect_instruction(builder.build_phi(i32_type, "index"));
  let sum_phi_instruction = expect_instruction(builder.build_phi(i32_type, "total"));
  let index_phi = expect_int_value(index_phi_instruction.as_int_value());
  let sum_phi = expect_int_value(sum_phi_instruction.as_int_value());
  let condition = expect_int_value(
    builder.build_icmp(IntPredicate::Slt, index_phi, n, "continue"),
  );
  expect_instruction(builder.build_condbr(condition, body, exit));

  expect_ok(builder.position_at_end(body));
  let sum_next = expect_int_value(builder.build_add(sum_phi, index_phi, "sum.next"));
  let one = expect_int_value(builder.int_constant(i32_type, 1));
  let index_next = expect_int_value(builder.build_add(index_phi, one, "index.next"));
  let sum_next_value = expect_value(sum_next.to_value());
  let index_next_value = expect_value(index_next.to_value());
  expect_instruction(builder.build_br(header));

  expect_ok(builder.position_at_end(exit));
  expect_instruction(builder.build_ret(sum_phi));

  expect_ok(index_phi_instruction.add_phi_incoming(zero_value, entry));
  expect_ok(index_phi_instruction.add_phi_incoming(index_next_value, body));
  expect_ok(sum_phi_instruction.add_phi_incoming(zero_value, entry));
  expect_ok(sum_phi_instruction.add_phi_incoming(sum_next_value, body));
  drop(builder);
}

@test
func codegen_file_type_codes_names_and_equality_are_strict() {
  assert_eq!(CodeGenFileType::Assembly.code(), 0u32);
  assert_eq!(CodeGenFileType::Object.code(), 1u32);
  assert_eq!(CodeGenFileType::Unknown(7u32).code(), 7u32);
  assert_eq!(CodeGenFileType::Assembly.name(), "Assembly");
  assert_eq!(CodeGenFileType::Object.name(), "Object");
  assert_eq!(CodeGenFileType::Unknown(7u32).name(), "Unknown");
  assert(CodeGenFileType::Assembly == CodeGenFileType::Assembly);
  assert(CodeGenFileType::Object == CodeGenFileType::Object);
  assert(CodeGenFileType::Unknown(7u32) == CodeGenFileType::Unknown(7u32));
  assert(CodeGenFileType::Assembly != CodeGenFileType::Object);
  assert(CodeGenFileType::Assembly != CodeGenFileType::Unknown(0u32));
  assert(CodeGenFileType::Object != CodeGenFileType::Unknown(1u32));
  assert(CodeGenFileType::Unknown(7u32) != CodeGenFileType::Unknown(8u32));
  let copied = CodeGenFileType::Object;
  let cloned = copied.clone();
  assert_eq!(cloned.code(), 1u32);
}

@test
func native_emission_emits_host_object_and_assembly_at_both_levels() {
  let host = expect_string(host_triple());
  let expected_machine = expected_host_elf_machine(host.as_str());
  let levels: [CodeGenOptimizationLevel; 2] = [
    CodeGenOptimizationLevel::None,
    CodeGenOptimizationLevel::Default,
  ];
  let mut level_index = 0usize;
  while level_index < levels.len() {
    let machine = host_machine(levels[level_index]);
    let context = expect_context(Context::new());
    let mut module = expect_module(Module::new(&context, "native-program"));
    populate_program(&module);
    expect_ok(machine.configure_module(&mut module));

    let object = expect_buffer(machine.emit_object_to_memory_buffer(&module));
    assert!(object.len() > 64usize);
    match object.bytes() {
      Result::Ok(object_bytes) => {
        assert_elf_object(object_bytes, expected_machine);
        assert!(bytes_contain(object_bytes, "main"));
        assert!(bytes_contain(object_bytes, "sum_loop"));
      }
      Result::Err(_) => panic("object buffer bytes must be accessible"),
    }

    let assembly = expect_buffer(machine.emit_assembly_to_memory_buffer(&module));
    match assembly.bytes() {
      Result::Ok(assembly_bytes) => {
        assert!(assembly.len() > 32usize);
        assert!(bytes_contain(assembly_bytes, "main"));
        assert!(bytes_contain(assembly_bytes, "sum_loop"));
        assert!(bytes_contain(assembly_bytes, ".globl"));
      }
      Result::Err(_) => panic("assembly buffer bytes must be accessible"),
    }
    level_index += 1usize;
  }
}

@test
func native_emission_writes_atomic_files_and_preserves_failures() {
  let dir = prepare_case("atomic-files");
  let object_path = format!("{}/program.o", dir.as_str());
  let assembly_path = format!("{}/program.s", dir.as_str());
  let sentinel: [u8; 10] = [115u8, 101u8, 110u8, 116u8, 105u8, 110u8, 101u8, 108u8, 33u8, 10u8];
  write_file(object_path.as_str(), &sentinel[..]);
  write_file(assembly_path.as_str(), &sentinel[..]);

  let machine = host_machine(CodeGenOptimizationLevel::None);
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "native-files"));
  populate_program(&module);

  let unconfigured = expect_error(
    machine.emit_object_to_file(&module, object_path.as_str()),
  );
  assert_error(
    unconfigured,
    ErrorKind::EmitFailed,
    "module target triple is empty; call configure_module before emitting",
  );
  assert_bytes_equal(read_file(object_path.as_str()).as_slice(), &sentinel[..]);
  assert_bytes_equal(read_file(assembly_path.as_str()).as_slice(), &sentinel[..]);

  expect_ok(machine.configure_module(&mut module));
  let unknown = expect_error(machine.emit_to_file(
    &module,
    CodeGenFileType::Unknown(2u32),
    object_path.as_str(),
  ));
  assert_error(
    unknown,
    ErrorKind::InvalidArgument,
    "codegen file type code is not supported",
  );
  assert_bytes_equal(read_file(object_path.as_str()).as_slice(), &sentinel[..]);

  expect_ok(machine.emit_object_to_file(&module, object_path.as_str()));
  let object_bytes = read_file(object_path.as_str());
  let host = expect_string(host_triple());
  assert_elf_object(object_bytes.as_slice(), expected_host_elf_machine(host.as_str()));
  assert!(!bytes_contain(object_bytes.as_slice(), "sentinel"));

  expect_ok(machine.emit_assembly_to_file(&module, assembly_path.as_str()));
  let assembly_bytes = read_file(assembly_path.as_str());
  assert!(bytes_contain(assembly_bytes.as_slice(), "main"));
  assert!(bytes_contain(assembly_bytes.as_slice(), "sum_loop"));
  assert!(!bytes_contain(assembly_bytes.as_slice(), "sentinel"));

  assert_error(
    expect_error(machine.emit_object_to_file(&module, "")),
    ErrorKind::InvalidArgument,
    "path must not be empty",
  );
  assert_nul_in_string(
    expect_error(machine.emit_assembly_to_file(&module, "bad\u{0}path")),
    3usize,
  );
  let missing_path = format!("{}/missing/subdir/out.o", dir.as_str());
  let missing = expect_error(machine.emit_object_to_file(
    &module,
    missing_path.as_str(),
  ));
  assert_kind_nonempty(missing, ErrorKind::IoFailed);

  let mut invalid_context = expect_context(Context::new());
  let mut invalid_module = expect_module(Module::new(&invalid_context, "invalid"));
  let i32_type = expect_type(invalid_context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(invalid_context.function_type(i32_type, &params[..], false));
  let broken = expect_function(invalid_module.add_function("broken", function_type));
  let _entry = expect_block(broken.append_basic_block("entry"));
  expect_ok(machine.configure_module(&mut invalid_module));
  let verify_failed = expect_error(
    machine.emit_object_to_file(&invalid_module, object_path.as_str()),
  );
  assert_kind_nonempty(verify_failed, ErrorKind::VerifyFailed);
  assert_elf_object(read_file(object_path.as_str()).as_slice(), expected_host_elf_machine(host.as_str()));
  cleanup_case(dir.as_str());
}

@test
func native_emission_gates_configuration_verification_and_file_type() {
  let machine = host_machine(CodeGenOptimizationLevel::None);
  let context = expect_context(Context::new());
  let mut fresh = expect_module(Module::new(&context, "gates-fresh"));
  let empty_triple = expect_error(machine.emit_object_to_memory_buffer(&fresh));
  assert_error(
    empty_triple,
    ErrorKind::EmitFailed,
    "module target triple is empty; call configure_module before emitting",
  );

  let host = expect_string(host_triple());
  let host_layout = match machine.data_layout() {
    Result::Ok(layout) => expect_string(layout.layout_string()),
    Result::Err(_) => panic("target-machine layout must be readable"),
  };
  let mut empty_layout = expect_module(Module::new(&context, "gates-layout"));
  expect_ok(empty_layout.set_target_triple(host.as_str()));
  let layout_failure = expect_error(machine.emit_assembly_to_memory_buffer(&empty_layout));
  assert_error(
    layout_failure,
    ErrorKind::EmitFailed,
    "module data layout is empty; call configure_module before emitting",
  );

  let mut mismatched_triple = expect_module(Module::new(&context, "gates-triple"));
  expect_ok(mismatched_triple.set_target_triple("aarch64-unknown-linux-gnu"));
  expect_ok(mismatched_triple.set_data_layout(host_layout.as_str()));
  let triple_failure = expect_error(
    machine.emit_object_to_memory_buffer(&mismatched_triple),
  );
  assert_error(
    triple_failure,
    ErrorKind::EmitFailed,
    "module target triple does not match target machine triple",
  );

  let mut mismatched_layout = expect_module(Module::new(&context, "gates-data"));
  expect_ok(mismatched_layout.set_target_triple(host.as_str()));
  expect_ok(mismatched_layout.set_data_layout("e-p:32:32"));
  let data_failure = expect_error(
    machine.emit_assembly_to_memory_buffer(&mismatched_layout),
  );
  assert_error(
    data_failure,
    ErrorKind::EmitFailed,
    "module data layout does not match target machine data layout",
  );

  let mut valid = expect_module(Module::new(&context, "gates-valid"));
  populate_program(&valid);
  expect_ok(machine.configure_module(&mut valid));
  let unknown = expect_error(machine.emit_to_memory_buffer(
    &valid,
    CodeGenFileType::Unknown(9u32),
  ));
  assert_error(
    unknown,
    ErrorKind::InvalidArgument,
    "codegen file type code is not supported",
  );
  assert_error(
    expect_error(machine.emit_to_memory_buffer(
      &valid,
      CodeGenFileType::Unknown(0u32),
    )),
    ErrorKind::InvalidArgument,
    "codegen file type code is not supported",
  );

  let mut invalid_context = expect_context(Context::new());
  let mut invalid_module = expect_module(Module::new(&invalid_context, "gates-broken"));
  let i32_type = expect_type(invalid_context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(invalid_context.function_type(i32_type, &params[..], false));
  let broken = expect_function(invalid_module.add_function("broken", function_type));
  let _entry = expect_block(broken.append_basic_block("entry"));
  expect_ok(machine.configure_module(&mut invalid_module));
  let verification = expect_error(
    machine.emit_object_to_memory_buffer(&invalid_module),
  );
  assert_kind_nonempty(verification, ErrorKind::VerifyFailed);
}

@test
func native_emission_is_deterministic_and_coexists_with_ir_and_bitcode() {
  let machine = host_machine(CodeGenOptimizationLevel::Default);
  let context = expect_context(Context::new());
  let mut first = expect_module(Module::new(&context, "deterministic-program"));
  populate_program(&first);
  expect_ok(machine.configure_module(&mut first));
  let ir = expect_string(first.print_to_string());
  assert!(ir.as_str().contains("define i32 @main"));
  assert!(ir.as_str().contains("define i32 @sum_loop"));
  let bitcode = expect_buffer(first.write_bitcode_to_memory_buffer());
  assert!(!bitcode.is_empty());
  let bitcode_vec = expect_value(bitcode.to_vec());
  assert!(bitcode_vec.len() >= 4usize);
  assert_eq!(bitcode_vec[0], 66u8);
  assert_eq!(bitcode_vec[1], 67u8);
  assert_eq!(bitcode_vec[2], 192u8);
  assert_eq!(bitcode_vec[3], 222u8);
  let first_object = expect_buffer(machine.emit_object_to_memory_buffer(&first));
  let first_object_vec = expect_value(first_object.to_vec());
  let first_assembly = expect_buffer(machine.emit_assembly_to_memory_buffer(&first));
  let first_assembly_vec = expect_value(first_assembly.to_vec());

  let mut second = expect_module(Module::new(&context, "deterministic-program"));
  populate_program(&second);
  expect_ok(machine.configure_module(&mut second));
  let second_object = expect_buffer(machine.emit_object_to_memory_buffer(&second));
  let second_object_vec = expect_value(second_object.to_vec());
  let second_assembly = expect_buffer(machine.emit_assembly_to_memory_buffer(&second));
  let second_assembly_vec = expect_value(second_assembly.to_vec());

  assert_bytes_equal(first_object_vec.as_slice(), second_object_vec.as_slice());
  assert_bytes_equal(
    first_assembly_vec.as_slice(),
    second_assembly_vec.as_slice(),
  );
  assert_bytes_equal(ir.as_bytes(), expect_string(second.print_to_string()).as_bytes());
}

@test
func native_emission_invalidates_function_block_and_instruction_handles() {
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "stale-handles"));
  let machine = host_machine(CodeGenOptimizationLevel::None);
  expect_ok(machine.configure_module(&mut module));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 2] = [i32_type, i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("sum", function_type));
  let lhs = expect_int_value(expect_parameter(function.param(0usize)).as_int_value());
  let rhs = expect_int_value(expect_parameter(function.param(1usize)).as_int_value());
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let total = expect_int_value(builder.build_add(lhs, rhs, "total"));
  expect_instruction(builder.build_ret(total));
  drop(builder);

  let emitted = expect_buffer(machine.emit_object_to_memory_buffer(&module));
  assert!(!emitted.is_empty());
  drop(emitted);

  assert_error(
    expect_error(function.add_target_dependent_attr("target-cpu", "")),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  assert_error(
    expect_error(entry.name()),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert_error(
    expect_error(total.to_value()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
}

@test
func native_emission_bumps_epochs_after_llvm_failure() {
  let target = expect_value(Target::by_name("xcore"));
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
  let machine = expect_value(
    TargetMachine::new(target, "xcore-unknown-unknown", &options),
  );
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "xcore-failure"));
  expect_ok(machine.configure_module(&mut module));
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
  let failure = expect_error(machine.emit_object_to_memory_buffer(&module));
  assert_kind_nonempty(failure, ErrorKind::EmitFailed);
  assert_error(
    expect_error(function.add_target_dependent_attr("target-cpu", "")),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  assert_error(
    expect_error(entry.name()),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
}
