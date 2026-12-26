//! Internal LLVM target-registry, triple, and host-query wrappers.
//!
//! The registry is process-global LLVM state; callers initialize it through
//! the public `targets` module before lookup. Every wrapper validates null
//! handles, copies LLVM-owned strings before returning, and disposes every
//! LLVM-allocated message exactly once on success and failure.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

extern "c" {
  // llvm-c/TargetMachine.h — target registry
  func LLVMGetFirstTarget() -> LLVMTargetRef;
  func LLVMGetNextTarget(target: LLVMTargetRef) -> LLVMTargetRef;
  func LLVMGetTargetFromName(name: *raw c_char) -> LLVMTargetRef;
  func LLVMGetTargetFromTriple(
    triple: *raw c_char,
    target: *raw mut LLVMTargetRef,
    error_message: *raw mut *raw mut c_char,
  ) -> LLVMBool;
  func LLVMGetTargetName(target: LLVMTargetRef) -> *raw c_char;
  func LLVMGetTargetDescription(target: LLVMTargetRef) -> *raw c_char;
  func LLVMTargetHasJIT(target: LLVMTargetRef) -> LLVMBool;
  func LLVMTargetHasTargetMachine(target: LLVMTargetRef) -> LLVMBool;
  func LLVMTargetHasAsmBackend(target: LLVMTargetRef) -> LLVMBool;

  // llvm-c/TargetMachine.h — triples and host queries
  func LLVMGetDefaultTargetTriple() -> *raw mut c_char;
  func LLVMNormalizeTargetTriple(triple: *raw c_char) -> *raw mut c_char;
  func LLVMGetHostCPUName() -> *raw mut c_char;
  func LLVMGetHostCPUFeatures() -> *raw mut c_char;
}

/// Returns the first registered target, or `Option::None` for an empty list.
internal func raw_first_target() -> Option<LLVMTargetRef> {
  // The registry is process-global and borrowed handles are not disposed.
  let target = unsafe { LLVMGetFirstTarget() };
  if target.is_null() {
    return Option::None;
  }
  Option::Some(target)
}

/// Returns the next registered target after `target`.
///
/// A null handle returns `NullHandle`; the end of the registry returns
/// `Option::None`.
internal func raw_next_target(
  target: LLVMTargetRef,
) -> Result<Option<LLVMTargetRef>, Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // `target` is a live borrowed registry entry; LLVM returns its successor or
  // null at the end of the list.
  let next = unsafe { LLVMGetNextTarget(target) };
  if next.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(next))
}

/// Resolves a target by its registry name.
///
/// An empty name returns `InvalidArgument` before LLVM; an interior zero byte
/// returns `NulInString`. Unknown names return `InvalidArgument` with a
/// synthesized message because LLVM reports a null handle without a message.
internal func raw_target_from_name(
  name: *str,
) -> Result<LLVMTargetRef, Error> {
  if name.is_empty() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "target name must not be empty",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The name buffer is NUL-terminated and stays alive for the lookup; a
  // missing target is reported as null without a message.
  let target = unsafe { LLVMGetTargetFromName(c_name.as_c_char_ptr()) };
  if target.is_null() {
    let text = format!("unknown target name '{}'", name);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      text.as_str(),
    ));
  }
  Result::Ok(target)
}

