// Unit tests for the private JIT FFI layer: null-handle validation, typed call
// address guards, duplicate diagnostic classification, and module-transfer
// ownership checks.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func jit_test_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw JIT operation must fail"),
    Result::Err(error) => error,
  }
}

func jit_test_assert_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the raw JIT error kind must match");
  }
}

func jit_test_assert_non_empty(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the raw JIT error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message.is_empty() {
        panic("the raw JIT error message must not be empty");
      }
    }
    Option::None => panic("the raw JIT error must carry its message"),
  }
}

func jit_test_assert_message(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("the raw JIT error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the raw JIT error message must match");
      }
    }
    Option::None => panic("the raw JIT error must carry its message"),
  }
}

@test
func raw_jit_operations_validate_null_handles() {
  let null_jit = 0usize as LLVMOrcLLJITRef;
  let null_machine = 0usize as LLVMTargetMachineRef;
  let null_buffer = 0usize as LLVMMemoryBufferRef;
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_create_from_target_machine(null_machine)),
    ErrorKind::NullHandle,
  );
  raw_jit_dispose(null_jit);
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_triple(null_jit)),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_data_layout(null_jit)),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_global_prefix(null_jit)),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_mangled_name(null_jit, "name")),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_lookup(null_jit, "name")),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_enable_debug_support(null_jit)),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_prepare_ir(null_jit, "")),
    ErrorKind::NullHandle,
  );
  let empty_bytes: [u8; 0] = [];
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_prepare_bitcode(null_jit, &empty_bytes[..])),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_add_object(null_jit, null_buffer)),
    ErrorKind::NullHandle,
  );
  let mut prepared = RawJitModule {
    context: 0usize as LLVMContextRef,
    module: 0usize as LLVMModuleRef,
  };
  jit_test_assert_message(
    jit_test_expect_error((&mut prepared).into_thread_safe_module()),
    ErrorKind::InvalidArgument,
    "JIT module has already been transferred",
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_add_prepared(null_jit, &mut prepared)),
    ErrorKind::NullHandle,
  );
}

@test
func raw_jit_call_helpers_reject_null_addresses() {
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_void(0u64)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_i32(0u64)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_i32_with(0u64, 1)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_i32_with_two(0u64, 1, 2)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_i64(0u64)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_i64_with(0u64, 1i64)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_i64_with_two(0u64, 1i64, 2i64)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_f64(0u64)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_f64_with(0u64, 1.0f64)),
    ErrorKind::JitLookupFailed,
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_call_f64_with_two(0u64, 1.0f64, 2.0f64)),
    ErrorKind::JitLookupFailed,
  );
}

@test
func raw_jit_duplicate_classification_and_host_errors_work() {
  assert(jit_message_indicates_duplicate("Duplicate definition of symbol 'x'"));
  assert(jit_message_indicates_duplicate("symbol already defined"));
  assert(jit_message_indicates_duplicate("duplicate symbol"));
  assert(jit_message_indicates_duplicate("symbol already exists"));
  assert(jit_message_indicates_duplicate("redefinition of symbol"));
  assert(!jit_message_indicates_duplicate("symbol not found"));

  raw_initialize_targets();
  let jit = match raw_jit_create_host() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("host JIT creation must succeed"),
  };
  let triple = match raw_jit_triple(jit) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("JIT triple query must succeed"),
  };
  assert(!triple.as_str().is_empty());
  let layout = match raw_jit_data_layout(jit) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("JIT data layout query must succeed"),
  };
  assert(!layout.as_str().is_empty());
  let _ = match raw_jit_global_prefix(jit) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("JIT prefix query must succeed"),
  };
  let mangled = match raw_jit_mangled_name(jit, "symbol") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("JIT mangling must succeed"),
  };
  assert(mangled.as_str().contains("symbol"));
  jit_test_assert_message(
    jit_test_expect_error(raw_jit_mangled_name(jit, "ab\u{0}cd")),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  jit_test_assert_non_empty(
    jit_test_expect_error(raw_jit_lookup(jit, "missing_symbol")),
    ErrorKind::JitLookupFailed,
  );
  let empty_bytes: [u8; 0] = [];
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_add_object(jit, 0usize as LLVMMemoryBufferRef)),
    ErrorKind::NullHandle,
  );
  jit_test_assert_kind(
    jit_test_expect_error(raw_jit_prepare_bitcode(jit, &empty_bytes[..])),
    ErrorKind::InvalidArgument,
  );
  raw_jit_dispose(jit);
}
