//! Owned typed options for creating a target machine.

module target_machine;

use enums::CodeGenOptimizationLevel;
use enums::CodeModel;
use enums::RelocationMode;
use error::Error;
use std::result::Result;

/// An owned set of options for creating a [`TargetMachine`].
///
/// The options own their LLVM allocation and dispose it exactly once when
/// dropped. Creation and setters return typed errors; string inputs reject
/// interior zero bytes, and empty CPU, features, and ABI values are forwarded
/// unchanged. Unknown enum variants are rejected before calling LLVM.
public struct TargetMachineOptions {
  raw: ffi::LLVMTargetMachineOptionsRef,
}

impl TargetMachineOptions {
  /// Creates empty target-machine options.
  ///
  /// A null LLVM allocation returns `ErrorKind::AllocationFailed`.
  public func new() -> Result<TargetMachineOptions, Error> {
    let raw = match ffi::raw_create_target_machine_options() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(TargetMachineOptions { raw: raw })
  }

  /// Returns the private LLVM options handle for internal operations.
  internal func raw_handle(
    self: *TargetMachineOptions,
  ) -> ffi::LLVMTargetMachineOptionsRef {
    (*self).raw
  }

  /// Sets the target CPU name.
  ///
  /// The empty string is forwarded unchanged. An interior zero byte returns
  /// `ErrorKind::NulInString`.
  public func set_cpu(
    self: *mut TargetMachineOptions,
    cpu: *str,
  ) -> Result<(), Error> {
    ffi::raw_target_machine_options_set_cpu((*self).raw, cpu)
  }

  /// Sets the comma-separated target feature string.
  ///
  /// The empty string is forwarded unchanged. An interior zero byte returns
  /// `ErrorKind::NulInString`.
  public func set_features(
    self: *mut TargetMachineOptions,
    features: *str,
  ) -> Result<(), Error> {
    ffi::raw_target_machine_options_set_features((*self).raw, features)
  }

  /// Sets the target ABI name.
  ///
  /// The empty string is forwarded unchanged. An interior zero byte returns
  /// `ErrorKind::NulInString`.
  public func set_abi(
    self: *mut TargetMachineOptions,
    abi: *str,
  ) -> Result<(), Error> {
    ffi::raw_target_machine_options_set_abi((*self).raw, abi)
  }

  /// Sets the codegen optimization level.
  ///
  /// An `Unknown` variant returns `ErrorKind::InvalidArgument` with
  /// `codegen optimization level code is not supported` before LLVM.
  public func set_optimization_level(
    self: *mut TargetMachineOptions,
    level: CodeGenOptimizationLevel,
  ) -> Result<(), Error> {
    let code = match level.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_target_machine_options_set_optimization_level(
      (*self).raw,
      code,
    )
  }

  /// Sets the relocation mode.
  ///
  /// An `Unknown` variant returns `ErrorKind::InvalidArgument` with
  /// `relocation mode code is not supported` before LLVM.
  public func set_relocation_mode(
    self: *mut TargetMachineOptions,
    mode: RelocationMode,
  ) -> Result<(), Error> {
    let code = match mode.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_target_machine_options_set_relocation_mode((*self).raw, code)
  }

  /// Sets the code model.
  ///
  /// An `Unknown` variant returns `ErrorKind::InvalidArgument` with
  /// `code model code is not supported` before LLVM.
  public func set_code_model(
    self: *mut TargetMachineOptions,
    model: CodeModel,
  ) -> Result<(), Error> {
    let code = match model.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_target_machine_options_set_code_model((*self).raw, code)
  }
}

impl Drop for TargetMachineOptions {
  func drop(self: *mut TargetMachineOptions) {
    if !(*self).raw.is_null() {
      ffi::raw_dispose_target_machine_options((*self).raw);
      (*self).raw = 0usize as ffi::LLVMTargetMachineOptionsRef;
    }
  }
}
