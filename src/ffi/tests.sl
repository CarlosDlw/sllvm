// Unit tests for the private FFI layer. They run in the library's unit test
// target, which can reach private and internal items, and never enter the
// public API snapshot.

@cfg(feature("llvm_23_1"))
module ffi;

use error::ErrorKind;
use std::result::Result;
use std::string::String;

@test
func seal_to_c_empty_string_round_trips() {
  let text = match to_c_string("") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("an empty Seal string is a valid C string"),
  };
  assert_eq!(text.len(), 0usize);
  assert_eq!(text.as_bytes_with_nul().len(), 1usize);
  let copy = match copy_c_string(text.as_c_char_ptr()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the empty C string must copy back"),
  };
  assert(copy.as_str() == "");
}

@test
func seal_to_c_long_string_round_trips() {
  let mut source = String::with_capacity(4096);
  let mut count = 0;
  while count < 400 {
    source.push_str("0123456789");
    count += 1;
  }
  assert_eq!(source.len(), 4000usize);
  let c_text = match to_c_string(source.as_str()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("a long Seal string must convert"),
  };
  assert_eq!(c_text.len(), 4000usize);
  let copy = match copy_c_string(c_text.as_c_char_ptr()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("a long C string must copy back"),
  };
  assert(copy.as_str() == source.as_str());
}

@test
func interior_nul_in_seal_string_is_rejected() {
  match to_c_string("ab\u{0}cd") {
    Result::Ok(_) => panic("an interior zero byte must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(message, "interior zero byte at position 2");
        }
        Option::None => panic("the conversion error must carry its offset"),
      }
    }
  }
}

@test
func utf8_string_round_trips_through_c() {
  let source = "olá 🦀 é";
  let c_text = match to_c_string(source) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("valid UTF-8 must convert to a C string"),
  };
  let copy = match copy_c_string(c_text.as_c_char_ptr()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("valid UTF-8 must copy back"),
  };
  assert(copy.as_str() == source);
}

@test
func invalid_utf8_from_c_returns_invalid_utf8() {
  let mut bytes: [u8; 3] = [0x61, 0xff, 0x00];
  let pointer = (&bytes[0] as *raw u8) as *raw c_char;
  match copy_c_string(pointer) {
    Result::Ok(_) => panic("invalid UTF-8 must not become a Seal string"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidUtf8);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(message, "invalid UTF-8 at byte 1");
        }
        Option::None => panic("the UTF-8 error must carry its position"),
      }
    }
  }
}

@test
func null_borrowed_c_string_returns_null_handle() {
  let null = 0usize as *raw c_char;
  match copy_c_string(null) {
    Result::Ok(_) => panic("a null C string is not a valid input"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NullHandle);
    }
  }
}

@test
func llvm_error_ref_message_is_copied_and_consumed() {
  let text = match to_c_string("unit error text") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the error message literal is valid"),
  };
  let reference = unsafe { LLVMCreateStringError(text.as_c_char_ptr()) };
  assert(!reference.is_null());
  let error = error_from_llvm_ref(reference);
  let error_kind = error.kind();
  assert(error_kind == ErrorKind::LlvmMessage);
  match error.message() {
    Option::Some(message) => assert_eq!(message, "unit error text"),
    Option::None => panic("the LLVM error must keep its message"),
  }
}

@test
func null_llvm_error_ref_returns_null_handle() {
  let error = error_from_llvm_ref(0usize as LLVMErrorRef);
  let error_kind = error.kind();
  assert(error_kind == ErrorKind::NullHandle);
}

@test
func llvm_owned_message_disposes_on_success() {
  let text = match to_c_string("owned llvm message") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the literal is valid"),
  };
  let raw = unsafe { LLVMCreateMessage(text.as_c_char_ptr()) };
  assert(!raw.is_null());
  let copy = match take_llvm_message(raw) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the owned LLVM message must copy"),
  };
  assert(copy.as_str() == "owned llvm message");
}

@test
func llvm_owned_message_disposes_on_invalid_utf8() {
  let mut bytes: [u8; 2] = [0xff, 0x00];
  let raw = unsafe { LLVMCreateMessage((&bytes[0] as *raw u8) as *raw c_char) };
  assert(!raw.is_null());
  match take_llvm_message(raw) {
    Result::Ok(_) => panic("invalid UTF-8 must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidUtf8);
      match error.message() {
        Option::Some(message) => assert_eq!(message, "invalid UTF-8 at byte 0"),
        Option::None => panic("the UTF-8 error must carry its position"),
      }
    }
  }
}

@test
func memory_buffer_round_trips_bytes() {
  let input: [u8; 5] = [0u8, 1u8, 2u8, 254u8, 255u8];
  let buffer = match RawMemoryBuffer::from_bytes_copy(&input[..], "unit-buffer") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("buffer creation must succeed"),
  };
  assert_eq!(buffer.len(), 5usize);
  let copy = match buffer.copy_bytes() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("buffer copy must succeed"),
  };
  assert_eq!(copy.len(), 5usize);
  let mut index: usize = 0;
  while index < 5usize {
    assert(copy[index] == input[index]);
    index += 1;
  }
}

@test
func memory_buffer_handles_empty_content() {
  let empty: [u8; 0] = [];
  let buffer = match RawMemoryBuffer::from_bytes_copy(&empty[..], "") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("an empty buffer is valid"),
  };
  assert_eq!(buffer.len(), 0usize);
  let copy = match buffer.copy_bytes() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("an empty buffer must copy"),
  };
  assert_eq!(copy.len(), 0usize);
}

@test
func memory_buffer_name_rejects_interior_nul() {
  let input: [u8; 1] = [7u8];
  match RawMemoryBuffer::from_bytes_copy(&input[..], "a\u{0}b") {
    Result::Ok(_) => panic("a buffer name with NUL must be rejected"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
    }
  }
}

@test
func target_lookup_failure_copies_and_disposes_llvm_message() {
  raw_initialize_targets();
      match raw_target_from_triple("not-a-real-llvm-triple-zzz") {
    Result::Ok(_) => panic("an unknown triple must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::InvalidArgument);
      match error.message() {
        Option::Some(message) => assert(!message.is_empty()),
        Option::None => panic("target lookup failure must keep its message"),
      }
    }
  }
}

@test
@cfg(target.arch == "x86_64" && target.os == "linux")
func initialization_registers_targets_and_is_idempotent() {
  raw_initialize_targets();
  raw_initialize_targets();
  let target = match raw_target_from_triple("x86_64-unknown-linux-gnu") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host target must resolve after initialization"),
  };
  let name = match raw_target_name(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the target name must copy"),
  };
  assert(name.as_str() == "x86-64");
}
