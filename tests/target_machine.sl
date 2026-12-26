// Integration tests for target-machine options, creation, getters, data
// layout, module configuration, toggles, and target-dependent attributes.

use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::CodeModel;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::GlobalISelAbortMode;
use sllvm::Module;
use sllvm::RelocationMode;
use sllvm::Target;
use sllvm::TargetData;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::targets::host_cpu_features;
use sllvm::targets::host_cpu_name;
use sllvm::targets::host_triple;
use sllvm::targets::normalize_triple;

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the operation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the operation must succeed"),
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the string query must succeed"),
  }
}

func expect_function<'m, 'ctx>(
  result: Result<sllvm::Function<'m, 'ctx>, Error>,
) -> sllvm::Function<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

func assert_error_message(error: Error, kind: ErrorKind, expected: *str) {
  assert(error.kind() == kind);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_non_empty_message(error: Error, kind: ErrorKind) {
  assert(error.kind() == kind);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("the error must carry its message"),
  }
}

func host_options() -> TargetMachineOptions {
  expect_value(TargetMachineOptions::new())
}

func host_machine(options: *TargetMachineOptions) -> TargetMachine {
  let host = expect_value(Target::host());
  let triple = expect_string(host_triple());
  expect_value(TargetMachine::new(host, triple.as_str(), options))
}

func add_void_function(module: *Module) {
  let context = module.context();
  let void_type = expect_value(context.void_type());
  let empty_params: [Type; 0] = [];
  let function_type = expect_value(
    context.function_type(void_type, &empty_params[..], false),
  );
  let function = expect_function(module.add_function("entry", function_type));
  let block = expect_value(function.append_basic_block("entry.block"));
  let mut builder = expect_value(Builder::new(module));
  expect_ok(builder.position_at_end(block));
  let _ = expect_value(builder.build_ret_void());
}