/// Resolves a target through the LLVM target registry by triple.
///
/// An interior zero byte returns `NulInString`. Unknown or unsupported
/// triples return `InvalidArgument` with the copied LLVM diagnostic when LLVM
/// provides one, or with the synthesized message `unknown target triple`.
/// The returned handle is borrowed from LLVM's process-global registry and is
/// never disposed.
internal func raw_target_from_triple(
  triple: *str,
) -> Result<LLVMTargetRef, Error> {
  let c_triple = match to_c_string(triple) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut target: LLVMTargetRef = 0usize as *raw mut LLVMOpaqueTarget;
  let mut message: *raw mut c_char = 0usize as *raw mut c_char;
  // All out-pointers are valid stack places. The message, when written, is
  // owned by LLVM and disposed by `error_from_llvm_message`.
  let status = unsafe {
    LLVMGetTargetFromTriple(
      c_triple.as_c_char_ptr(),
      &mut target as *raw mut LLVMTargetRef,
      &mut message as *raw mut *raw mut c_char,
    )
  };
  if status != 0 {
    if !message.is_null() {
      return Result::Err(error_from_llvm_message(
        message,
        ErrorKind::InvalidArgument,
      ));
    }
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown target triple",
    ));
  }
  if target.is_null() {
    if !message.is_null() {
      let _ = take_llvm_message(message);
    }
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(target)
}

/// Copies the LLVM target name for a live target handle.
internal func raw_target_name(target: LLVMTargetRef) -> Result<String, Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The target is a borrowed registry entry; LLVM returns its borrowed name.
  let name = unsafe { LLVMGetTargetName(target) };
  copy_c_string(name)
}

/// Copies the LLVM target description for a live target handle.
internal func raw_target_description(
  target: LLVMTargetRef,
) -> Result<String, Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The target is a borrowed registry entry; LLVM returns its borrowed
  // description.
  let description = unsafe { LLVMGetTargetDescription(target) };
  copy_c_string(description)
}

/// Reports whether a live target has a JIT implementation.
internal func raw_target_has_jit(target: LLVMTargetRef) -> Result<bool, Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The target is a live registry entry; any non-zero status means true.
  let flag = unsafe { LLVMTargetHasJIT(target) };
  Result::Ok(flag != 0)
}

/// Reports whether a live target has a target machine implementation.
internal func raw_target_has_target_machine(
  target: LLVMTargetRef,
) -> Result<bool, Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The target is a live registry entry; any non-zero status means true.
  let flag = unsafe { LLVMTargetHasTargetMachine(target) };
  Result::Ok(flag != 0)
}

/// Reports whether a live target has an assembly backend.
internal func raw_target_has_asm_backend(
  target: LLVMTargetRef,
) -> Result<bool, Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The target is a live registry entry; any non-zero status means true.
  let flag = unsafe { LLVMTargetHasAsmBackend(target) };
  Result::Ok(flag != 0)
}

/// Returns LLVM's default target triple for the host.
///
/// LLVM returns an owned message that `take_llvm_message` copies and disposes
/// on every path.
internal func raw_default_target_triple() -> Result<String, Error> {
  let message = unsafe { LLVMGetDefaultTargetTriple() };
  take_llvm_message(message)
}

/// Normalizes `triple` with LLVM's triple normalizer.
///
/// An interior zero byte returns `NulInString` before LLVM. LLVM returns an
/// owned message that `take_llvm_message` copies and disposes on every path;
/// an empty input is normalized by LLVM to `unknown`.
internal func raw_normalize_target_triple(
  triple: *str,
) -> Result<String, Error> {
  let c_triple = match to_c_string(triple) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The triple buffer is NUL-terminated and stays alive for the call; LLVM
  // returns an owned message.
  let message = unsafe { LLVMNormalizeTargetTriple(c_triple.as_c_char_ptr()) };
  take_llvm_message(message)
}

/// Returns the host CPU name reported by LLVM.
///
/// LLVM returns an owned message that `take_llvm_message` copies and disposes
/// on every path.
internal func raw_host_cpu_name() -> Result<String, Error> {
  let message = unsafe { LLVMGetHostCPUName() };
  take_llvm_message(message)
}

/// Returns the host CPU feature string reported by LLVM.
///
/// LLVM returns an owned message that `take_llvm_message` copies and disposes
/// on every path.
internal func raw_host_cpu_features() -> Result<String, Error> {
  let message = unsafe { LLVMGetHostCPUFeatures() };
  take_llvm_message(message)
}
