//! Owned target machines: creation, getters, module configuration, data
//! layout, and codegen toggles.
//!
//! A [`TargetMachine`] is independent of every LLVM context and module and
//! disposes its LLVM allocation exactly once. `configure_module` writes the
//! machine's target triple and data layout into a module and restores the
//! previous triple if the layout write fails. Codegen toggles are process-local
//! settings on the machine; boolean toggles are infallible, while the global
//! instruction-selection abort mode rejects unknown enum variants.

module target_machine;

use enums::GlobalISelAbortMode;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use targets::Target;
use targets::TargetData;

/// An owned LLVM target machine.
///
/// The machine is independent of every context and module and disposes its
/// LLVM allocation exactly once when dropped.
public struct TargetMachine {
  raw: ffi::LLVMTargetMachineRef,
}

/// Validates that the resolved target reports target-machine support.
internal func require_target_machine_support(
  has_support: bool,
  triple: *str,
) -> Result<(), Error> {
  if !has_support {
    let message = format!(
      "target for triple '{}' has no target machine support",
      triple,
    );
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(())
}

impl TargetMachine {
  /// Returns the private LLVM target-machine handle for internal operations.
  internal func raw_handle(
    self: *TargetMachine,
  ) -> ffi::LLVMTargetMachineRef {
    (*self).raw
  }

  /// Creates a target machine for `target` and `triple` with `options`.
  ///
  /// The runtime LLVM version is checked and all backends are initialized
  /// first. An empty triple returns `ErrorKind::InvalidArgument` with
  /// `target triple must not be empty`; an interior zero byte returns
  /// `ErrorKind::NulInString`. An unknown triple returns `InvalidArgument`
  /// with LLVM's diagnostic. A triple that resolves to a different registry
  /// target returns `InvalidArgument` with
  /// `target does not support triple '<triple>'`. A target without
  /// target-machine support returns `InvalidArgument` with
  /// `target for triple '<triple>' has no target machine support`. A null
  /// machine allocation returns `InvalidArgument` with
  /// `failed to create target machine for triple '<triple>'`.
  public func new(
    target: Target,
    triple: *str,
    options: *TargetMachineOptions,
  ) -> Result<TargetMachine, Error> {
    match targets::ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if triple.is_empty() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "target triple must not be empty",
      ));
    }
    let resolved = match Target::from_triple(triple) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !resolved.is_same(target) {
      let message = format!(
        "target does not support triple '{}'",
        triple,
      );
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    let has_target_machine = match target.has_target_machine() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match require_target_machine_support(has_target_machine, triple) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_create_target_machine(
      target.raw_handle(),
      triple,
      options.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(TargetMachine { raw: raw })
  }

  /// Returns the registry target used by this machine.
  public func target(self: *TargetMachine) -> Result<Target, Error> {
    let raw = match ffi::raw_target_machine_target((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Target::from_raw(raw)
  }

  /// Returns an owned copy of the machine's normalized target triple.
  public func triple(self: *TargetMachine) -> Result<String, Error> {
    ffi::raw_target_machine_triple((*self).raw)
  }

  /// Returns an owned copy of the machine's CPU name.
  ///
  /// The empty string is returned as LLVM reports it.
  public func cpu(self: *TargetMachine) -> Result<String, Error> {
    ffi::raw_target_machine_cpu((*self).raw)
  }

  /// Returns an owned copy of the machine's feature string.
  ///
  /// The empty string is returned as LLVM reports it.
  public func features(self: *TargetMachine) -> Result<String, Error> {
    ffi::raw_target_machine_features((*self).raw)
  }

  /// Returns an owned data layout derived from this machine.
  ///
  /// The returned [`TargetData`] owns its layout independently of the machine
  /// and disposes it exactly once. A null layout allocation returns
  /// `ErrorKind::AllocationFailed`.
  public func data_layout(self: *TargetMachine) -> Result<TargetData, Error> {
    let raw = match ffi::raw_target_machine_data_layout((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    TargetData::from_raw(raw)
  }

  /// Sets the target triple and data layout of `module`.
  ///
  /// The machine triple is applied first, then its canonical data-layout
  /// string. If applying the layout fails, the previous module triple is
  /// restored and the layout error is returned; if restoration also fails,
  /// the restoration error is returned. On success the module has the
  /// machine's triple and layout and can be verified or emitted with it.
  public func configure_module<'ctx>(
    self: *TargetMachine,
    module: *mut Module<'ctx>,
  ) -> Result<(), Error> {
    let triple = match self.triple() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let layout = match self.data_layout() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let layout_text = match layout.layout_string() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let previous_triple = match module.target_triple() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match module.set_target_triple(triple.as_str()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match module.set_data_layout(layout_text.as_str()) {
      Result::Ok(_) => Result::Ok(()),
      Result::Err(error) => {
        match module.set_target_triple(previous_triple.as_str()) {
          Result::Ok(_) => Result::Err(error),
          Result::Err(restore_error) => Result::Err(restore_error),
        }
      }
    }
  }

  /// Enables or disables assembly verbosity.
  ///
  /// This toggle cannot fail.
  public func set_asm_verbosity(
    self: *mut TargetMachine,
    verbose: bool,
  ) {
    ffi::raw_set_target_machine_asm_verbosity((*self).raw, verbose);
  }

  /// Enables or disables fast instruction selection.
  ///
  /// This toggle cannot fail.
  public func set_fast_isel(self: *mut TargetMachine, enable: bool) {
    ffi::raw_set_target_machine_fast_isel((*self).raw, enable);
  }

  /// Enables or disables global instruction selection.
  ///
  /// This toggle cannot fail.
  public func set_global_isel(self: *mut TargetMachine, enable: bool) {
    ffi::raw_set_target_machine_global_isel((*self).raw, enable);
  }

  /// Sets the global instruction-selection abort mode.
  ///
  /// An `Unknown` variant returns `ErrorKind::InvalidArgument` with
  /// `global ISel abort mode code is not supported` before LLVM.
  public func set_global_isel_abort(
    self: *mut TargetMachine,
    mode: GlobalISelAbortMode,
  ) -> Result<(), Error> {
    let code = match mode.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_set_target_machine_global_isel_abort((*self).raw, code)
  }

  /// Enables or disables the machine outliner.
  ///
  /// This toggle cannot fail.
  public func set_machine_outliner(
    self: *mut TargetMachine,
    enable: bool,
  ) {
    ffi::raw_set_target_machine_machine_outliner((*self).raw, enable);
  }
}

impl TargetMachine {
  /// Transfers ownership of the raw target machine to a JIT builder.
  ///
  /// The returned handle is null after a previous transfer or on an already
  /// empty machine; the caller must consume it exactly once.
  internal func take_raw(
    self: *mut TargetMachine,
  ) -> ffi::LLVMTargetMachineRef {
    let raw = (*self).raw;
    (*self).raw = 0usize as ffi::LLVMTargetMachineRef;
    raw
  }
}

impl Drop for TargetMachine {
  func drop(self: *mut TargetMachine) {
    if !(*self).raw.is_null() {
      ffi::raw_dispose_target_machine((*self).raw);
      (*self).raw = 0usize as ffi::LLVMTargetMachineRef;
    }
  }
}
