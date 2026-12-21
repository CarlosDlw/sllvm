// Integration tests for the public context API. They run as a consumer package
// that depends on sllvm, so they prove the API works without `unsafe`, raw
// pointers, or private FFI access.

use sllvm::Context;
use sllvm::ContextOptions;
use sllvm::DiagnosticSeverity;

func exercise_context(capture_diagnostics: bool) {
  let mut context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  assert(!context.should_discard_value_names());
  assert(!context.diagnostics_enabled());
  if capture_diagnostics {
    context.enable_diagnostics();
    assert(context.diagnostics_enabled());
  }
  context.set_discard_value_names(true);
  assert(context.should_discard_value_names());
  context.set_discard_value_names(false);
  assert(!context.should_discard_value_names());
  let diagnostics = match context.take_diagnostics() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("taking diagnostics must succeed"),
  };
  assert_eq!(diagnostics.len(), 0usize);
}

@test
func context_defaults_are_explicit() {
  let mut context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  assert(!context.should_discard_value_names());
  assert(!context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);
  assert_eq!(context.discarded_diagnostic_count(), 0usize);
  let diagnostics = match context.take_diagnostics() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("taking an empty buffer must succeed"),
  };
  assert_eq!(diagnostics.len(), 0usize);
}

@test
func context_options_configure_discard_and_capture() {
  let options = ContextOptions {
    discard_value_names: true,
    capture_diagnostics: true,
  };
  let mut context = match Context::with_options(options) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  assert(context.should_discard_value_names());
  assert(context.diagnostics_enabled());
  context.disable_diagnostics();
  assert(!context.diagnostics_enabled());
  context.disable_diagnostics();
  context.enable_diagnostics();
  assert(context.diagnostics_enabled());
  context.enable_diagnostics();
  assert(context.diagnostics_enabled());
}

@test
func context_options_are_copied_and_comparable() {
  let defaults = ContextOptions::new();
  assert(!defaults.discard_value_names);
  assert(!defaults.capture_diagnostics);
  let copy = defaults;
  assert(defaults == copy);
  let discard_only = ContextOptions {
    discard_value_names: true,
    capture_diagnostics: false,
  };
  assert(!(defaults == discard_only));
}

@test
func discard_value_names_is_isolated_per_context() {
  let mut first = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let second = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  first.set_discard_value_names(true);
  assert(first.should_discard_value_names());
  assert(!second.should_discard_value_names());
}

@test
func context_creation_and_drop_are_repeatable() {
  let mut index = 0usize;
  while index < 256usize {
    exercise_context(false);
    exercise_context(true);
    index += 1usize;
  }
}

@test
func diagnostic_severity_public_formatting_is_stable() {
  assert_eq!(format!("{}", DiagnosticSeverity::Error).as_str(), "error");
  assert_eq!(
    format!("{}", DiagnosticSeverity::Warning).as_str(),
    "warning",
  );
  assert_eq!(format!("{}", DiagnosticSeverity::Remark).as_str(), "remark");
  assert_eq!(format!("{}", DiagnosticSeverity::Note).as_str(), "note");
  assert_eq!(
    format!("{}", DiagnosticSeverity::Unknown(5u32)).as_str(),
    "unknown(5)",
  );
  assert_eq!(
    format!("{:?}", DiagnosticSeverity::Note).as_str(),
    "DiagnosticSeverity::Note",
  );
}
