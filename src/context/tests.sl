// Unit tests for the context module. They run in the library's unit test
// target and verify internal conversions and public behavior.

module context;

use std::result::Result;
use std::string::String;

@test
func severity_codes_map_to_public_variants() {
  let error = severity_from_code(0u32);
  assert(error == DiagnosticSeverity::Error);
  let warning = severity_from_code(1u32);
  assert(warning == DiagnosticSeverity::Warning);
  let remark = severity_from_code(2u32);
  assert(remark == DiagnosticSeverity::Remark);
  let note = severity_from_code(3u32);
  assert(note == DiagnosticSeverity::Note);
  let unknown = severity_from_code(9u32);
  assert(unknown == DiagnosticSeverity::Unknown(9u32));
}

@test
func diagnostic_severity_formatting_is_stable() {
  assert_eq!(format!("{}", DiagnosticSeverity::Error).as_str(), "error");
  assert_eq!(
    format!("{}", DiagnosticSeverity::Warning).as_str(),
    "warning",
  );
  assert_eq!(format!("{}", DiagnosticSeverity::Remark).as_str(), "remark");
  assert_eq!(format!("{}", DiagnosticSeverity::Note).as_str(), "note");
  assert_eq!(
    format!("{}", DiagnosticSeverity::Unknown(7u32)).as_str(),
    "unknown(7)",
  );
  assert_eq!(
    format!("{:?}", DiagnosticSeverity::Error).as_str(),
    "DiagnosticSeverity::Error",
  );
  assert_eq!(
    format!("{:?}", DiagnosticSeverity::Unknown(7u32)).as_str(),
    "DiagnosticSeverity::Unknown(7)",
  );
}

@test
func diagnostic_formatting_includes_severity_and_message() {
  let message = match String::from_str("something happened") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the literal must allocate"),
  };
  let diagnostic = Diagnostic {
    severity: DiagnosticSeverity::Warning,
    message: message,
  };
  assert_eq!(
    format!("{}", diagnostic).as_str(),
    "warning: something happened",
  );
  assert_eq!(
    format!("{:?}", diagnostic).as_str(),
    "Diagnostic { severity: DiagnosticSeverity::Warning, message: \"something happened\" }",
  );
  let severity = diagnostic.severity();
  assert(severity == DiagnosticSeverity::Warning);
  assert_eq!(diagnostic.message(), "something happened");
}

@test
func context_defaults_and_setters_round_trip() {
  let mut context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  assert(!context.should_discard_value_names());
  assert(!context.diagnostics_enabled());
  assert_eq!(context.diagnostic_count(), 0usize);
  assert_eq!(context.discarded_diagnostic_count(), 0usize);
  context.set_discard_value_names(true);
  assert(context.should_discard_value_names());
  context.set_discard_value_names(false);
  assert(!context.should_discard_value_names());
  let taken = match context.take_diagnostics() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("taking an empty buffer must succeed"),
  };
  assert_eq!(taken.len(), 0usize);
}

@test
func context_options_apply_at_creation() {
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
  assert(!context.diagnostics_enabled());
  context.enable_diagnostics();
  assert(context.diagnostics_enabled());
  context.enable_diagnostics();
  assert(context.diagnostics_enabled());
}

@test
func context_options_defaults_and_equality() {
  let defaults = ContextOptions::new();
  assert(!defaults.discard_value_names);
  assert(!defaults.capture_diagnostics);
  let same = ContextOptions::new();
  assert(defaults == same);
  let other = ContextOptions {
    discard_value_names: true,
    capture_diagnostics: false,
  };
  assert(!(defaults == other));
}

@test
func take_diagnostics_maps_and_drains_buffered_entries() {
  let mut context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let sink = context.diagnostics.as_mut();
  let first = match String::from_str("first") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the literal must allocate"),
  };
  let second = match String::from_str("second") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the literal must allocate"),
  };
  ffi::push_captured_diagnostic(sink, 1u32, first);
  ffi::push_captured_diagnostic(sink, 2u32, second);
  assert_eq!(context.diagnostic_count(), 2usize);
  let diagnostics = match context.take_diagnostics() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("taking diagnostics must succeed"),
  };
  assert_eq!(diagnostics.len(), 2usize);
  let first_severity = diagnostics[0].severity();
  assert(first_severity == DiagnosticSeverity::Warning);
  assert_eq!(diagnostics[0].message(), "first");
  let second_severity = diagnostics[1].severity();
  assert(second_severity == DiagnosticSeverity::Remark);
  assert_eq!(diagnostics[1].message(), "second");
  assert_eq!(context.diagnostic_count(), 0usize);
}

@test
func clear_diagnostics_drops_buffered_entries() {
  let mut context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let sink = context.diagnostics.as_mut();
  let message = match String::from_str("stale") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the literal must allocate"),
  };
  ffi::push_captured_diagnostic(sink, 0u32, message);
  assert_eq!(context.diagnostic_count(), 1usize);
  context.clear_diagnostics();
  assert_eq!(context.diagnostic_count(), 0usize);
  let diagnostics = match context.take_diagnostics() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("taking after clear must succeed"),
  };
  assert_eq!(diagnostics.len(), 0usize);
}

@test
func context_drop_with_capture_enabled_is_safe() {
  let mut index = 0usize;
  while index < 64usize {
    let context = match Context::with_options(ContextOptions {
      discard_value_names: false,
      capture_diagnostics: true,
    }) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("context creation must succeed"),
    };
    assert(context.diagnostics_enabled());
    index += 1usize;
  }
}
