//! LLVM memory atomic orderings.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Ordering of an atomic memory operation.
///
/// The numeric codes mirror `LLVMAtomicOrdering` for LLVM 23.1. Code 3 is not
/// defined by LLVM and is preserved through `Unknown(u32)`.
public enum AtomicOrdering {
  /// A non-atomic operation.
  NotAtomic,
  /// Unordered atomics.
  Unordered,
  /// Monotonic atomics.
  Monotonic,
  /// Acquire ordering.
  Acquire,
  /// Release ordering.
  Release,
  /// Acquire-release ordering.
  AcquireRelease,
  /// Sequentially consistent ordering.
  SequentiallyConsistent,
  /// An ordering code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for AtomicOrdering {}

impl Clone for AtomicOrdering {
  func clone(self: *AtomicOrdering) -> AtomicOrdering {
    *self
  }
}

impl PartialEq for AtomicOrdering {
  func eq(self: *AtomicOrdering, other: *AtomicOrdering) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for AtomicOrdering {}

impl AtomicOrdering {
  /// Returns the numeric `LLVMAtomicOrdering` code.
  public func code(self: *AtomicOrdering) -> u32 {
    match *self {
      AtomicOrdering::NotAtomic => 0u32,
      AtomicOrdering::Unordered => 1u32,
      AtomicOrdering::Monotonic => 2u32,
      AtomicOrdering::Acquire => 4u32,
      AtomicOrdering::Release => 5u32,
      AtomicOrdering::AcquireRelease => 6u32,
      AtomicOrdering::SequentiallyConsistent => 7u32,
      AtomicOrdering::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name of this ordering.
  public func name(self: *AtomicOrdering) -> *str {
    match *self {
      AtomicOrdering::NotAtomic => "NotAtomic",
      AtomicOrdering::Unordered => "Unordered",
      AtomicOrdering::Monotonic => "Monotonic",
      AtomicOrdering::Acquire => "Acquire",
      AtomicOrdering::Release => "Release",
      AtomicOrdering::AcquireRelease => "AcquireRelease",
      AtomicOrdering::SequentiallyConsistent => "SequentiallyConsistent",
      AtomicOrdering::Unknown(_) => "Unknown",
    }
  }

  /// Converts the ordering to a validated LLVM code.
  internal func to_llvm_code(self: *AtomicOrdering) -> Result<u32, Error> {
    let code = (*self).code();
    if code != 0u32
      && code != 1u32
      && code != 2u32
      && code != 4u32
      && code != 5u32
      && code != 6u32
      && code != 7u32
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unknown atomic ordering",
      ));
    }
    Result::Ok(code)
  }
}

/// Converts a raw `LLVMAtomicOrdering` code into the public enum.
internal func atomic_ordering_from_code(code: u32) -> AtomicOrdering {
  match code {
    0u32 => AtomicOrdering::NotAtomic,
    1u32 => AtomicOrdering::Unordered,
    2u32 => AtomicOrdering::Monotonic,
    4u32 => AtomicOrdering::Acquire,
    5u32 => AtomicOrdering::Release,
    6u32 => AtomicOrdering::AcquireRelease,
    7u32 => AtomicOrdering::SequentiallyConsistent,
    other => AtomicOrdering::Unknown(other),
  }
}
