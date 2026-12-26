// Integration tests for linking and running emitted native objects and
// assemblies through the host C compiler driver. Exercises only the public
// sllvm API plus std::process.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::Function;
use sllvm::Module;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::targets::host_triple;
use std::env;
use std::fs::read;
use std::fs::remove_dir_all;
use std::path::Path;
use std::process::Command;

const TEST_ROOT: *str = "/tmp/sllvm-6c-native-link-tests";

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

func build_answer_module(context: *Context) -> Module {
  let module = expect_module(Module::new(context, "native-link"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let main_function = expect_function(module.add_function("main", function_type));
  let entry = expect_block(main_function.append_basic_block("entry"));
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let answer = expect_value(builder.int_constant(i32_type, 42));
  let _ = expect_value(builder.build_ret(answer));
  drop(builder);
  module
}

func host_machine() -> TargetMachine {
  let target = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
  expect_value(TargetMachine::new(target, triple.as_str(), &options))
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

func tool_succeeds(compiler: *str, arguments: *[String]) -> bool {
  let mut index = 0usize;
  let mut command = Command::new(compiler);
  while index < arguments.len() {
    command = command.arg(arguments[index].as_str());
    index += 1usize;
  }
  match command.output() {
    Result::Ok(value) => value.status().success(),
    Result::Err(_) => false,
  }
}

func run_tool(
  compiler: *str,
  arguments: *[String],
  purpose: *str,
) {
  if tool_succeeds(compiler, arguments) {
    return;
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

func run_assembly_tool(
  compiler: *str,
  arguments: *[String],
  purpose: *str,
) {
  if tool_succeeds(compiler, arguments) {
    return;
  }
  if compiler != "clang" && tool_succeeds("clang", arguments) {
    return;
  }
  panic(
    format!(
      "`{}` and `clang` failed to {}; install a host compiler driver whose assembler accepts LLVM 23 assembly directives",
      compiler,
      purpose,
    )
    .as_str(),
  );
}

func run_program(path: *str) -> u32 {
  let output = match Command::new(path).output() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the emitted native executable must start"),
  };
  match output.status().code() {
    Option::Some(code) => code.value(),
    Option::None => panic("the emitted native executable must exit normally"),
  }
}

@test
func native_link_links_and_runs_object_and_assembly() {
  let dir = prepare_dir("link-and-run");
  let object_path = format!("{}/program.o", dir.path.as_str());
  let assembly_path = format!("{}/program.s", dir.path.as_str());
  let object_exe = format!("{}/object-program", dir.path.as_str());
  let assembly_exe = format!("{}/assembly-program", dir.path.as_str());

  let machine = host_machine();
  let context = expect_context(Context::new());
  let mut module = build_answer_module(&context);
  expect_ok(machine.configure_module(&mut module));
  expect_ok(machine.emit_object_to_file(&module, object_path.as_str()));
  expect_ok(machine.emit_assembly_to_file(&module, assembly_path.as_str()));
  let object_view = Path::new(object_path.as_str());
  let object_meta = match read(&object_view) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the emitted object file must be readable"),
  };
  assert!(object_meta.len() > 64usize);
  assert_eq!(object_meta[0], 127u8);
  assert_eq!(object_meta[1], 69u8);
  assert_eq!(object_meta[2], 76u8);
  assert_eq!(object_meta[3], 70u8);

  let compiler = select_compiler();
  let link_args: [String; 3] = [
    object_path,
    format!("-o"),
    object_exe,
  ];
  run_tool(
    compiler.as_str(),
    &link_args[..],
    "link the emitted object",
  );
  assert_eq!(run_program(link_args[2].as_str()), 42u32);

  let assemble_args: [String; 3] = [
    assembly_path,
    format!("-o"),
    assembly_exe,
  ];
  run_assembly_tool(
    compiler.as_str(),
    &assemble_args[..],
    "assemble and link the emitted assembly",
  );
  assert_eq!(run_program(assemble_args[2].as_str()), 42u32);
}
