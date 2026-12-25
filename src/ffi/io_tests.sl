// Unit tests for the private I/O FFI layer: raw memory buffers, bitcode
// output buffers, scoped diagnostic capture, and atomic write failures.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use io::write_file_atomic;
use std::fs::create_dir_all;
use std::fs::remove_dir_all;
use std::fs::write;
use std::path::Path;
use std::result::Result;

const FFI_TEST_ROOT: *str = "/tmp/sllvm-ffi-5a-tests";

func ffi_prepare_dir(name: *str) -> String {
  let root = Path::new(FFI_TEST_ROOT);
  match remove_dir_all(&root) {
    Result::Ok(_) => {}
    Result::Err(_) => {}
  }
  let path = format!("{}/{}", FFI_TEST_ROOT, name);
  let view = Path::new(path.as_str());
  match create_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("FFI test directory creation must succeed"),
  }
  path
}

func ffi_cleanup_dir(path: *str) {
  let view = Path::new(path);
  match remove_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("FFI test directory cleanup must succeed"),
  }
}

func expect_raw_ok<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the raw operation must succeed"),
  }
}

func expect_raw_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw operation must fail"),
    Result::Err(error) => error,
  }
}

@test
func raw_memory_buffer_file_and_view_work() {
  let dir = ffi_prepare_dir("buffer");
  let path = format!("{}/data.bin", dir.as_str());
  let view = Path::new(path.as_str());
  let input: [u8; 4] = [0u8, 1u8, 254u8, 255u8];
  match write(&view, &input[..]) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("FFI test file write must succeed"),
  }
  let buffer = expect_raw_ok(RawMemoryBuffer::from_file(path.as_str()));
  assert_eq!(buffer.len(), 4usize);
  match buffer.view_bytes() {
    Result::Ok(bytes) => {
      assert_eq!(bytes.len(), 4usize);
      assert_eq!(bytes[0], 0u8);
      assert_eq!(bytes[1], 1u8);
      assert_eq!(bytes[2], 254u8);
      assert_eq!(bytes[3], 255u8);
    }
    Result::Err(_) => panic("raw buffer view must succeed"),
  }
  let copied = expect_raw_ok(buffer.copy_bytes());
  assert_eq!(copied.len(), 4usize);
  drop(buffer);

  let empty_error = expect_raw_error(RawMemoryBuffer::from_file(""));
  assert(empty_error.kind() == ErrorKind::InvalidArgument);
  let nul_error = expect_raw_error(RawMemoryBuffer::from_file("a\u{0}b"));
  assert(nul_error.kind() == ErrorKind::NulInString);
  let missing = format!("{}/absent.bin", dir.as_str());
  let missing_error = expect_raw_error(RawMemoryBuffer::from_file(missing.as_str()));
  assert(missing_error.kind() == ErrorKind::IoFailed);
  match missing_error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("missing-file error must carry a message"),
  }
  ffi_cleanup_dir(dir.as_str());
}

@test
func raw_bitcode_writer_produces_an_owned_buffer() {
  let context = expect_raw_ok(raw_create_context());
  let module = expect_raw_ok(raw_create_module(context, "raw-bitcode"));
  let buffer = expect_raw_ok(raw_write_bitcode_to_memory_buffer(module));
  assert(buffer.len() > 4usize);
  match buffer.view_bytes() {
    Result::Ok(bytes) => {
      assert_eq!(bytes[0], 66u8);
      assert_eq!(bytes[1], 67u8);
      assert_eq!(bytes[2], 192u8);
      assert_eq!(bytes[3], 222u8);
    }
    Result::Err(_) => panic("bitcode buffer view must succeed"),
  }
  let copied = expect_raw_ok(buffer.copy_bytes());
  assert_eq!(copied.len(), buffer.len());
  drop(buffer);
  raw_dispose_module(module);
  raw_dispose_context(context);

  let null_error =
    expect_raw_error(raw_write_bitcode_to_memory_buffer(0usize as LLVMModuleRef));
  assert(null_error.kind() == ErrorKind::NullHandle);
  raw_dispose_memory_buffer(0usize as LLVMMemoryBufferRef);
}

@test
func raw_verify_function_rejects_null_handles() {
  let context = expect_raw_ok(raw_create_context());
  let null_function = 0usize as LLVMValueRef;
  let function_error = expect_raw_error(raw_verify_function(null_function, context));
  assert(function_error.kind() == ErrorKind::NullHandle);
  raw_dispose_context(context);
  let null_context_error = expect_raw_error(raw_verify_function(
    0usize as LLVMValueRef,
    0usize as LLVMContextRef,
  ));
  assert(null_context_error.kind() == ErrorKind::NullHandle);
}

@test
func diagnostic_capture_restores_handler_and_payload() {
  let context = expect_raw_ok(raw_create_context());
  let mut existing = expect_raw_ok(create_diagnostic_sink());
  let existing_pointer = existing.as_mut_ptr();
  raw_install_diagnostic_sink(context, existing_pointer);
  let expected_payload = raw_diagnostic_payload(context);
  assert(raw_has_diagnostic_handler(context));
  {
    let mut capture = expect_raw_ok(DiagnosticCapture::start(context));
    let temporary_payload = raw_diagnostic_payload(context);
    assert(temporary_payload as usize != expected_payload as usize);
    match capture.finish() {
      Option::Some(_) => panic("capture with no diagnostics must be empty"),
      Option::None => {}
    }
    assert(raw_has_diagnostic_handler(context));
    assert(raw_diagnostic_payload(context) as usize == expected_payload as usize);
  }
  {
    let _capture = expect_raw_ok(DiagnosticCapture::start(context));
    let temporary_payload = raw_diagnostic_payload(context);
    assert(temporary_payload as usize != expected_payload as usize);
  }
  assert(raw_has_diagnostic_handler(context));
  assert(raw_diagnostic_payload(context) as usize == expected_payload as usize);
  raw_clear_diagnostic_handler(context);
  assert(!raw_has_diagnostic_handler(context));
  drop(existing);
  raw_dispose_context(context);

  let null_error = expect_raw_error(DiagnosticCapture::start(0usize as LLVMContextRef));
  assert(null_error.kind() == ErrorKind::NullHandle);
}

@test
func raw_atomic_write_failure_is_typed() {
  let dir = ffi_prepare_dir("atomic");
  let target = format!("{}/missing/target.bin", dir.as_str());
  let bytes: [u8; 2] = [1u8, 2u8];
  let error = expect_raw_error(write_file_atomic(target.as_str(), &bytes[..]));
  assert(error.kind() == ErrorKind::IoFailed);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("atomic write error must carry a message"),
  }
  ffi_cleanup_dir(dir.as_str());
}