@test
func enum_codes_names_and_equality_are_stable() {
  assert_eq!(CodeGenOptimizationLevel::None.code(), 0u32);
  assert_eq!(CodeGenOptimizationLevel::Less.code(), 1u32);
  assert_eq!(CodeGenOptimizationLevel::Default.code(), 2u32);
  assert_eq!(CodeGenOptimizationLevel::Aggressive.code(), 3u32);
  assert_eq!(CodeGenOptimizationLevel::Unknown(9u32).code(), 9u32);
  assert_eq!(CodeGenOptimizationLevel::None.name(), "None");
  assert_eq!(CodeGenOptimizationLevel::Less.name(), "Less");
  assert_eq!(CodeGenOptimizationLevel::Default.name(), "Default");
  assert_eq!(CodeGenOptimizationLevel::Aggressive.name(), "Aggressive");
  assert_eq!(CodeGenOptimizationLevel::Unknown(9u32).name(), "Unknown");
  assert(CodeGenOptimizationLevel::None == CodeGenOptimizationLevel::None);
  assert(CodeGenOptimizationLevel::None != CodeGenOptimizationLevel::Less);
  assert(CodeGenOptimizationLevel::Unknown(9u32) == CodeGenOptimizationLevel::Unknown(9u32));
  assert(CodeGenOptimizationLevel::Unknown(9u32) != CodeGenOptimizationLevel::Unknown(10u32));
  assert(CodeGenOptimizationLevel::Unknown(0u32) != CodeGenOptimizationLevel::None);

  assert_eq!(RelocationMode::Default.code(), 0u32);
  assert_eq!(RelocationMode::Static.code(), 1u32);
  assert_eq!(RelocationMode::PIC.code(), 2u32);
  assert_eq!(RelocationMode::DynamicNoPic.code(), 3u32);
  assert_eq!(RelocationMode::ROPI.code(), 4u32);
  assert_eq!(RelocationMode::RWPI.code(), 5u32);
  assert_eq!(RelocationMode::ROPI_RWPI.code(), 6u32);
  assert_eq!(RelocationMode::Default.name(), "Default");
  assert_eq!(RelocationMode::Static.name(), "Static");
  assert_eq!(RelocationMode::PIC.name(), "PIC");
  assert_eq!(RelocationMode::DynamicNoPic.name(), "DynamicNoPic");
  assert_eq!(RelocationMode::ROPI.name(), "ROPI");
  assert_eq!(RelocationMode::RWPI.name(), "RWPI");
  assert_eq!(RelocationMode::ROPI_RWPI.name(), "ROPI_RWPI");
  assert_eq!(RelocationMode::Unknown(9u32).name(), "Unknown");
  assert(RelocationMode::Unknown(0u32) != RelocationMode::Default);
  assert(RelocationMode::Unknown(9u32) == RelocationMode::Unknown(9u32));

  assert_eq!(CodeModel::Default.code(), 0u32);
  assert_eq!(CodeModel::JITDefault.code(), 1u32);
  assert_eq!(CodeModel::Tiny.code(), 2u32);
  assert_eq!(CodeModel::Small.code(), 3u32);
  assert_eq!(CodeModel::Kernel.code(), 4u32);
  assert_eq!(CodeModel::Medium.code(), 5u32);
  assert_eq!(CodeModel::Large.code(), 6u32);
  assert_eq!(CodeModel::Default.name(), "Default");
  assert_eq!(CodeModel::JITDefault.name(), "JITDefault");
  assert_eq!(CodeModel::Tiny.name(), "Tiny");
  assert_eq!(CodeModel::Small.name(), "Small");
  assert_eq!(CodeModel::Kernel.name(), "Kernel");
  assert_eq!(CodeModel::Medium.name(), "Medium");
  assert_eq!(CodeModel::Large.name(), "Large");
  assert_eq!(CodeModel::Unknown(9u32).name(), "Unknown");
  assert(CodeModel::Unknown(0u32) != CodeModel::Default);
  assert(CodeModel::Unknown(9u32) == CodeModel::Unknown(9u32));

  assert_eq!(GlobalISelAbortMode::Enable.code(), 0u32);
  assert_eq!(GlobalISelAbortMode::Disable.code(), 1u32);
  assert_eq!(GlobalISelAbortMode::DisableWithDiag.code(), 2u32);
  assert_eq!(GlobalISelAbortMode::Enable.name(), "Enable");
  assert_eq!(GlobalISelAbortMode::Disable.name(), "Disable");
  assert_eq!(GlobalISelAbortMode::DisableWithDiag.name(), "DisableWithDiag");
  assert_eq!(GlobalISelAbortMode::Unknown(9u32).name(), "Unknown");
  assert(GlobalISelAbortMode::Unknown(0u32) != GlobalISelAbortMode::Enable);
  assert(GlobalISelAbortMode::Unknown(9u32) == GlobalISelAbortMode::Unknown(9u32));
}

