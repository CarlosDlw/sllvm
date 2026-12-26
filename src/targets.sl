//! LLVM target registry initialization, target lookup, triples, and data
//! layout.
//!
//! The target registry is process-global LLVM state. sllvm keeps no mutable
//! global state of its own: initialization checks the runtime LLVM version and
//! then calls LLVM's own idempotent target initializers on every call. Every
//! public entry point that reads or writes the registry runs the same version
//! check and full initialization internally, so callers cannot use an
//! uninitialized registry. All operations are confined to one thread.
//!
//! [`Target`] is a borrowed `Copy` handle over a registry entry;
//! [`TargetData`] is an owned, context-independent layout value with `Drop`.
//! Host triple, triple normalization, and host CPU helpers in
//! `targets/triple.sl` return owned strings copied from LLVM-owned buffers.

module targets;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use support::llvm_version;
use support::require_supported_version;

/// Validates the runtime LLVM version and initializes every backend.
internal func ensure_initialized() -> Result<(), Error> {
  match require_supported_version(llvm_version()) {
    Result::Ok(_) => {
      ffi::raw_initialize_targets();
      Result::Ok(())
    }
    Result::Err(error) => Result::Err(error),
  }
}

/// Initializes the LLVM target registry for all backends built into libLLVM.
///
/// The operation is idempotent: calling it more than once leaves the registry
/// usable and does not duplicate entries. It changes process-global state in
/// LLVM, so it must be called before target lookup or target-machine creation,
/// on the same thread as those uses. It returns `UnsupportedVersion` when the
/// loaded LLVM major or minor version does not match this build.
public func initialize() -> Result<(), Error> {
  ensure_initialized()
}

/// Initializes all backends and confirms the host target supports code
/// generation and assembly output.
///
/// It validates the runtime version, runs the same full backend initializer
/// set as [`initialize`], then confirms that LLVM's default host triple
/// resolves and that the host target reports target-machine and asm-backend
/// support. A version mismatch returns `ErrorKind::UnsupportedVersion`. A
/// host triple that does not resolve returns `ErrorKind::InvalidArgument` with
/// LLVM's diagnostic, and a host target without target-machine or asm-backend
/// support returns `ErrorKind::InvalidArgument` with a message naming the
/// triple. The operation is idempotent.
public func initialize_native() -> Result<(), Error> {
  match ensure_initialized() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let triple = match ffi::raw_default_target_triple() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let target = match ffi::raw_target_from_triple(triple.as_str()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let has_target_machine = match ffi::raw_target_has_target_machine(target) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !has_target_machine {
    let text = format!(
      "host target for triple '{}' has no target machine support",
      triple.as_str(),
    );
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      text.as_str(),
    ));
  }
  let has_asm_backend = match ffi::raw_target_has_asm_backend(target) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !has_asm_backend {
    let text = format!(
      "host target for triple '{}' has no assembly backend support",
      triple.as_str(),
    );
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      text.as_str(),
    ));
  }
  Result::Ok(())
}
