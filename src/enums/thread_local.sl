//! LLVM thread-local storage models.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Thread-local mode of a global variable, mirroring `LLVMThreadLocalMode`.
public enum ThreadLocalMode {
  /// Ordinary, non-thread-local global storage.
  NotThreadLocal,
  /// General-dynamic thread-local storage model.
  GeneralDynamic,
  /// Local-dynamic thread-local storage model.
  LocalDynamic,
  /// Initial-exec thread-local storage model.
  InitialExec,
  /// Local-exec thread-local storage model.
  LocalExec,
  /// A thread-local mode not defined by this LLVM baseline.
  Unknown(u32),
}

impl Copy for ThreadLocalMode {}

impl Clone for ThreadLocalMode {
  func clone(self: *ThreadLocalMode) -> ThreadLocalMode {
    *self
  }
}

impl PartialEq for ThreadLocalMode {
  func eq(self: *ThreadLocalMode, other: *ThreadLocalMode) -> bool {
    match *self {
      ThreadLocalMode::Unknown(code) => match *other {
        ThreadLocalMode::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        ThreadLocalMode::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for ThreadLocalMode {}

impl ThreadLocalMode {
  /// Returns the numeric `LLVMThreadLocalMode` code.
  public func code(self: *ThreadLocalMode) -> u32 {
    match *self {
      ThreadLocalMode::NotThreadLocal => 0u32,
      ThreadLocalMode::GeneralDynamic => 1u32,
      ThreadLocalMode::LocalDynamic => 2u32,
      ThreadLocalMode::InitialExec => 3u32,
      ThreadLocalMode::LocalExec => 4u32,
      ThreadLocalMode::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *ThreadLocalMode) -> *str {
    match *self {
      ThreadLocalMode::NotThreadLocal => "NotThreadLocal",
      ThreadLocalMode::GeneralDynamic => "GeneralDynamic",
      ThreadLocalMode::LocalDynamic => "LocalDynamic",
      ThreadLocalMode::InitialExec => "InitialExec",
      ThreadLocalMode::LocalExec => "LocalExec",
      ThreadLocalMode::Unknown(_) => "Unknown",
    }
  }

  /// Converts a raw LLVM thread-local code, preserving unknown codes.
  internal func from_code(code: u32) -> ThreadLocalMode {
    match code {
      0u32 => ThreadLocalMode::NotThreadLocal,
      1u32 => ThreadLocalMode::GeneralDynamic,
      2u32 => ThreadLocalMode::LocalDynamic,
      3u32 => ThreadLocalMode::InitialExec,
      4u32 => ThreadLocalMode::LocalExec,
      other => ThreadLocalMode::Unknown(other),
    }
  }

  /// Requires a known thread-local mode for an LLVM setter.
  internal func to_llvm_code(self: *ThreadLocalMode) -> Result<u32, Error> {
    match *self {
      ThreadLocalMode::Unknown(_) => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "thread local mode code is not supported",
      )),
      _ => Result::Ok((*self).code()),
    }
  }
}
