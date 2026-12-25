//! Atomic byte-file output for the public `io` module.
//!
//! Writes use a uniquely named sibling temporary file in the destination
//! directory, an exclusive create, complete write, file sync, and rename over
//! the destination. Any failure removes the temporary file and preserves the
//! previous destination.

module io;

use error::Error;
use error::ErrorKind;
use std::fs::File;
use std::fs::OpenOptions;
use std::fs::remove_file;
use std::fs::rename;
use std::io::Error as IoError;
use std::io::ErrorKind as IoErrorKind;
use std::path::Path;
use std::result::Result;
use std::string::String;

/// Maximum number of temporary-name attempts before reporting a collision.
const MAX_TEMP_ATTEMPTS: usize = 1024;

/// Appends `text` to `output`, returning false on allocation failure.
func append_text(output: *mut String, text: *str) -> bool {
  match (*output).try_push_str(text) {
    Result::Ok(_) => true,
    Result::Err(_) => false,
  }
}

/// Builds a `IoFailed` error with operation, path, OS message, and raw code.
func io_failure(operation: *str, path: *str, error: IoError) -> Error {
  let capacity = 64usize
    .saturating_add(operation.len())
    .saturating_add(path.len());
  let mut message = match String::try_with_capacity(capacity) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Error::new(ErrorKind::IoFailed);
    }
  };
  if !append_text(&mut message, "failed to ")
    || !append_text(&mut message, operation)
    || !append_text(&mut message, " '")
    || !append_text(&mut message, path)
    || !append_text(&mut message, "': ")
    || !append_text(&mut message, error.message())
  {
    return Error::new(ErrorKind::IoFailed);
  }
  match error.raw_os_error() {
    Option::Some(code) => {
      let suffix = format!(" (os error {})", code);
      if !append_text(&mut message, suffix.as_str()) {
        return Error::new(ErrorKind::IoFailed);
      }
    }
    Option::None => {}
  }
  Error::from_string(ErrorKind::IoFailed, message)
}

/// Adds a secondary temporary-file cleanup failure to the primary error.
func with_cleanup_failure(
  primary: Error,
  temp_path: *str,
  cleanup: IoError,
) -> Error {
  let primary_text = match primary.message() {
    Option::Some(text) => text,
    Option::None => "I/O operation failed",
  };
  let capacity = 64usize
    .saturating_add(primary_text.len())
    .saturating_add(temp_path.len());
  let mut message = match String::try_with_capacity(capacity) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return primary;
    }
  };
  if !append_text(&mut message, primary_text)
    || !append_text(&mut message, "; failed to remove temporary file '")
    || !append_text(&mut message, temp_path)
    || !append_text(&mut message, "': ")
    || !append_text(&mut message, cleanup.message())
  {
    return primary;
  }
  match cleanup.raw_os_error() {
    Option::Some(code) => {
      let suffix = format!(" (os error {})", code);
      if !append_text(&mut message, suffix.as_str()) {
        return primary;
      }
    }
    Option::None => {}
  }
  Error::from_string(ErrorKind::IoFailed, message)
}

/// Builds the sibling temporary path for `path` and `attempt`.
func temporary_path(path: *str, attempt: usize) -> Result<String, Error> {
  let capacity = path.len().saturating_add(32usize);
  let mut output = match String::try_with_capacity(capacity) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  if !append_text(&mut output, path) {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  let suffix = format!(".sllvm-tmp.{}", attempt);
  if !append_text(&mut output, suffix.as_str()) {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(output)
}

/// Writes all bytes to `file` and syncs file data and metadata.
func write_complete(
  file: *mut File,
  bytes: *[u8],
  path: *str,
) -> Result<(), Error> {
  match (*file).write_all_bytes(bytes) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(io_failure("write", path, error));
    }
  }
  match (*file).sync_all() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(io_failure("sync", path, error));
    }
  }
  Result::Ok(())
}

/// Writes `bytes` to `path` atomically.
///
/// A non-empty `path` without interior NUL bytes is required; an empty path
/// returns `ErrorKind::InvalidArgument` and an interior NUL returns
/// `ErrorKind::NulInString`. Parent directories are not created implicitly.
///
/// The write uses a uniquely named sibling temporary file opened with
/// exclusive creation, writes every byte, syncs the file, closes it, and
/// renames it over `path`. On any failure the temporary file is removed and
/// the previous destination stays unchanged. Every OS failure returns
/// `ErrorKind::IoFailed` with the operation, path, and OS message.
public func write_file_atomic(
  path: *str,
  bytes: *[u8],
) -> Result<(), Error> {
  match validate_required_text(path, "path must not be empty") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut attempt = 0usize;
  while attempt < MAX_TEMP_ATTEMPTS {
    let temp_path = match temporary_path(path, attempt) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let temp_view = Path::new(temp_path.as_str());
    match OpenOptions::new()
      .write(true)
      .create_new(true)
      .open(&temp_view)
    {
      Result::Ok(mut file) => {
        let write_result = write_complete(&mut file, bytes, path);
        drop(file);
        match write_result {
          Result::Ok(()) => {
            let target_view = Path::new(path);
            match rename(&temp_view, &target_view) {
              Result::Ok(()) => {
                return Result::Ok(());
              }
              Result::Err(error) => {
                let primary = io_failure("rename temporary file to", path, error);
                match remove_file(&temp_view) {
                  Result::Ok(()) => {
                    return Result::Err(primary);
                  }
                  Result::Err(cleanup) => {
                    return Result::Err(with_cleanup_failure(
                      primary,
                      temp_path.as_str(),
                      cleanup,
                    ));
                  }
                }
              }
            }
          }
          Result::Err(primary) => {
            match remove_file(&temp_view) {
              Result::Ok(()) => {
                return Result::Err(primary);
              }
              Result::Err(cleanup) => {
                return Result::Err(with_cleanup_failure(
                  primary,
                  temp_path.as_str(),
                  cleanup,
                ));
              }
            }
          }
        }
      }
      Result::Err(error) => {
        if error.kind() == IoErrorKind::ALREADY_EXISTS {
          attempt += 1usize;
          continue;
        }
        return Result::Err(io_failure(
          "create temporary file for",
          path,
          error,
        ));
      }
    }
  }
  let text = format!(
    "failed to create a unique temporary file for '{}'",
    path,
  );
  Result::Err(Error::with_message(ErrorKind::IoFailed, text.as_str()))
}
