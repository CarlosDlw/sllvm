// Integration tests for the public MemoryBuffer and atomic file output API.
// They use only the public sllvm API and standard-library file helpers.

use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::MemoryBuffer;
use sllvm::write_file_atomic;
use std::fs::create_dir_all;
use std::fs::metadata;
use std::fs::read;
use std::fs::remove_dir_all;
use std::fs::write;
use std::io::Error as IoError;
use std::path::Path;

const TEST_ROOT: *str = "/tmp/sllvm-5a-io-tests";

func prepare_dir(name: *str) -> String {
  let root = Path::new(TEST_ROOT);
  match remove_dir_all(&root) {
    Result::Ok(_) => {}
    Result::Err(_) => {}
  }
  let path = format!("{}/{}", TEST_ROOT, name);
  let view = Path::new(path.as_str());
  match create_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test directory creation must succeed"),
  }
  path
}

func cleanup_dir(path: *str) {
  let view = Path::new(path);
  match remove_dir_all(&view) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test directory cleanup must succeed"),
  }
}

func expect_buffer(result: Result<MemoryBuffer, Error>) -> MemoryBuffer {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("memory buffer creation must succeed"),
  }
}

func expect_vec(result: Result<Vec<u8>, Error>) -> Vec<u8> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("byte copy must succeed"),
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_std_ok(result: Result<(), IoError>) {
  match result {
    Result::Ok(_) => {},
    Result::Err(_) => panic("test file operation must succeed")
  }
}

func read_file(path: *str) -> Vec<u8> {
  let view = Path::new(path);
  match read(&view) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("test file read must succeed"),
  }
}

func write_file(path: *str, bytes: *[u8]) {
  let view = Path::new(path);
  match write(&view, bytes) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("test file write must succeed"),
  }
}

func assert_missing(path: *str) {
  let view = Path::new(path);
  match metadata(&view) {
    Result::Ok(_) => panic("the path must not exist"),
    Result::Err(_) => {}
  }
}

func assert_bytes_equal(actual: *[u8], expected: *[u8]) {
  assert_eq!(actual.len(), expected.len());
  let mut index = 0usize;
  while index < expected.len() {
    assert_eq!(actual[index], expected[index]);
    index += 1usize;
  }
}

func assert_nul_in_string(error: Error, expected_position: usize) {
  let kind = error.kind();
  assert(kind == ErrorKind::NulInString);
  let expected = format!("interior zero byte at position {}", expected_position);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected.as_str()),
    Option::None => panic("the NUL error must carry its position"),
  }
}

func assert_io_failed(error: Error) {
  let kind = error.kind();
  assert(kind == ErrorKind::IoFailed);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("the I/O error must carry a message"),
  }
}

