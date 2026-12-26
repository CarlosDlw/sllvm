// Integration tests for target initialization, target lookup, triples, and
// host queries.

use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Target;
use sllvm::initialize_native_targets;
use sllvm::initialize_targets;
use sllvm::targets::host_cpu_features;
use sllvm::targets::host_cpu_name;
use sllvm::targets::host_triple;
use sllvm::targets::normalize_triple;

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the operation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the operation must succeed"),
  }
}

func assert_error_message(error: Error, kind: ErrorKind, expected: *str) {
  let actual = error.kind();
  assert(actual == kind);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_non_empty_message(error: Error, kind: ErrorKind) {
  let actual = error.kind();
  assert(actual == kind);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func target_initialization_is_idempotent_in_all_forms() {
  expect_ok(initialize_targets());
  expect_ok(initialize_targets());
  expect_ok(sllvm::targets::initialize());
  expect_ok(initialize_native_targets());
  expect_ok(initialize_native_targets());
  expect_ok(sllvm::targets::initialize_native());
}

@test
func enumeration_includes_the_host_and_entries_copy_metadata() {
  let targets = expect_value(Target::all());
  assert(targets.len() > 0usize);
  let host = expect_value(Target::host());
  let mut found_host = false;
  let mut index = 0usize;
  while index < targets.len() {
    let target = targets[index];
    let name = expect_value(target.name());
    assert(!name.is_empty());
    let description = expect_value(target.description());
    assert(!description.is_empty());
    let _ = expect_value(target.has_jit());
    let _ = expect_value(target.has_target_machine());
    let _ = expect_value(target.has_asm_backend());
    if target.is_same(host) {
      found_host = true;
    }
    index += 1usize;
  }
  assert(found_host);
}

@test
func host_resolves_by_name_and_by_default_triple() {
  let host = expect_value(Target::host());
  let host_name = expect_value(host.name());
  let by_name = expect_value(Target::by_name(host_name.as_str()));
  assert(by_name.is_same(host));
  let by_name_again = expect_value(Target::by_name(host_name.as_str()));
  assert(by_name_again.is_same(host));
  let triple = expect_value(host_triple());
  assert(!triple.is_empty());
  let by_triple = expect_value(Target::from_triple(triple.as_str()));
  assert(by_triple.is_same(host));
  let host_again = expect_value(Target::host());
  assert(by_triple.is_same(host_again));
  assert(expect_value(host.has_target_machine()));
  assert(expect_value(host.has_asm_backend()));
  let _ = expect_value(host.has_jit());
  let all = expect_value(Target::all());
  if all.len() > 1usize {
    let mut other_found = false;
    let mut index = 0usize;
    while index < all.len() {
      if !all[index].is_same(host) {
        other_found = true;
      }
      index += 1usize;
    }
    assert(other_found);
  }
}

@test
func lookup_errors_are_typed_and_carry_messages() {
  let empty_name = expect_error(Target::by_name(""));
  assert_error_message(
    empty_name,
    ErrorKind::InvalidArgument,
    "target name must not be empty",
  );
  let nul_name = expect_error(Target::by_name("ab\u{0}cd"));
  assert_error_message(
    nul_name,
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  let unknown_name = expect_error(Target::by_name("not-a-registered-target"));
  assert_error_message(
    unknown_name,
    ErrorKind::InvalidArgument,
    "unknown target name 'not-a-registered-target'",
  );
  let empty_triple = expect_error(Target::from_triple(""));
  assert_non_empty_message(empty_triple, ErrorKind::InvalidArgument);
  let unknown_triple = expect_error(
    Target::from_triple("definitely-not-a-target-triple-zzz"),
  );
  assert_non_empty_message(unknown_triple, ErrorKind::InvalidArgument);
  let nul_triple = expect_error(Target::from_triple("ab\u{0}cd"));
  assert_error_message(
    nul_triple,
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
}

@test
func triple_and_host_helpers_return_owned_strings() {
  let first = expect_value(host_triple());
  assert(!first.is_empty());
  let second = expect_value(host_triple());
  assert_eq!(first.as_str(), second.as_str());
  let normalized = expect_value(normalize_triple(first.as_str()));
  assert(!normalized.is_empty());
  let normalized_again = expect_value(normalize_triple(normalized.as_str()));
  assert_eq!(normalized_again.as_str(), normalized.as_str());
  let empty = expect_value(normalize_triple(""));
  assert_eq!(empty.as_str(), "unknown");
  let short = expect_value(normalize_triple("x86_64-pc-linux"));
  assert(!short.is_empty());
  let short_again = expect_value(normalize_triple(short.as_str()));
  assert_eq!(short_again.as_str(), short.as_str());
  let cpu = expect_value(host_cpu_name());
  let features = expect_value(host_cpu_features());
  let _ = cpu;
  let _ = features;
  let nul = expect_error(normalize_triple("ab\u{0}cd"));
  assert_error_message(
    nul,
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
}