@test
func options_accept_all_valid_values_and_reject_unknown_codes() {
  let mut options = host_options();
  expect_ok(options.set_cpu("generic"));
  expect_ok(options.set_features(""));
  expect_ok(options.set_abi(""));
  expect_ok(options.set_cpu(""));
  expect_ok(options.set_features("-sse2"));
  expect_ok(options.set_abi("sysv"));
  expect_ok(options.set_cpu(""));
  expect_ok(options.set_features(""));
  expect_ok(options.set_abi(""));

  let raw_cpu_nul = expect_error(options.set_cpu("ab\u{0}cd"));
  assert_error_message(
    raw_cpu_nul,
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  let raw_features_nul = expect_error(options.set_features("ab\u{0}cd"));
  assert_error_message(
    raw_features_nul,
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  let raw_abi_nul = expect_error(options.set_abi("ab\u{0}cd"));
  assert_error_message(
    raw_abi_nul,
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );

  let levels = [
    CodeGenOptimizationLevel::None,
    CodeGenOptimizationLevel::Less,
    CodeGenOptimizationLevel::Default,
    CodeGenOptimizationLevel::Aggressive,
  ];
  let mut level_index = 0usize;
  while level_index < levels.len() {
    expect_ok(options.set_optimization_level(levels[level_index]));
    level_index += 1usize;
  }
  let modes = [
    RelocationMode::Default,
    RelocationMode::Static,
    RelocationMode::PIC,
    RelocationMode::DynamicNoPic,
    RelocationMode::ROPI,
    RelocationMode::RWPI,
    RelocationMode::ROPI_RWPI,
  ];
  let mut mode_index = 0usize;
  while mode_index < modes.len() {
    expect_ok(options.set_relocation_mode(modes[mode_index]));
    mode_index += 1usize;
  }
  let models = [
    CodeModel::Default,
    CodeModel::JITDefault,
    CodeModel::Tiny,
    CodeModel::Small,
    CodeModel::Kernel,
    CodeModel::Medium,
    CodeModel::Large,
  ];
  let mut model_index = 0usize;
  while model_index < models.len() {
    expect_ok(options.set_code_model(models[model_index]));
    model_index += 1usize;
  }

  assert_error_message(
    expect_error(options.set_optimization_level(CodeGenOptimizationLevel::Unknown(9u32))),
    ErrorKind::InvalidArgument,
    "codegen optimization level code is not supported",
  );
  assert_error_message(
    expect_error(options.set_relocation_mode(RelocationMode::Unknown(9u32))),
    ErrorKind::InvalidArgument,
    "relocation mode code is not supported",
  );
  assert_error_message(
    expect_error(options.set_code_model(CodeModel::Unknown(9u32))),
    ErrorKind::InvalidArgument,
    "code model code is not supported",
  );

  let mut cycle = 0u32;
  while cycle < 16u32 {
    let mut temporary = host_options();
    expect_ok(temporary.set_cpu(""));
    expect_ok(temporary.set_features(""));
    expect_ok(temporary.set_abi(""));
    expect_ok(temporary.set_optimization_level(CodeGenOptimizationLevel::Default));
    expect_ok(temporary.set_relocation_mode(RelocationMode::Default));
    expect_ok(temporary.set_code_model(CodeModel::Default));
    drop(temporary);
    cycle += 1u32;
  }
}

@test
func host_machine_creation_getters_and_data_layout_work() {
  let host = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let mut options = host_options();
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::Default));
  expect_ok(options.set_relocation_mode(RelocationMode::PIC));
  expect_ok(options.set_code_model(CodeModel::Small));
  expect_ok(options.set_cpu(""));
  expect_ok(options.set_features(""));
  expect_ok(options.set_abi(""));
  let machine = expect_value(
    TargetMachine::new(host, triple.as_str(), &options),
  );
  let machine_target = expect_value(machine.target());
  assert(machine_target.is_same(host));
  let machine_triple = expect_string(machine.triple());
  let normalized = expect_string(normalize_triple(triple.as_str()));
  assert_eq!(machine_triple.as_str(), normalized.as_str());
  let machine_cpu = expect_string(machine.cpu());
  assert_eq!(machine_cpu.as_str(), "");
  let machine_features = expect_string(machine.features());
  assert_eq!(machine_features.as_str(), "");
  let layout = expect_value(machine.data_layout());
  let layout_text = expect_string(layout.layout_string());
  assert(!layout_text.as_str().is_empty());
  assert(expect_value(layout.pointer_size()) > 0u32);
  let layout_from_text = expect_value(
    TargetData::from_layout(layout_text.as_str()),
  );
  assert_eq!(
    expect_string(layout_from_text.layout_string()).as_str(),
    layout_text.as_str(),
  );

  let mut explicit_options = host_options();
  let cpu = expect_string(host_cpu_name());
  let features = expect_string(host_cpu_features());
  expect_ok(explicit_options.set_cpu(cpu.as_str()));
  expect_ok(explicit_options.set_features(features.as_str()));
  expect_ok(explicit_options.set_abi(""));
  let explicit_machine = expect_value(
    TargetMachine::new(host, triple.as_str(), &explicit_options),
  );
  assert_eq!(expect_string(explicit_machine.cpu()).as_str(), cpu.as_str());
  assert_eq!(
    expect_string(explicit_machine.features()).as_str(),
    features.as_str(),
  );
  assert_eq!(
    expect_string(explicit_machine.triple()).as_str(),
    machine_triple.as_str(),
  );

  let mut cycle = 0u32;
  while cycle < 16u32 {
    let machine_cycle = host_machine(&options);
    let cycle_layout = expect_value(machine_cycle.data_layout());
    assert(expect_value(cycle_layout.pointer_size()) > 0u32);
    let _ = expect_string(machine_cycle.triple());
    drop(cycle_layout);
    drop(machine_cycle);
    cycle += 1u32;
  }
}

