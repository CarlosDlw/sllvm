//! Borrowed target descriptors from LLVM's process-global registry.
//!
//! `Target` is `Copy` and never disposes the registry entry. Enumeration,
//! name lookup, triple lookup, and host resolution validate inputs and run the
//! version check plus full target initialization before calling LLVM.

module targets;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// A borrowed handle to a target in LLVM's process-global registry.
///
/// The handle is valid for the process lifetime once target initialization
/// has run. It is `Copy`, owns nothing, and never needs disposal. LLVM's
/// registry entries are process-global and confined to one thread by sllvm's
/// single-thread contract.
public struct Target {
  raw: ffi::LLVMTargetRef,
}

impl Copy for Target {}

impl Clone for Target {
  func clone(self: *Target) -> Target {
    *self
  }
}

impl Target {
  /// Returns the private LLVM target handle for internal operations.
  internal func raw_handle(self: *Target) -> ffi::LLVMTargetRef {
    (*self).raw
  }

  /// Wraps a live target registry handle.
  internal func from_raw(raw: ffi::LLVMTargetRef) -> Result<Target, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    Result::Ok(Target { raw: raw })
  }

  /// Returns every registered target in registry order.
  ///
  /// The runtime LLVM version is checked and all backends are initialized
  /// before enumeration. An allocation failure returns
  /// `ErrorKind::AllocationFailed`.
  public func all() -> Result<Vec<Target>, Error> {
    match ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut targets = match Vec::<Target>::try_with_capacity(20usize) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let first = match ffi::raw_first_target() {
      Option::Some(value) => value,
      Option::None => {
        return Result::Ok(targets);
      }
    };
    let mut current = first;
    while !current.is_null() {
      let target = match Target::from_raw(current) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      match targets.try_push(target) {
        Result::Ok(_) => {}
        Result::Err(_) => {
          return Result::Err(Error::new(ErrorKind::AllocationFailed));
        }
      }
      current = match ffi::raw_next_target(current) {
        Result::Ok(Option::Some(value)) => value,
        Result::Ok(Option::None) => 0usize as ffi::LLVMTargetRef,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
    }
    Result::Ok(targets)
  }

  /// Looks up a target by its registry name, such as `x86-64`.
  ///
  /// An empty name returns `ErrorKind::InvalidArgument` with
  /// `target name must not be empty`; an interior zero byte returns
  /// `ErrorKind::NulInString`. Unknown names return
  /// `ErrorKind::InvalidArgument` with `unknown target name '<name>'`.
  public func by_name(name: *str) -> Result<Target, Error> {
    match ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_target_from_name(name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Target::from_raw(raw)
  }

  /// Resolves the target that supports `triple`.
  ///
  /// LLVM's lookup is the authority for triple syntax. An interior zero byte
  /// returns `ErrorKind::NulInString`. Unknown or unsupported triples,
  /// including an empty triple, return `ErrorKind::InvalidArgument` with
  /// LLVM's diagnostic when one is available.
  public func from_triple(triple: *str) -> Result<Target, Error> {
    match ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_target_from_triple(triple) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Target::from_raw(raw)
  }

  /// Resolves the host target from LLVM's default target triple.
  ///
  /// It checks the runtime version and initializes all backends before
  /// resolving the default triple through target lookup.
  public func host() -> Result<Target, Error> {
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
    let raw = match ffi::raw_target_from_triple(triple.as_str()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Target::from_raw(raw)
  }

  /// Returns an owned copy of the target registry name.
  public func name(self: *Target) -> Result<String, Error> {
    ffi::raw_target_name((*self).raw)
  }

  /// Returns an owned copy of the target description.
  public func description(self: *Target) -> Result<String, Error> {
    ffi::raw_target_description((*self).raw)
  }

  /// Reports whether this target provides a JIT.
  public func has_jit(self: *Target) -> Result<bool, Error> {
    ffi::raw_target_has_jit((*self).raw)
  }

  /// Reports whether this target can create target machines.
  public func has_target_machine(self: *Target) -> Result<bool, Error> {
    ffi::raw_target_has_target_machine((*self).raw)
  }

  /// Reports whether this target has an assembly backend for code emission.
  public func has_asm_backend(self: *Target) -> Result<bool, Error> {
    ffi::raw_target_has_asm_backend((*self).raw)
  }

  /// Reports whether both handles name the same registry target.
  public func is_same(self: *Target, other: Target) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
