// Unit tests for the private context FFI layer. They run in the library's
// unit test target and never enter the public API snapshot.

@cfg(feature("llvm_23_1"))
module ffi;

use std::result::Result;
use std::string::String;

@test
func context_create_and_dispose_is_repeatable() {
  let mut index = 0usize;
  while index < 64usize {
    let context = match raw_create_context() {
      Result::Ok(value) => value,
      Result::Err(_) => panic("context creation must succeed"),
    };
    assert(!context.is_null());
    raw_dispose_context(context);
    index += 1usize;
  }
}

@test
func context_discard_value_names_round_trips() {
  let mut context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  assert(!raw_should_discard_value_names(context));
  raw_set_discard_value_names(context, true);
  assert(raw_should_discard_value_names(context));
  raw_set_discard_value_names(context, false);
  assert(!raw_should_discard_value_names(context));
  raw_dispose_context(context);
}

@test
func context_diagnostic_handler_installs_and_clears() {
  let mut context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let mut sink = match create_diagnostic_sink() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("diagnostic sink allocation must succeed"),
  };
  assert(!raw_has_diagnostic_handler(context));
  assert(raw_diagnostic_payload(context).is_null());
  let sink_pointer = sink.as_mut_ptr();
  raw_install_diagnostic_sink(context, sink_pointer);
  assert(raw_has_diagnostic_handler(context));
  let payload = raw_diagnostic_payload(context);
  assert(payload as usize == sink_pointer as usize);
  raw_clear_diagnostic_handler(context);
  assert(!raw_has_diagnostic_handler(context));
  assert(raw_diagnostic_payload(context).is_null());
  raw_dispose_context(context);
}

@test
func null_context_operations_are_ignored() {
  let null_context = 0usize as LLVMContextRef;
  raw_dispose_context(null_context);
  raw_set_discard_value_names(null_context, true);
  assert(!raw_should_discard_value_names(null_context));
  raw_clear_diagnostic_handler(null_context);
  assert(!raw_has_diagnostic_handler(null_context));
  assert(raw_diagnostic_payload(null_context).is_null());
  let null_sink = 0usize as *raw mut DiagnosticSink;
  raw_install_diagnostic_sink(null_context, null_sink);
  assert(!raw_has_diagnostic_handler(null_context));
}

@test
func diagnostic_sink_preserves_capture_order() {
  let mut sink = DiagnosticSink::new();
  let sink_pointer = &mut sink;
  let first = match String::from_str("first diagnostic") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the literal must allocate"),
  };
  let second = match String::from_str("second diagnostic") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the literal must allocate"),
  };
  push_captured_diagnostic(sink_pointer, 1u32, first);
  push_captured_diagnostic(sink_pointer, 2u32, second);
  assert_eq!(sink.count(), 2usize);
  assert_eq!(sink.discarded, 0usize);
  let entries = sink.take_all();
  assert_eq!(entries.len(), 2usize);
  assert_eq!(entries[0].severity, 1u32);
  assert(entries[0].message.as_str() == "first diagnostic");
  assert_eq!(entries[1].severity, 2u32);
  assert(entries[1].message.as_str() == "second diagnostic");
  assert_eq!(sink.count(), 0usize);
  sink.clear();
  assert_eq!(sink.count(), 0usize);
}

@test
func diagnostic_trampoline_ignores_null_payload() {
  let null_info = 0usize as LLVMDiagnosticInfoRef;
  let null_payload = 0usize as *raw mut c_void;
  diagnostic_trampoline(null_info, null_payload);
  let mut context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let mut sink = match create_diagnostic_sink() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("diagnostic sink allocation must succeed"),
  };
  let sink_pointer = sink.as_mut_ptr();
  diagnostic_trampoline(null_info, sink_pointer as *raw mut c_void);
  assert_eq!(sink.count(), 0usize);
  raw_dispose_context(context);
}
