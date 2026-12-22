// Unit tests for the private module FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func raw_expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the raw module operation must succeed"),
  }
}

@test
func raw_module_creation_context_and_metadata_work() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-module") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let reported = match raw_module_context(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module context query must succeed"),
  };
  assert((reported as usize) == (context as usize));
  let identifier = match raw_get_module_identifier(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("identifier read must succeed"),
  };
  assert(identifier.as_str() == "raw-module");
  let initial_source = match raw_get_source_filename(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("source filename read must succeed"),
  };
  assert(initial_source.as_str() == "raw-module");
  raw_expect_ok(raw_set_module_identifier(module, "renamed"));
  raw_expect_ok(raw_set_source_filename(module, "source.seal"));
  raw_expect_ok(raw_set_target(module, "x86_64-unknown-linux-gnu"));
  raw_expect_ok(raw_set_data_layout(module, "e-m:e-p:64:64"));
  let updated = match raw_get_module_identifier(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("identifier read must succeed"),
  };
  assert(updated.as_str() == "renamed");
  let source = match raw_get_source_filename(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("source filename read must succeed"),
  };
  assert(source.as_str() == "source.seal");
  let triple = match raw_get_target(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target triple read must succeed"),
  };
  assert(triple.as_str() == "x86_64-unknown-linux-gnu");
  let layout = match raw_get_data_layout(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("data layout read must succeed"),
  };
  assert(layout.as_str() == "e-m:e-p:64:64");
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_module_invalid_inputs_return_typed_errors() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-errors") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  match raw_create_module(0usize as LLVMContextRef, "bad") {
    Result::Ok(_) => panic("null context must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_create_module(context, "bad\u{0}name") {
    Result::Ok(_) => panic("interior NUL in name must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
    }
  }
  match raw_set_module_identifier(module, "a\u{0}b") {
    Result::Ok(_) => panic("interior NUL in identifier must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
    }
  }
  raw_expect_ok(raw_set_data_layout(module, "e-m:e-p:64:64"));
  match raw_set_data_layout(module, "not-a-layout") {
    Result::Ok(_) => panic("malformed data layout must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert(!message.is_empty()),
        Option::None => panic("parser error must carry its LLVM message"),
      }
    }
  }
  match raw_set_data_layout(module, "e-\"") {
    Result::Ok(_) => panic("quote in data layout must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(
            message,
            "data layout must contain printable ASCII characters without quotes or backslashes",
          );
        }
        Option::None => panic("layout character error must carry its message"),
      }
    }
  }
  let layout = match raw_get_data_layout(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("data layout read must succeed"),
  };
  assert(layout.as_str() == "e-m:e-p:64:64");
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_module_null_handles_are_rejected_and_disposal_is_safe() {
  let null_module = 0usize as LLVMModuleRef;
  match raw_module_context(null_module) {
    Result::Ok(_) => panic("null module context must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_get_module_identifier(null_module) {
    Result::Ok(_) => panic("null module identifier must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_get_source_filename(null_module) {
    Result::Ok(_) => panic("null module source filename must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_get_target(null_module) {
    Result::Ok(_) => panic("null module target must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_get_data_layout(null_module) {
    Result::Ok(_) => panic("null module data layout must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_set_module_identifier(null_module, "x") {
    Result::Ok(_) => panic("null module setter must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_set_source_filename(null_module, "x") {
    Result::Ok(_) => panic("null module setter must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_set_target(null_module, "x") {
    Result::Ok(_) => panic("null module setter must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  match raw_set_data_layout(null_module, "e") {
    Result::Ok(_) => panic("null module setter must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
  raw_dispose_module(null_module);
}

@test
func copy_c_string_length_preserves_nul_and_rejects_invalid_utf8() {
  let mut with_nul: [u8; 3] = [0x61, 0x00, 0x62];
  let pointer = (&mut with_nul[0] as *raw mut u8) as *raw c_char;
  let copied = match copy_c_string_length(pointer, 3usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("length-based copy must succeed"),
  };
  assert_eq!(copied.len(), 3usize);
  assert(copied.as_str() == "a\u{0}b");
  let mut invalid: [u8; 3] = [0x61, 0xff, 0x62];
  let invalid_pointer = (&mut invalid[0] as *raw mut u8) as *raw c_char;
  match copy_c_string_length(invalid_pointer, 3usize) {
    Result::Ok(_) => panic("invalid UTF-8 must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidUtf8);
    }
  }
  match copy_c_string_length(0usize as *raw c_char, 0usize) {
    Result::Ok(_) => panic("null pointer must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
}

@test
func raw_module_lifecycle_loops_are_safe() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let mut index = 0usize;
  while index < 64usize {
    let module = match raw_create_module(context, "loop") {
      Result::Ok(value) => value,
      Result::Err(_) => panic("module creation must succeed"),
    };
    raw_expect_ok(raw_set_source_filename(module, "loop.seal"));
    raw_expect_ok(raw_set_data_layout(module, "e-p:64:64"));
    raw_dispose_module(module);
    index += 1usize;
  }
  raw_dispose_context(context);
}