@test
func machine_creation_rejects_invalid_triples_and_mismatches() {
  let host = expect_value(Target::host());
  let options = host_options();
  assert_error_message(
    expect_error(TargetMachine::new(host, "", &options)),
    ErrorKind::InvalidArgument,
    "target triple must not be empty",
  );
  assert_error_message(
    expect_error(TargetMachine::new(host, "ab\u{0}cd", &options)),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  assert_non_empty_message(
    expect_error(TargetMachine::new(host, "not-a-target-triple-zzz", &options)),
    ErrorKind::InvalidArgument,
  );
  let cross_triple = "aarch64-unknown-linux-gnu";
  let cross_target = expect_value(Target::from_triple(cross_triple));
  if !cross_target.is_same(host) {
    assert_error_message(
      expect_error(TargetMachine::new(host, cross_triple, &options)),
      ErrorKind::InvalidArgument,
      "target does not support triple 'aarch64-unknown-linux-gnu'",
    );
    assert_non_empty_message(
      expect_error(TargetMachine::new(
        cross_target,
        "definitely-not-a-target-triple-zzz",
        &options,
      )),
      ErrorKind::InvalidArgument,
    );
  }
}

@test
func configure_module_sets_triple_layout_and_keeps_the_module_valid() {
  let context = expect_value(Context::new());
  let mut module = expect_value(Module::new(&context, "configured"));
  add_void_function(&module);
  let options = host_options();
  let machine = host_machine(&options);
  let expected_triple = expect_string(machine.triple());
  let expected_layout = expect_value(machine.data_layout());
  let expected_layout_text = expect_string(expected_layout.layout_string());

  expect_ok(machine.configure_module(&mut module));
  assert_eq!(
    expect_string(module.target_triple()).as_str(),
    expected_triple.as_str(),
  );
  assert_eq!(
    expect_string(module.data_layout()).as_str(),
    expected_layout_text.as_str(),
  );
  expect_ok(module.verify());

  let snapshot = expect_value(TargetData::from_module(&module));
  assert_eq!(
    expect_string(snapshot.layout_string()).as_str(),
    expected_layout_text.as_str(),
  );
  let from_text = expect_value(
    TargetData::from_layout(expected_layout_text.as_str()),
  );
  assert_eq!(
    expect_string(from_text.layout_string()).as_str(),
    expected_layout_text.as_str(),
  );

  expect_ok(machine.configure_module(&mut module));
  assert_eq!(
    expect_string(module.target_triple()).as_str(),
    expected_triple.as_str(),
  );
}

@test
func codegen_toggles_and_abort_modes_are_validated() {
  let options = host_options();
  let mut machine = host_machine(&options);
  machine.set_asm_verbosity(true);
  machine.set_asm_verbosity(false);
  machine.set_fast_isel(true);
  machine.set_fast_isel(false);
  machine.set_global_isel(true);
  machine.set_global_isel(false);
  machine.set_machine_outliner(true);
  machine.set_machine_outliner(false);
  expect_ok(machine.set_global_isel_abort(GlobalISelAbortMode::Enable));
  expect_ok(machine.set_global_isel_abort(GlobalISelAbortMode::Disable));
  expect_ok(machine.set_global_isel_abort(GlobalISelAbortMode::DisableWithDiag));
  assert_error_message(
    expect_error(machine.set_global_isel_abort(GlobalISelAbortMode::Unknown(9u32))),
    ErrorKind::InvalidArgument,
    "global ISel abort mode code is not supported",
  );

  let context = expect_value(Context::new());
  let mut module = expect_value(Module::new(&context, "toggled"));
  expect_ok(machine.configure_module(&mut module));
  expect_ok(module.verify());
}

@test
func cross_target_machine_creation_and_layout_work() {
  let cross_triple = "aarch64-unknown-linux-gnu";
  let target = expect_value(Target::from_triple(cross_triple));
  let host = expect_value(Target::host());
  if target.is_same(host) {
    panic("the host must have a non-host cross target for this test");
  }
  let options = host_options();
  let machine = expect_value(
    TargetMachine::new(target, cross_triple, &options),
  );
  assert(expect_value(machine.target()).is_same(target));
  assert_eq!(
    expect_string(machine.triple()).as_str(),
    "aarch64-unknown-linux-gnu",
  );
  let layout = expect_value(machine.data_layout());
  let layout_text = expect_string(layout.layout_string());
  assert(!layout_text.as_str().is_empty());
  assert(expect_value(layout.pointer_size()) == 8u32);
  let context = expect_value(Context::new());
  let mut module = expect_value(Module::new(&context, "cross"));
  expect_ok(machine.configure_module(&mut module));
  assert_eq!(
    expect_string(module.target_triple()).as_str(),
    expect_string(machine.triple()).as_str(),
  );
  expect_ok(module.verify());
}

@test
func target_dependent_attributes_work_and_validate_handles() {
  let context = expect_value(Context::new());
  let module = expect_value(Module::new(&context, "attrs"));
  let void_type = expect_value(context.void_type());
  let empty_params: [Type; 0] = [];
  let function_type = expect_value(
    context.function_type(void_type, &empty_params[..], false),
  );
  let function = expect_function(module.add_function("entry", function_type));
  let block = expect_value(function.append_basic_block("entry.block"));
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(block));
  let _ = expect_value(builder.build_ret_void());
  drop(builder);
  expect_ok(function.add_target_dependent_attr("target-cpu", "x86-64"));
  expect_ok(function.add_target_dependent_attr("target-features", "-sse2"));
  expect_ok(function.add_target_dependent_attr("target-abi", ""));
  expect_ok(function.add_target_dependent_attr("tune-cpu", ""));
  let ir = expect_string(module.print_to_string());
  assert(ir.as_str().contains("\"target-cpu\"=\"x86-64\""));
  assert(ir.as_str().contains("\"target-features\"=\"-sse2\""));
  assert(ir.as_str().contains("\"target-abi\""));
  assert(ir.as_str().contains("\"tune-cpu\""));
  expect_ok(module.verify());

  assert_error_message(
    expect_error(function.add_target_dependent_attr("", "value")),
    ErrorKind::InvalidArgument,
    "target-dependent attribute name must not be empty",
  );
  assert_error_message(
    expect_error(function.add_target_dependent_attr("ab\u{0}cd", "value")),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  assert_error_message(
    expect_error(function.add_target_dependent_attr("target-cpu", "ab\u{0}cd")),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );

  let stale_context = expect_value(Context::new());
  let stale_module = expect_value(Module::new(&stale_context, "stale"));
  let stale_void_type = expect_value(stale_context.void_type());
  let stale_params: [Type; 0] = [];
  let stale_function_type = expect_value(
    stale_context.function_type(stale_void_type, &stale_params[..], false),
  );
  let stale_function = expect_function(
    stale_module.add_function("entry", stale_function_type),
  );
  let i32_type = expect_value(stale_context.int32_type());
  let global = expect_value(stale_module.add_global("g", i32_type));
  expect_ok(global.delete());
  assert_error_message(
    expect_error(stale_function.add_target_dependent_attr("target-cpu", "x86-64")),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
}
