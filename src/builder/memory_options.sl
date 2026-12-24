//! Options for memory and atomic builder operations.
//!
//! Option values are plain data. Builder methods validate orderings, alignment,
//! and sync scopes before calling LLVM.

module builder;

use enums::AtomicOrdering;
use error::Error;
use error::ErrorKind;
use std::result::Result;

/// LLVM synchronization scope id for the system scope.
const SYSTEM_SYNC_SCOPE: u32 = 1u32;

/// Options for load instructions.
public struct LoadOptions {
  /// When true, the load is marked `volatile`.
  public is_volatile: bool,
  /// The atomic ordering; defaults to `NotAtomic`.
  public ordering: AtomicOrdering,
  /// The alignment in bytes; zero leaves the alignment unspecified.
  public alignment: u32,
  /// The LLVM sync scope id; 1 selects the system scope and 0 selects
  /// single-thread scope.
  public sync_scope: u32,
}

impl LoadOptions {
  /// Returns the default non-atomic, non-volatile load options.
  public func new() -> LoadOptions {
    LoadOptions {
      is_volatile: false,
      ordering: AtomicOrdering::NotAtomic,
      alignment: 0u32,
      sync_scope: SYSTEM_SYNC_SCOPE,
    }
  }
}

impl Copy for LoadOptions {}

impl Clone for LoadOptions {
  func clone(self: *LoadOptions) -> LoadOptions {
    *self
  }
}

impl PartialEq for LoadOptions {
  func eq(self: *LoadOptions, other: *LoadOptions) -> bool {
    (*self).is_volatile == (*other).is_volatile
      && (*self).ordering == (*other).ordering
      && (*self).alignment == (*other).alignment
      && (*self).sync_scope == (*other).sync_scope
  }
}

impl Eq for LoadOptions {}

/// Options for store instructions.
public struct StoreOptions {
  /// When true, the store is marked `volatile`.
  public is_volatile: bool,
  /// The atomic ordering; defaults to `NotAtomic`.
  public ordering: AtomicOrdering,
  /// The alignment in bytes; zero leaves the alignment unspecified.
  public alignment: u32,
  /// The LLVM sync scope id; 1 selects the system scope and 0 selects
  /// single-thread scope.
  public sync_scope: u32,
}

impl StoreOptions {
  /// Returns the default non-atomic, non-volatile store options.
  public func new() -> StoreOptions {
    StoreOptions {
      is_volatile: false,
      ordering: AtomicOrdering::NotAtomic,
      alignment: 0u32,
      sync_scope: SYSTEM_SYNC_SCOPE,
    }
  }
}

impl Copy for StoreOptions {}

impl Clone for StoreOptions {
  func clone(self: *StoreOptions) -> StoreOptions {
    *self
  }
}

impl PartialEq for StoreOptions {
  func eq(self: *StoreOptions, other: *StoreOptions) -> bool {
    (*self).is_volatile == (*other).is_volatile
      && (*self).ordering == (*other).ordering
      && (*self).alignment == (*other).alignment
      && (*self).sync_scope == (*other).sync_scope
  }
}

impl Eq for StoreOptions {}

/// Options for atomic compare-and-exchange instructions.
public struct AtomicCmpXchgOptions {
  /// When true, the comparison may fail spuriously.
  public weak: bool,
  /// The LLVM sync scope id; 1 selects the system scope and 0 selects
  /// single-thread scope.
  public sync_scope: u32,
}

impl AtomicCmpXchgOptions {
  /// Returns strong compare-exchange options in the default sync scope.
  public func new() -> AtomicCmpXchgOptions {
    AtomicCmpXchgOptions {
      weak: false,
      sync_scope: SYSTEM_SYNC_SCOPE,
    }
  }
}

impl Copy for AtomicCmpXchgOptions {}

impl Clone for AtomicCmpXchgOptions {
  func clone(self: *AtomicCmpXchgOptions) -> AtomicCmpXchgOptions {
    *self
  }
}

impl PartialEq for AtomicCmpXchgOptions {
  func eq(self: *AtomicCmpXchgOptions, other: *AtomicCmpXchgOptions) -> bool {
    (*self).weak == (*other).weak
      && (*self).sync_scope == (*other).sync_scope
  }
}

impl Eq for AtomicCmpXchgOptions {}

/// Validates load options and returns the ordering code.
internal func validate_load_options(
  options: LoadOptions,
) -> Result<u32, Error> {
  match validate_memory_alignment(options.alignment) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let code = match options.ordering.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code != 0u32
    && code != 1u32
    && code != 2u32
    && code != 4u32
    && code != 7u32
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "load ordering must be not atomic, unordered, monotonic, acquire, or sequentially consistent",
    ));
  }
  if code == 0u32 && options.sync_scope != SYSTEM_SYNC_SCOPE {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "atomic sync scope requires an atomic ordering",
    ));
  }
  Result::Ok(code)
}

/// Validates store options and returns the ordering code.
internal func validate_store_options(
  options: StoreOptions,
) -> Result<u32, Error> {
  match validate_memory_alignment(options.alignment) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let code = match options.ordering.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code != 0u32
    && code != 1u32
    && code != 2u32
    && code != 5u32
    && code != 7u32
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "store ordering must be not atomic, unordered, monotonic, release, or sequentially consistent",
    ));
  }
  if code == 0u32 && options.sync_scope != SYSTEM_SYNC_SCOPE {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "atomic sync scope requires an atomic ordering",
    ));
  }
  Result::Ok(code)
}
