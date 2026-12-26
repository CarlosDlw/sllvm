// Unit tests for target-machine options, machine lifecycle, getters, toggles,
// data layout ownership, and target-dependent attribute FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use target_machine::require_target_machine_support;

func tm_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw target-machine operation must fail"),
    Result::Err(error) => error,
  }
}

func tm_expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the raw target-machine operation must succeed"),
  }
}

func tm_assert_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the raw target-machine error kind must match");
  }
}

func tm_assert_invalid(error: Error, expected: *str) {
  let actual_kind = error.kind();
  if actual_kind != ErrorKind::InvalidArgument {
    panic("the raw target-machine error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the raw target-machine error message must match");
      }
    }
    Option::None => panic("the invalid-argument error must carry its message"),
  }
}

func tm_assert_nul(error: Error) {
  let actual_kind = error.kind();
  if actual_kind != ErrorKind::NulInString {
    panic("the raw target-machine error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message != "interior zero byte at position 2" {
        panic("the NUL error must carry the byte position");
      }
    }
    Option::None => panic("the NUL error must carry its message"),
  }
}

func tm_host_target() -> LLVMTargetRef {
  raw_initialize_targets();
  let triple = match raw_default_target_triple() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host triple query must succeed"),
  };
  match raw_target_from_triple(triple.as_str()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host target lookup must succeed"),
  }
}

func tm_host_triple() -> String {
  match raw_default_target_triple() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host triple query must succeed"),
  }
}

func tm_create_options() -> LLVMTargetMachineOptionsRef {
  match raw_create_target_machine_options() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target-machine options creation must succeed"),
  }
}

func tm_create_host_machine(
  target: LLVMTargetRef,
  options: LLVMTargetMachineOptionsRef,
) -> LLVMTargetMachineRef {
  let triple = tm_host_triple();
  match raw_create_target_machine(target, triple.as_str(), options) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("host target-machine creation must succeed"),
  }
}

@test
func raw_target_machine_options_validate_handles_inputs_and_codes() {
  let null_options = 0usize as LLVMTargetMachineOptionsRef;
  tm_assert_kind(
    tm_expect_error(raw_target_machine_options_set_cpu(null_options, "cpu")),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(raw_target_machine_options_set_features(null_options, "f")),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(raw_target_machine_options_set_abi(null_options, "abi")),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(
      raw_target_machine_options_set_optimization_level(null_options, 2u32),
    ),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(
      raw_target_machine_options_set_relocation_mode(null_options, 2u32),
    ),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(raw_target_machine_options_set_code_model(null_options, 2u32)),
    ErrorKind::NullHandle,
  );

  let options = tm_create_options();
  tm_expect_ok(raw_target_machine_options_set_cpu(options, ""));
  tm_expect_ok(raw_target_machine_options_set_features(options, "-sse2"));
  tm_expect_ok(raw_target_machine_options_set_abi(options, ""));
  tm_assert_nul(
    tm_expect_error(raw_target_machine_options_set_cpu(options, "ab\u{0}cd")),
  );
  tm_assert_nul(
    tm_expect_error(
      raw_target_machine_options_set_features(options, "ab\u{0}cd"),
    ),
  );
  tm_assert_nul(
    tm_expect_error(raw_target_machine_options_set_abi(options, "ab\u{0}cd")),
  );

  tm_expect_ok(
    raw_target_machine_options_set_optimization_level(options, 0u32),
  );
  tm_expect_ok(
    raw_target_machine_options_set_optimization_level(options, 3u32),
  );
  tm_assert_invalid(
    tm_expect_error(
      raw_target_machine_options_set_optimization_level(options, 4u32),
    ),
    "codegen optimization level code is not supported",
  );
  tm_expect_ok(
    raw_target_machine_options_set_relocation_mode(options, 0u32),
  );
  tm_expect_ok(
    raw_target_machine_options_set_relocation_mode(options, 6u32),
  );
  tm_assert_invalid(
    tm_expect_error(
      raw_target_machine_options_set_relocation_mode(options, 7u32),
    ),
    "relocation mode code is not supported",
  );
  tm_expect_ok(raw_target_machine_options_set_code_model(options, 0u32));
  tm_expect_ok(raw_target_machine_options_set_code_model(options, 6u32));
  tm_assert_invalid(
    tm_expect_error(raw_target_machine_options_set_code_model(options, 7u32)),
    "code model code is not supported",
  );
  raw_dispose_target_machine_options(options);
  raw_dispose_target_machine_options(null_options);
}

