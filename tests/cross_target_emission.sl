// Integration test for cross-target object emission: selects an installed
// non-host target with target-machine and asm-backend support (AArch64
// preferred), emits an object, and checks that its ELF machine differs from
// the host object's machine. Exercises only the public sllvm API.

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

func build_answer_module(context: *Context, name: *str) -> Module {
  let module = expect_module(Module::new(context, name));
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

func backend_list() -> String {
  let all = match Target::all() {
    Result::Ok(value) => value,
    Result::Err(_) => return format!("backend enumeration failed"),
  };
  let mut text = String::new();
  let mut index = 0usize;
  while index < all.len() {
    if index > 0usize {
      text.push_str(", ");
    }
    let target = all[index];
    let name = match target.name() {
      Result::Ok(value) => value,
      Result::Err(_) => format!("?"),
    };
    let has_tm = match target.has_target_machine() {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    };
    let has_asm = match target.has_asm_backend() {
      Result::Ok(value) => value,
      Result::Err(_) => false,
    };
    text.push_str(name.as_str());
    text.push_str("(target_machine=");
    text.push_str(if has_tm { "true" } else { "false" });
    text.push_str(", asm_backend=");
    text.push_str(if has_asm { "true" } else { "false" });
    text.push_str(")");
    index += 1usize;
  }
  text
}

func find_cross_candidate(host: Target) -> String {
  let candidates: [*str; 5] = [
    "aarch64-unknown-linux-gnu",
    "riscv64-unknown-linux-gnu",
    "powerpc64le-unknown-linux-gnu",
    "s390x-unknown-linux-gnu",
    "armv7-unknown-linux-gnueabihf",
  ];
  let mut index = 0usize;
  while index < candidates.len() {
    let triple = candidates[index];
    match Target::from_triple(triple) {
      Result::Ok(target) => {
        if !target.is_same(host) {
          let has_tm = match target.has_target_machine() {
            Result::Ok(value) => value,
            Result::Err(_) => false,
          };
          let has_asm = match target.has_asm_backend() {
            Result::Ok(value) => value,
            Result::Err(_) => false,
          };
          if has_tm && has_asm {
            return format!("{}", triple);
          }
        }
      }
      Result::Err(_) => {}
    }
    index += 1usize;
  }
  panic(
    format!(
      "no installed non-host target with target-machine and asm-backend support; backends: {}",
      backend_list().as_str(),
    )
    .as_str(),
  );
}

func elf_machine(bytes: *[u8]) -> u32 {
  assert(bytes.len() >= 64usize);
  assert_eq!(bytes[0], 127u8);
  assert_eq!(bytes[1], 69u8);
  assert_eq!(bytes[2], 76u8);
  assert_eq!(bytes[3], 70u8);
  (bytes[18] as u32) | ((bytes[19] as u32) << 8u32)
}

func host_machine() -> TargetMachine {
  let target = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
  expect_value(TargetMachine::new(target, triple.as_str(), &options))
}

@test
func cross_target_emission_emits_object_for_installed_non_host_backend() {
  let host = expect_value(Target::host());
  let cross_triple = find_cross_candidate(host);
  let cross_target = expect_value(Target::from_triple(cross_triple.as_str()));
  assert!(!cross_target.is_same(host));
  assert(expect_value(cross_target.has_target_machine()));
  assert(expect_value(cross_target.has_asm_backend()));
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
  let machine = expect_value(
    TargetMachine::new(cross_target, cross_triple.as_str(), &options),
  );
  let context = expect_context(Context::new());
  let mut module = build_answer_module(&context, "cross-emission");
  expect_ok(machine.configure_module(&mut module));
  let object = expect_value(machine.emit_object_to_memory_buffer(&module));
  let object_bytes = expect_value(object.bytes());
  let cross_machine = elf_machine(object_bytes);
  assert_eq!(object_bytes[4], 2u8);
  assert_eq!(object_bytes[5], 1u8);
  assert_eq!(object_bytes[16], 1u8);
  assert_eq!(object_bytes[17], 0u8);
  if cross_triple.as_str().contains("aarch64") {
    assert_eq!(cross_machine, 183u32);
  }

  let host_machine_value = host_machine();
  let mut host_module = build_answer_module(&context, "host-emission");
  expect_ok(host_machine_value.configure_module(&mut host_module));
  let host_object = expect_value(
    host_machine_value.emit_object_to_memory_buffer(&host_module),
  );
  let host_bytes = expect_value(host_object.bytes());
  let host_elf_machine = elf_machine(host_bytes);
  assert(cross_machine != host_elf_machine);
}
