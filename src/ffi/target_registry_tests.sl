// Unit tests for target-registry, triple, and host-query FFI wrappers, plus
// byte-order enum conversion.

@cfg(feature("llvm_23_1"))
module ffi;

use enums::ByteOrder;
use error::Error;
use error::ErrorKind;
use std::result::Result;

func registry_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw operation must fail"),
    Result::Err(error) => error,
  }
}

func registry_assert_kind(error: Error, kind: ErrorKind) {
  let actual = error.kind();
  if actual != kind {
    panic("the error kind must match");
  }
}

func registry_assert_invalid(error: Error, expected: *str) {
  let actual_kind = error.kind();
  if actual_kind != ErrorKind::InvalidArgument {
    panic("the error kind must be InvalidArgument");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the error message must match");
      }
    }
    Option::None => panic("the invalid-argument error must carry its message"),
  }
}

@test
func raw_target_queries_reject_null_handles() {
  let null_target = 0usize as LLVMTargetRef;
  registry_assert_kind(
    registry_expect_error(raw_target_name(null_target)),
    ErrorKind::NullHandle,
  );
  registry_assert_kind(
    registry_expect_error(raw_target_description(null_target)),
    ErrorKind::NullHandle,
  );
  registry_assert_kind(
    registry_expect_error(raw_target_has_jit(null_target)),
    ErrorKind::NullHandle,
  );
  registry_assert_kind(
    registry_expect_error(raw_target_has_target_machine(null_target)),
    ErrorKind::NullHandle,
  );
  registry_assert_kind(
    registry_expect_error(raw_target_has_asm_backend(null_target)),
    ErrorKind::NullHandle,
  );
  registry_assert_kind(
    registry_expect_error(raw_next_target(null_target)),
    ErrorKind::NullHandle,
  );
}

@test
func raw_target_lookup_rejects_invalid_inputs() {
  raw_initialize_targets();
  let empty_name = registry_expect_error(raw_target_from_name(""));
  registry_assert_invalid(empty_name, "target name must not be empty");
  let nul_name = registry_expect_error(raw_target_from_name("ab\u{0}cd"));
  let nul_name_kind = nul_name.kind();
  assert(nul_name_kind == ErrorKind::NulInString);
  match nul_name.message() {
    Option::Some(message) => {
      assert_eq!(message, "interior zero byte at position 2");
    }
    Option::None => panic("the NUL error must carry its offset"),
  }
  let unknown_name = registry_expect_error(
    raw_target_from_name("not-a-registered-target"),
  );
  registry_assert_invalid(
    unknown_name,
    "unknown target name 'not-a-registered-target'",
  );
  let empty_triple = registry_expect_error(raw_target_from_triple(""));
  let empty_triple_kind = empty_triple.kind();
  assert(empty_triple_kind == ErrorKind::InvalidArgument);
  match empty_triple.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("an empty triple must carry LLVM's message"),
  }
  let unknown_triple = registry_expect_error(
    raw_target_from_triple("not-a-real-llvm-triple-zzz"),
  );
  let unknown_triple_kind = unknown_triple.kind();
  assert(unknown_triple_kind == ErrorKind::InvalidArgument);
  match unknown_triple.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("an unknown triple must carry LLVM's message"),
  }
  let nul_triple = registry_expect_error(raw_target_from_triple("ab\u{0}cd"));
  let nul_triple_kind = nul_triple.kind();
  assert(nul_triple_kind == ErrorKind::NulInString);
  match nul_triple.message() {
    Option::Some(message) => {
      assert_eq!(message, "interior zero byte at position 2");
    }
    Option::None => panic("the NUL error must carry its offset"),
  }
}