@test
func raw_target_machine_creation_getters_layout_and_toggles_work() {
  let target = tm_host_target();
  let triple = tm_host_triple();
  let options = tm_create_options();
  let null_machine = 0usize as LLVMTargetMachineRef;

  tm_assert_kind(
    tm_expect_error(raw_target_machine_target(null_machine)),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(raw_target_machine_triple(null_machine)),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(raw_target_machine_cpu(null_machine)),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(raw_target_machine_features(null_machine)),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(raw_target_machine_data_layout(null_machine)),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(
      raw_set_target_machine_global_isel_abort(null_machine, 0u32),
    ),
    ErrorKind::NullHandle,
  );
  raw_set_target_machine_asm_verbosity(null_machine, true);
  raw_set_target_machine_fast_isel(null_machine, true);
  raw_set_target_machine_global_isel(null_machine, true);
  raw_set_target_machine_machine_outliner(null_machine, true);

  let null_target = 0usize as LLVMTargetRef;
  tm_assert_kind(
    tm_expect_error(raw_create_target_machine(null_target, triple.as_str(), options)),
    ErrorKind::NullHandle,
  );
  tm_assert_kind(
    tm_expect_error(
      raw_create_target_machine(
        target,
        triple.as_str(),
        0usize as LLVMTargetMachineOptionsRef,
      ),
    ),
    ErrorKind::NullHandle,
  );
  tm_assert_nul(
    tm_expect_error(raw_create_target_machine(target, "ab\u{0}cd", options)),
  );
  let mismatch_triple = if triple.as_str().contains("aarch64") {
    "x86_64-pc-linux-gnu"
  } else {
    "aarch64-unknown-linux-gnu"
  };
  let mismatch_message = format!(
    "failed to create target machine for triple '{}'",
    mismatch_triple,
  );
  match raw_create_target_machine(target, mismatch_triple, options) {
    Result::Ok(machine) => {
      raw_dispose_target_machine(machine);
    }
    Result::Err(_) => panic("LLVM creates a machine for a mismatched triple"),
  }
  tm_assert_invalid(
    tm_expect_error(target_machine_creation_result(
      0usize as LLVMTargetMachineRef,
      mismatch_triple,
    )),
    mismatch_message.as_str(),
  );

  let machine = tm_create_host_machine(target, options);
  let machine_target = match raw_target_machine_target(machine) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("machine target getter must succeed"),
  };
  if machine_target.is_null() {
    panic("machine target getter must return a live target");
  }
  let machine_triple = match raw_target_machine_triple(machine) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("machine triple getter must succeed"),
  };
  assert(!machine_triple.as_str().is_empty());
  let machine_cpu = match raw_target_machine_cpu(machine) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("machine CPU getter must succeed"),
  };
  assert_eq!(machine_cpu.as_str(), "");
  let machine_features = match raw_target_machine_features(machine) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("machine feature getter must succeed"),
  };
  assert_eq!(machine_features.as_str(), "");

  let layout = match raw_target_machine_data_layout(machine) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("machine layout creation must succeed"),
  };
  let layout_text = match raw_copy_target_data_layout_string(layout) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("machine layout string must copy"),
  };
  assert(!layout_text.as_str().is_empty());
  raw_dispose_target_data(layout);

  raw_set_target_machine_asm_verbosity(machine, true);
  raw_set_target_machine_asm_verbosity(machine, false);
  raw_set_target_machine_fast_isel(machine, true);
  raw_set_target_machine_fast_isel(machine, false);
  raw_set_target_machine_global_isel(machine, true);
  raw_set_target_machine_global_isel(machine, false);
  raw_set_target_machine_machine_outliner(machine, true);
  raw_set_target_machine_machine_outliner(machine, false);
  tm_expect_ok(raw_set_target_machine_global_isel_abort(machine, 0u32));
  tm_expect_ok(raw_set_target_machine_global_isel_abort(machine, 1u32));
  tm_expect_ok(raw_set_target_machine_global_isel_abort(machine, 2u32));
  tm_assert_invalid(
    tm_expect_error(raw_set_target_machine_global_isel_abort(machine, 3u32)),
    "global ISel abort mode code is not supported",
  );

  raw_dispose_target_machine(machine);
  raw_dispose_target_machine(null_machine);
  raw_dispose_target_machine_options(options);
}

@test
func target_machine_support_requirement_reports_missing_support() {
  tm_expect_ok(require_target_machine_support(true, "x86_64-pc-linux-gnu"));
  tm_assert_invalid(
    tm_expect_error(require_target_machine_support(
      false,
      "aarch64-unknown-linux-gnu",
    )),
    "target for triple 'aarch64-unknown-linux-gnu' has no target machine support",
  );
}

@test
func raw_target_dependent_function_attr_validates_function_and_strings() {
  raw_initialize_targets();
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-target-attrs") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let void_type = match raw_void_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void type creation must succeed"),
  };
  let empty_params: *raw mut LLVMTypeRef = 0usize as *raw mut LLVMTypeRef;
  let function_type = match raw_function_type(
    void_type,
    empty_params,
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let function = match raw_add_function(
    module,
    context,
    "attr_fn",
    function_type,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i32 creation must succeed"),
  };
  let constant = match raw_const_int(context, i32_type, 7u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer constant creation must succeed"),
  };

  let null_function = 0usize as LLVMValueRef;
  tm_assert_kind(
    tm_expect_error(
      raw_add_target_dependent_function_attr(null_function, "target-cpu", "x86-64"),
    ),
    ErrorKind::NullHandle,
  );
  tm_assert_invalid(
    tm_expect_error(
      raw_add_target_dependent_function_attr(constant, "target-cpu", "x86-64"),
    ),
    "value is not a function",
  );
  tm_assert_invalid(
    tm_expect_error(
      raw_add_target_dependent_function_attr(function, "", "x86-64"),
    ),
    "target-dependent attribute name must not be empty",
  );
  tm_assert_nul(
    tm_expect_error(
      raw_add_target_dependent_function_attr(function, "ab\u{0}cd", "x86-64"),
    ),
  );
  tm_assert_nul(
    tm_expect_error(
      raw_add_target_dependent_function_attr(function, "target-cpu", "ab\u{0}cd"),
    ),
  );
  tm_expect_ok(
    raw_add_target_dependent_function_attr(function, "target-cpu", "x86-64"),
  );
  tm_expect_ok(
    raw_add_target_dependent_function_attr(function, "target-abi", ""),
  );

  raw_dispose_module(module);
  raw_dispose_context(context);
}
