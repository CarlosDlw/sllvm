//! LLVM target registry initialization.
//!
//! The target registry is process-global LLVM state. sllvm keeps no mutable
//! global state of its own: initialization checks the runtime LLVM version and
//! then calls LLVM's own idempotent target initializers on every call.

module targets;

use error::Error;
use std::result::Result;
use support::llvm_version;
use support::require_supported_version;

/// Initializes the LLVM target registry for all backends built into libLLVM.
///
/// The operation is idempotent: calling it more than once leaves the registry
/// usable and does not duplicate entries. It changes process-global state in
/// LLVM, so it must be called before target lookup or target-machine creation,
/// on the same thread as those uses. It returns `UnsupportedVersion` when the
/// loaded LLVM major or minor version does not match this build.
public func initialize() -> Result<(), Error> {
  match require_supported_version(llvm_version()) {
    Result::Ok(_) => {
      ffi::raw_initialize_targets();
      Result::Ok(())
    }
    Result::Err(error) => Result::Err(error),
  }
}
