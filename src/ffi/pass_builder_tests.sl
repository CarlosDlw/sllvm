// Unit tests for the private New Pass Manager FFI layer: option handles,
// setter validation, alias-analysis pointer checks, inliner range checks,
// error-message ownership, and raw module/function runner validation.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func pb_expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the raw pass-builder operation must succeed"),
  }
}

func pb_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw pass-builder operation must fail"),
    Result::Err(error) => error,
  }
}

func pb_assert_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the raw pass-builder error kind must match");
  }
}

func pb_assert_message(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("the raw pass-builder error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the raw pass-builder error message must match");
      }
    }
    Option::None => panic("the raw pass-builder error must carry its message"),
  }
}

func pb_assert_non_empty(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the raw pass-builder error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message.is_empty() {
        panic("the raw pass-builder error message must not be empty");
      }
    }
    Option::None => panic("the raw pass-builder error must carry its message"),
  }
}

func pb_host_target() -> LLVMTargetRef {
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

func pb_host_triple() -> String {
  match raw_default_target_triple() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host triple query must succeed"),
  }
}

func pb_create_machine() -> LLVMTargetMachineRef {
  let target = pb_host_target();
  let triple = pb_host_triple();
  let options = match raw_create_target_machine_options() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target-machine options creation must succeed"),
  };
  let machine = match raw_create_target_machine(target, triple.as_str(), options) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target-machine creation must succeed"),
  };
  raw_dispose_target_machine_options(options);
  machine
}

@test
func raw_pass_builder_options_validate_handles_and_values() {
  let null_options = 0usize as LLVMPassBuilderOptionsRef;
  let null_pipeline = 0usize as *raw c_char;

  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_verify_each(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_debug_logging(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_aa_pipeline(null_options, null_pipeline)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_loop_interleaving(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_loop_vectorization(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_slp_vectorization(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_loop_unrolling(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(
      raw_pass_builder_options_set_forget_all_scev_in_loop_unroll(null_options, true),
    ),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_licm_mssa_opt_cap(null_options, 1u32)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(
      raw_pass_builder_options_set_licm_mssa_no_acc_for_promotion_cap(null_options, 1u32),
    ),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_call_graph_profile(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_merge_functions(null_options, true)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_inliner_threshold(null_options, 10i64)),
    ErrorKind::NullHandle,
  );
  raw_dispose_pass_builder_options(null_options);

  let options = match raw_create_pass_builder_options() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pass-builder options creation must succeed"),
  };
  pb_assert_kind(
    pb_expect_error(raw_pass_builder_options_set_aa_pipeline(options, null_pipeline)),
    ErrorKind::NullHandle,
  );
  pb_expect_ok(raw_pass_builder_options_set_verify_each(options, true));
  pb_expect_ok(raw_pass_builder_options_set_verify_each(options, false));
  pb_expect_ok(raw_pass_builder_options_set_debug_logging(options, true));
  pb_expect_ok(raw_pass_builder_options_set_debug_logging(options, false));
  pb_expect_ok(raw_pass_builder_options_set_loop_interleaving(options, false));
  pb_expect_ok(raw_pass_builder_options_set_loop_vectorization(options, true));
  pb_expect_ok(raw_pass_builder_options_set_slp_vectorization(options, false));
  pb_expect_ok(raw_pass_builder_options_set_loop_unrolling(options, true));
  pb_expect_ok(
    raw_pass_builder_options_set_forget_all_scev_in_loop_unroll(options, true),
  );
  pb_expect_ok(raw_pass_builder_options_set_licm_mssa_opt_cap(options, 0u32));
  pb_expect_ok(
    raw_pass_builder_options_set_licm_mssa_opt_cap(options, 4294967295u32),
  );
  pb_expect_ok(
    raw_pass_builder_options_set_licm_mssa_no_acc_for_promotion_cap(options, 0u32),
  );
  pb_expect_ok(
    raw_pass_builder_options_set_licm_mssa_no_acc_for_promotion_cap(
      options,
      4294967295u32,
    ),
  );
  pb_expect_ok(raw_pass_builder_options_set_call_graph_profile(options, true));
  pb_expect_ok(raw_pass_builder_options_set_merge_functions(options, false));
  pb_expect_ok(raw_pass_builder_options_set_inliner_threshold(options, 0i64));
  pb_expect_ok(
    raw_pass_builder_options_set_inliner_threshold(options, 2147483647i64),
  );
  pb_expect_ok(
    raw_pass_builder_options_set_inliner_threshold(options, -2147483648i64),
  );
  pb_assert_message(
    pb_expect_error(
      raw_pass_builder_options_set_inliner_threshold(options, 2147483648i64),
    ),
    ErrorKind::InvalidArgument,
    "inliner threshold must fit in a 32-bit signed integer",
  );
  pb_assert_message(
    pb_expect_error(
      raw_pass_builder_options_set_inliner_threshold(options, -2147483649i64),
    ),
    ErrorKind::InvalidArgument,
    "inliner threshold must fit in a 32-bit signed integer",
  );

  let aa = match to_c_string("basic-aa,globals-aa") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("AA pipeline conversion must succeed"),
  };
  pb_expect_ok(
    raw_pass_builder_options_set_aa_pipeline(options, aa.as_c_char_ptr()),
  );
  raw_dispose_pass_builder_options(options);
}

@test
func raw_pass_runners_validate_handles_and_report_pipeline_errors() {
  let null_module = 0usize as LLVMModuleRef;
  let null_function = 0usize as LLVMValueRef;
  let null_machine = 0usize as LLVMTargetMachineRef;
  let null_options = 0usize as LLVMPassBuilderOptionsRef;
  pb_assert_kind(
    pb_expect_error(raw_run_passes(null_module, "verify", null_machine, null_options)),
    ErrorKind::NullHandle,
  );
  pb_assert_kind(
    pb_expect_error(
      raw_run_passes_on_function(null_function, "instcombine", null_machine, null_options),
    ),
    ErrorKind::NullHandle,
  );
  pb_assert_message(
    pass_pipeline_error(0usize as LLVMErrorRef),
    ErrorKind::PassPipelineFailed,
    "pass pipeline failed",
  );

  let machine = pb_create_machine();
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-passes") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let options = match raw_create_pass_builder_options() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pass-builder options creation must succeed"),
  };

  pb_expect_ok(raw_run_passes(module, "verify", machine, options));
  let failed = pb_expect_error(
    raw_run_passes(module, "definitely-not-a-pass", machine, options),
  );
  pb_assert_non_empty(failed, ErrorKind::PassPipelineFailed);
  let nul = pb_expect_error(raw_run_passes(module, "ver\u{0}ify", machine, options));
  pb_assert_kind(nul, ErrorKind::NulInString);

  raw_dispose_pass_builder_options(options);
  raw_dispose_module(module);
  raw_dispose_context(context);
  raw_dispose_target_machine(machine);
}