func assert_invalid_argument(error: Error, expected: *str) {
  let kind = error.kind();
  assert(kind == ErrorKind::InvalidArgument);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func memory_buffer_copies_bytes_and_borrows_a_live_view() {
  let mut input: [u8; 6] = [0u8, 1u8, 2u8, 254u8, 255u8, 65u8];
  let buffer = expect_buffer(MemoryBuffer::from_bytes(&input[..], "unit-buffer"));
  input[0] = 99u8;
  assert_eq!(buffer.len(), 6usize);
  assert(!buffer.is_empty());
  match buffer.bytes() {
    Result::Ok(view) => {
      assert_eq!(view.len(), 6usize);
      assert_eq!(view[0], 0u8);
      assert_eq!(view[1], 1u8);
      assert_eq!(view[3], 254u8);
      assert_eq!(view[4], 255u8);
      assert_eq!(view[5], 65u8);
    }
    Result::Err(_) => panic("borrowed buffer bytes must be accessible"),
  }
  let copy = expect_vec(buffer.to_vec());
  assert_eq!(copy.len(), 6usize);
  let expected: [u8; 6] = [0u8, 1u8, 2u8, 254u8, 255u8, 65u8];
  assert_bytes_equal(copy.as_slice(), &expected[..]);
}

@test
func memory_buffer_handles_empty_content_and_repeated_drops() {
  let empty: [u8; 0] = [];
  let mut index = 0usize;
  while index < 64usize {
    let buffer = expect_buffer(MemoryBuffer::from_bytes(&empty[..], "empty-buffer"));
    assert_eq!(buffer.len(), 0usize);
    assert(buffer.is_empty());
    match buffer.bytes() {
      Result::Ok(view) => assert_eq!(view.len(), 0usize),
      Result::Err(_) => panic("empty buffer must expose an empty view"),
    }
    let copy = expect_vec(buffer.to_vec());
    assert_eq!(copy.len(), 0usize);
    index += 1usize;
  }
}

@test
func memory_buffer_validates_names_and_loads_files() {
  let dir = prepare_dir("buffer");
  let file_path = format!("{}/source.bin", dir.as_str());
  let contents: [u8; 4] = [0u8, 66u8, 67u8, 255u8];
  write_file(file_path.as_str(), &contents[..]);
  let buffer = expect_buffer(MemoryBuffer::from_file(file_path.as_str()));
  assert_eq!(buffer.len(), 4usize);
  assert(!buffer.is_empty());
  match buffer.bytes() {
    Result::Ok(view) => assert_bytes_equal(view, &contents[..]),
    Result::Err(_) => panic("file-backed buffer bytes must be accessible"),
  }
  let copy = expect_vec(buffer.to_vec());
  assert_bytes_equal(copy.as_slice(), &contents[..]);

  let bytes: [u8; 1] = [7u8];
  assert_invalid_argument(
    expect_error(MemoryBuffer::from_bytes(&bytes[..], "")),
    "buffer name must not be empty",
  );
  assert_nul_in_string(
    expect_error(MemoryBuffer::from_bytes(&bytes[..], "a\u{0}b")),
    1usize,
  );
  assert_invalid_argument(
    expect_error(MemoryBuffer::from_file("")),
    "path must not be empty",
  );
  assert_nul_in_string(
    expect_error(MemoryBuffer::from_file("dir/\u{0}file")),
    4usize,
  );
  let missing = format!("{}/missing.bin", dir.as_str());
  assert_io_failed(expect_error(MemoryBuffer::from_file(missing.as_str())));
  cleanup_dir(dir.as_str());
}

@test
func atomic_write_creates_overwrites_and_skips_colliding_temp_names() {
  let dir = prepare_dir("atomic-success");
  let target = format!("{}/target.bin", dir.as_str());
  let first: [u8; 3] = [1u8, 2u8, 3u8];
  expect_ok(write_file_atomic(target.as_str(), &first[..]));
  let read_first = read_file(target.as_str());
  assert_bytes_equal(read_first.as_slice(), &first[..]);
  assert_missing(format!("{}.sllvm-tmp.0", target.as_str()).as_str());

  let second: [u8; 4] = [9u8, 8u8, 7u8, 6u8];
  expect_ok(write_file_atomic(target.as_str(), &second[..]));
  let read_second = read_file(target.as_str());
  assert_bytes_equal(read_second.as_slice(), &second[..]);

  let collision = format!("{}.sllvm-tmp.0", target.as_str());
  let reserved: [u8; 8] = [114u8, 101u8, 115u8, 101u8, 114u8, 118u8, 101u8, 100u8];
  write_file(collision.as_str(), &reserved[..]);
  let third: [u8; 2] = [42u8, 43u8];
  expect_ok(write_file_atomic(target.as_str(), &third[..]));
  let read_third = read_file(target.as_str());
  assert_bytes_equal(read_third.as_slice(), &third[..]);
  let read_collision = read_file(collision.as_str());
  assert_bytes_equal(read_collision.as_slice(), &reserved[..]);

  let empty: [u8; 0] = [];
  let empty_target = format!("{}/empty.bin", dir.as_str());
  expect_ok(write_file_atomic(empty_target.as_str(), &empty[..]));
  let read_empty = read_file(empty_target.as_str());
  assert_eq!(read_empty.len(), 0usize);
  cleanup_dir(dir.as_str());
}

@test
func atomic_write_failures_are_typed_and_preserve_destination() {
  let dir = prepare_dir("atomic-failure");
  let target_dir = format!("{}/existing-dir", dir.as_str());
  let view = Path::new(target_dir.as_str());
  expect_std_ok(create_dir_all(&view));
  let sentinel = format!("{}/sentinel.txt", target_dir.as_str());
  let marker: [u8; 4] = [65u8, 66u8, 67u8, 68u8];
  write_file(sentinel.as_str(), &marker[..]);
  let payload: [u8; 3] = [1u8, 2u8, 3u8];
  assert_io_failed(expect_error(write_file_atomic(
    target_dir.as_str(),
    &payload[..],
  )));
  let read_sentinel = read_file(sentinel.as_str());
  assert_bytes_equal(read_sentinel.as_slice(), &marker[..]);
  assert_missing(format!("{}.sllvm-tmp.0", target_dir.as_str()).as_str());

  let missing_parent = format!("{}/missing/target.bin", dir.as_str());
  assert_io_failed(expect_error(write_file_atomic(
    missing_parent.as_str(),
    &payload[..],
  )));
  assert_invalid_argument(
    expect_error(write_file_atomic("", &payload[..])),
    "path must not be empty",
  );
  assert_nul_in_string(
    expect_error(write_file_atomic("bad\u{0}path", &payload[..])),
    3usize,
  );
  cleanup_dir(dir.as_str());
}
