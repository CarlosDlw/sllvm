// End-to-end compiler pipeline test: build IR, optimize with every typed
// optimization preset, emit an object, link it with the host C compiler driver,
// and run the resulting executable. Exercises only the public sllvm API plus
// std::process.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::Function;
use sllvm::IntPredicate;
use sllvm::IntValue;
use sllvm::Module;
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::run_passes;
use sllvm::targets::host_triple;
use std::env;
use std::fs::remove_dir_all;
use std::path::Path;
use std::process::Command;

const TEST_ROOT: *str = "/tmp/sllvm-7-pass-e2e-tests";

struct TempDir {
  path: String,
}

impl Drop for TempDir {
  func drop(self: *mut TempDir) {
    let view = Path::new((*self).path.as_str());
    match remove_dir_all(&view) {
      Result::Ok(_) => {}
      Result::Err(_) => {}
    }
  }
}

func prepare_dir(name: *str) -> TempDir {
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
  TempDir { path: path }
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

func expect_block<'m, 'ctx>(
  result: Result<BasicBlock<'m, 'ctx>, Error>,
) -> BasicBlock<'m, 'ctx> {
  expect_value(result)
}

func expect_string(result: Result<String, Error>) -> String {
  expect_value(result)
}

func expect_int_value<'m, 'ctx>(
  result: Result<IntValue<'m, 'ctx>, Error>,
) -> IntValue<'m, 'ctx> {
  expect_value(result)
}

func host_machine() -> TargetMachine {
  let target = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
  expect_value(TargetMachine::new(target, triple.as_str(), &options))
}

func build_program<'ctx>(context: *'ctx Context, name: *str) -> Module<'ctx> {
  let mut module = expect_module(Module::new(context, name));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let main_function = expect_function(module.add_function("main", function_type));
  let entry = expect_block(main_function.append_basic_block("entry"));
  let header = expect_block(main_function.append_basic_block("header"));
  let body = expect_block(main_function.append_basic_block("body"));
  let exit = expect_block(main_function.append_basic_block("exit"));
  let mut builder = expect_value(Builder::new(&module));

  expect_ok(builder.position_at_end(entry));
  let zero = expect_int_value(builder.int_constant(i32_type, 0));
  let zero_value = expect_value(zero.to_value());
  expect_ok(builder.position_at_end(entry));
  let _ = expect_value(builder.build_br(header));

  expect_ok(builder.position_at_end(header));
  let index_instruction = expect_value(builder.build_phi(i32_type, "index"));
  let total_instruction = expect_value(builder.build_phi(i32_type, "total"));
  let index = expect_int_value(index_instruction.as_int_value());
  let total = expect_int_value(total_instruction.as_int_value());
  let limit = expect_int_value(builder.int_constant(i32_type, 10));
  let condition = expect_int_value(
    builder.build_icmp(IntPredicate::Slt, index, limit, "continue"),
  );
  let _ = expect_value(builder.build_condbr(condition, body, exit));

  expect_ok(builder.position_at_end(body));
  let one = expect_int_value(builder.int_constant(i32_type, 1));
  let next_index = expect_int_value(builder.build_add(index, one, "index.next"));
  let next_total = expect_int_value(builder.build_add(total, next_index, "total.next"));
  let next_index_value = expect_value(next_index.to_value());
  let next_total_value = expect_value(next_total.to_value());
  let _ = expect_value(builder.build_br(header));

  expect_ok(builder.position_at_end(exit));
  let _ = expect_value(builder.build_ret(total));

  expect_ok(index_instruction.add_phi_incoming(zero_value, entry));
  expect_ok(index_instruction.add_phi_incoming(next_index_value, body));
  expect_ok(total_instruction.add_phi_incoming(zero_value, entry));
  expect_ok(total_instruction.add_phi_incoming(next_total_value, body));
  drop(builder);
  module
}

func select_compiler() -> String {
  match env::var("CC") {
    Result::Ok(value) => {
      if value.as_str().is_empty() {
        panic("CC is set but empty; set CC to a working host compiler driver");
      }
      value
    }
    Result::Err(_) => format!("cc"),
  }
}

func run_tool(compiler: *str, arguments: *[String], purpose: *str) {
  let mut command = Command::new(compiler);
  let mut index = 0usize;
  while index < arguments.len() {
    command = command.arg(arguments[index].as_str());
    index += 1usize;
  }
  match command.output() {
    Result::Ok(output) => {
      if output.status().success() {
        return;
      }
    }
    Result::Err(_) => {}
  }
  panic(
    format!(
      "`{}` failed to {}; set CC to a working host compiler driver",
      compiler,
      purpose,
    )
    .as_str(),
  );
}

func run_program(path: *str) -> u32 {
  let output = match Command::new(path).output() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the optimized executable must start"),
  };
  match output.status().code() {
    Option::Some(code) => code.value(),
    Option::None => panic("the optimized executable must exit normally"),
  }
}

@test
func optimized_programs_preserve_behavior_for_every_preset() {
  let dir = prepare_dir("optimize-emit-link-run");
  let machine = host_machine();
  let compiler = select_compiler();
  let presets: [PassPipelinePreset; 6] = [
    PassPipelinePreset::O0,
    PassPipelinePreset::O1,
    PassPipelinePreset::O2,
    PassPipelinePreset::O3,
    PassPipelinePreset::Os,
    PassPipelinePreset::Oz,
  ];
  let mut index = 0usize;
  while index < presets.len() {
    let preset = presets[index];
    let context = expect_context(Context::new());
    let mut module = build_program(&context, "pass-e2e");
    expect_ok(machine.configure_module(&mut module));
    let mut options = expect_value(PassBuilderOptions::new());
    expect_ok(options.set_verify_each(true));
    expect_ok(options.set_loop_interleaving(true));
    expect_ok(options.set_loop_vectorization(true));
    expect_ok(options.set_slp_vectorization(true));
    expect_ok(options.set_loop_unrolling(true));
    expect_ok(run_passes(&module, preset.pipeline(), &machine, &options));
    expect_ok(module.verify());

    let object_path = format!("{}/{}.o", dir.path.as_str(), preset.name());
    let executable_path = format!("{}/{}", dir.path.as_str(), preset.name());
    expect_ok(machine.emit_object_to_file(&module, object_path.as_str()));
    let link_args: [String; 3] = [
      object_path,
      format!("-o"),
      executable_path,
    ];
    run_tool(
      compiler.as_str(),
      &link_args[..],
      "link the optimized object",
    );
    assert_eq!(run_program(link_args[2].as_str()), 55u32);
    index += 1usize;
  }
}