@test
func raw_target_metadata_copies_and_flags_work() {
  raw_initialize_targets();
  let target = match raw_first_target() {
    Option::Some(value) => value,
    Option::None => panic("the initialized registry must have a first target"),
  };
  let name_a = match raw_target_name(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target name must copy"),
  };
  let name_b = match raw_target_name(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target name must copy"),
  };
  assert(!name_a.is_empty());
  assert_eq!(name_a.as_str(), name_b.as_str());
  let description_a = match raw_target_description(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target description must copy"),
  };
  let description_b = match raw_target_description(target) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target description must copy"),
  };
  assert(!description_a.is_empty());
  assert_eq!(description_a.as_str(), description_b.as_str());
  match raw_target_has_jit(target) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the JIT flag query must succeed"),
  }
  match raw_target_has_target_machine(target) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the target-machine flag query must succeed"),
  }
  match raw_target_has_asm_backend(target) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the asm-backend flag query must succeed"),
  }
  let resolved = match raw_target_from_name(name_a.as_str()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("a registered target name must resolve"),
  };
  assert(resolved as usize == target as usize);
}

@test
func raw_target_enumeration_reaches_the_end_once() {
  raw_initialize_targets();
  let first = match raw_first_target() {
    Option::Some(value) => value,
    Option::None => panic("the initialized registry must not be empty"),
  };
  let mut count = 0u32;
  let mut current = first;
  let mut last = first;
  let mut done = false;
  while !done {
    count += 1u32;
    match raw_next_target(current) {
      Result::Ok(Option::Some(next)) => {
        last = next;
        current = next;
      }
      Result::Ok(Option::None) => {
        done = true;
      }
      Result::Err(_) => panic("target iteration must succeed"),
    }
  }
  assert(count >= 1u32);
  match raw_next_target(last) {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("the last target must have no next"),
    Result::Err(_) => panic("the end-of-list query must succeed"),
  }
}

@test
func raw_triple_and_host_messages_are_copied_and_disposed() {
  raw_initialize_targets();
  let mut round = 0u32;
  while round < 4u32 {
    let triple = match raw_default_target_triple() {
      Result::Ok(value) => value,
      Result::Err(_) => panic("the default host triple must be returned"),
    };
    assert(!triple.is_empty());
    let resolved = match raw_target_from_triple(triple.as_str()) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("the default host triple must resolve"),
    };
    let name = match raw_target_name(resolved) {
      Result::Ok(value) => value,
      Result::Err(_) => panic("the resolved target name must copy"),
    };
    assert(!name.is_empty());
    let empty = match raw_normalize_target_triple("") {
      Result::Ok(value) => value,
      Result::Err(_) => panic("the empty triple must normalize"),
    };
    assert_eq!(empty.as_str(), "unknown");
    let normalized = match raw_normalize_target_triple("x86_64-pc-linux") {
      Result::Ok(value) => value,
      Result::Err(_) => panic("the short triple must normalize"),
    };
    assert(!normalized.is_empty());
    match raw_host_cpu_name() {
      Result::Ok(_) => {}
      Result::Err(_) => panic("the host CPU name must be returned"),
    }
    match raw_host_cpu_features() {
      Result::Ok(_) => {}
      Result::Err(_) => panic("the host CPU features must be returned"),
    }
    round += 1u32;
  }
  let nul = registry_expect_error(raw_normalize_target_triple("ab\u{0}cd"));
  let nul_kind = nul.kind();
  assert(nul_kind == ErrorKind::NulInString);
  match nul.message() {
    Option::Some(message) => {
      assert_eq!(message, "interior zero byte at position 2");
    }
    Option::None => panic("the NUL error must carry its offset"),
  }
}

@test
func byte_order_code_conversion_accepts_only_llvm_codes() {
  match byte_order_from_code(0u32) {
    Result::Ok(value) => assert(value == ByteOrder::BigEndian),
    Result::Err(_) => panic("code 0 must map to BigEndian"),
  }
  match byte_order_from_code(1u32) {
    Result::Ok(value) => assert(value == ByteOrder::LittleEndian),
    Result::Err(_) => panic("code 1 must map to LittleEndian"),
  }
  let invalid = registry_expect_error(byte_order_from_code(2u32));
  registry_assert_invalid(invalid, "byte order code is not supported");
  let high = registry_expect_error(byte_order_from_code(99u32));
  registry_assert_invalid(high, "byte order code is not supported");
}
