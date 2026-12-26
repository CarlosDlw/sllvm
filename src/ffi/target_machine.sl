//! Internal LLVM target-machine, typed-options, and target-dependent attribute
//! wrappers.
//!
//! LLVM 23.1 creates target machines only through the typed
//! `LLVMTargetMachineOptionsRef` API. Every wrapper validates null handles and
//! raw enum codes before calling LLVM, copies LLVM-owned messages before
//! return, and disposes owned handles exactly once.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

extern "c" {
  // llvm-c/TargetMachine.h — target machine options and lifecycle
  func LLVMCreateTargetMachineOptions() -> LLVMTargetMachineOptionsRef;
  func LLVMDisposeTargetMachineOptions(
    options: LLVMTargetMachineOptionsRef,
  );
  func LLVMTargetMachineOptionsSetCPU(
    options: LLVMTargetMachineOptionsRef,
    cpu: *raw c_char,
  );
  func LLVMTargetMachineOptionsSetFeatures(
    options: LLVMTargetMachineOptionsRef,
    features: *raw c_char,
  );
  func LLVMTargetMachineOptionsSetABI(
    options: LLVMTargetMachineOptionsRef,
    abi: *raw c_char,
  );
  func LLVMTargetMachineOptionsSetCodeGenOptLevel(
    options: LLVMTargetMachineOptionsRef,
    level: LLVMCodeGenOptLevel,
  );
  func LLVMTargetMachineOptionsSetRelocMode(
    options: LLVMTargetMachineOptionsRef,
    reloc: LLVMRelocMode,
  );
  func LLVMTargetMachineOptionsSetCodeModel(
    options: LLVMTargetMachineOptionsRef,
    code_model: LLVMCodeModel,
  );
  func LLVMCreateTargetMachineWithOptions(
    target: LLVMTargetRef,
    triple: *raw c_char,
    options: LLVMTargetMachineOptionsRef,
  ) -> LLVMTargetMachineRef;
  func LLVMDisposeTargetMachine(target_machine: LLVMTargetMachineRef);
  func LLVMGetTargetMachineTarget(
    target_machine: LLVMTargetMachineRef,
  ) -> LLVMTargetRef;
  func LLVMGetTargetMachineTriple(
    target_machine: LLVMTargetMachineRef,
  ) -> *raw mut c_char;
  func LLVMGetTargetMachineCPU(
    target_machine: LLVMTargetMachineRef,
  ) -> *raw mut c_char;
  func LLVMGetTargetMachineFeatureString(
    target_machine: LLVMTargetMachineRef,
  ) -> *raw mut c_char;
  func LLVMCreateTargetDataLayout(
    target_machine: LLVMTargetMachineRef,
  ) -> LLVMTargetDataRef;
  func LLVMSetTargetMachineAsmVerbosity(
    target_machine: LLVMTargetMachineRef,
    verbose_asm: LLVMBool,
  );
  func LLVMSetTargetMachineFastISel(
    target_machine: LLVMTargetMachineRef,
    enable: LLVMBool,
  );
  func LLVMSetTargetMachineGlobalISel(
    target_machine: LLVMTargetMachineRef,
    enable: LLVMBool,
  );
  func LLVMSetTargetMachineGlobalISelAbort(
    target_machine: LLVMTargetMachineRef,
    mode: LLVMGlobalISelAbortMode,
  );
  func LLVMSetTargetMachineMachineOutliner(
    target_machine: LLVMTargetMachineRef,
    enable: LLVMBool,
  );

  // llvm-c/Core.h — target-dependent function attributes
  func LLVMAddTargetDependentFunctionAttr(
    function: LLVMValueRef,
    name: *raw c_char,
    value: *raw c_char,
  );
}

/// Requires a live target-machine options handle.
func require_target_machine_options(
  options: LLVMTargetMachineOptionsRef,
) -> Result<(), Error> {
  if options.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(())
}

/// Requires a live target-machine handle.
func require_target_machine(
  target_machine: LLVMTargetMachineRef,
) -> Result<(), Error> {
  if target_machine.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(())
}

/// Validates a raw `LLVMCodeGenOptLevel` code.
func validate_codegen_optimization_level(code: u32) -> Result<(), Error> {
  if code > 3u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "codegen optimization level code is not supported",
    ));
  }
  Result::Ok(())
}

/// Validates a raw `LLVMRelocMode` code.
func validate_relocation_mode(code: u32) -> Result<(), Error> {
  if code > 6u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "relocation mode code is not supported",
    ));
  }
  Result::Ok(())
}

/// Validates a raw `LLVMCodeModel` code.
func validate_code_model(code: u32) -> Result<(), Error> {
  if code > 6u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "code model code is not supported",
    ));
  }
  Result::Ok(())
}

/// Validates a raw `LLVMGlobalISelAbortMode` code.
func validate_global_isel_abort_mode(code: u32) -> Result<(), Error> {
  if code > 2u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "global ISel abort mode code is not supported",
    ));
  }
  Result::Ok(())
}

/// Creates an owned target-machine options handle.
///
/// A null allocation result returns `ErrorKind::AllocationFailed`.
internal func raw_create_target_machine_options(
) -> Result<LLVMTargetMachineOptionsRef, Error> {
  // The call has no preconditions and returns an owned options allocation.
  let options = unsafe { LLVMCreateTargetMachineOptions() };
  if options.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(options)
}

/// Disposes a live options handle. A null handle is ignored defensively.
internal func raw_dispose_target_machine_options(
  options: LLVMTargetMachineOptionsRef,
) {
  if !options.is_null() {
    // The handle is owned by the public wrapper and is disposed once.
    unsafe { LLVMDisposeTargetMachineOptions(options); }
  }
}

/// Sets the CPU name on live target-machine options.
///
/// The empty string is forwarded unchanged. An interior zero byte returns
/// `ErrorKind::NulInString`.
internal func raw_target_machine_options_set_cpu(
  options: LLVMTargetMachineOptionsRef,
  cpu: *str,
) -> Result<(), Error> {
  match require_target_machine_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_cpu = match to_c_string(cpu) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The options handle is live and the CPU buffer stays alive for the call.
  unsafe { LLVMTargetMachineOptionsSetCPU(options, c_cpu.as_c_char_ptr()); }
  Result::Ok(())
}

/// Sets the feature string on live target-machine options.
///
/// The empty string is forwarded unchanged. An interior zero byte returns
/// `ErrorKind::NulInString`.
internal func raw_target_machine_options_set_features(
  options: LLVMTargetMachineOptionsRef,
  features: *str,
) -> Result<(), Error> {
  match require_target_machine_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_features = match to_c_string(features) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The options handle is live and the feature buffer stays alive for the call.
  unsafe {
    LLVMTargetMachineOptionsSetFeatures(
      options,
      c_features.as_c_char_ptr(),
    );
  }
  Result::Ok(())
}

/// Sets the ABI name on live target-machine options.
///
/// The empty string is forwarded unchanged. An interior zero byte returns
/// `ErrorKind::NulInString`.
internal func raw_target_machine_options_set_abi(
  options: LLVMTargetMachineOptionsRef,
  abi: *str,
) -> Result<(), Error> {
  match require_target_machine_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_abi = match to_c_string(abi) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The options handle is live and the ABI buffer stays alive for the call.
  unsafe { LLVMTargetMachineOptionsSetABI(options, c_abi.as_c_char_ptr()); }
  Result::Ok(())
}

/// Sets the codegen optimization level code on live options.
///
/// Codes above 3 return `ErrorKind::InvalidArgument` with
/// `codegen optimization level code is not supported` before LLVM.
internal func raw_target_machine_options_set_optimization_level(
  options: LLVMTargetMachineOptionsRef,
  code: u32,
) -> Result<(), Error> {
  match require_target_machine_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_codegen_optimization_level(code) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the code passed range validation.
  unsafe {
    LLVMTargetMachineOptionsSetCodeGenOptLevel(
      options,
      code as LLVMCodeGenOptLevel,
    );
  }
  Result::Ok(())
}

/// Sets the relocation mode code on live options.
///
/// Codes above 6 return `ErrorKind::InvalidArgument` with
/// `relocation mode code is not supported` before LLVM.
internal func raw_target_machine_options_set_relocation_mode(
  options: LLVMTargetMachineOptionsRef,
  code: u32,
) -> Result<(), Error> {
  match require_target_machine_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_relocation_mode(code) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the code passed range validation.
  unsafe {
    LLVMTargetMachineOptionsSetRelocMode(options, code as LLVMRelocMode);
  }
  Result::Ok(())
}

/// Sets the code model code on live options.
///
/// Codes above 6 return `ErrorKind::InvalidArgument` with
/// `code model code is not supported` before LLVM.
internal func raw_target_machine_options_set_code_model(
  options: LLVMTargetMachineOptionsRef,
  code: u32,
) -> Result<(), Error> {
  match require_target_machine_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_code_model(code) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the code passed range validation.
  unsafe {
    LLVMTargetMachineOptionsSetCodeModel(options, code as LLVMCodeModel);
  }
  Result::Ok(())
}

/// Maps the raw target-machine pointer to an owned machine or a typed error.
///
/// A null pointer returns `ErrorKind::InvalidArgument` with
/// `failed to create target machine for triple '<triple>'`.
func target_machine_creation_result(
  machine: LLVMTargetMachineRef,
  triple: *str,
) -> Result<LLVMTargetMachineRef, Error> {
  if machine.is_null() {
    let message = format!(
      "failed to create target machine for triple '{}'",
      triple,
    );
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(machine)
}

/// Creates an owned target machine for live `target` and `options`.
///
/// Null handles return `ErrorKind::NullHandle`; an interior zero byte in
/// `triple` returns `ErrorKind::NulInString`. When LLVM returns null, the
/// result is `ErrorKind::InvalidArgument` with
/// `failed to create target machine for triple '<triple>'`.
internal func raw_create_target_machine(
  target: LLVMTargetRef,
  triple: *str,
  options: LLVMTargetMachineOptionsRef,
) -> Result<LLVMTargetMachineRef, Error> {
  if target.is_null() || options.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_triple = match to_c_string(triple) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The target and options handles are live and the triple buffer stays alive
  // for the call. LLVM returns a new owned machine or null.
  let machine = unsafe {
    LLVMCreateTargetMachineWithOptions(
      target,
      c_triple.as_c_char_ptr(),
      options,
    )
  };
  target_machine_creation_result(machine, triple)
}

/// Disposes a live target machine. A null handle is ignored defensively.
internal func raw_dispose_target_machine(target_machine: LLVMTargetMachineRef) {
  if !target_machine.is_null() {
    // The handle is owned by the public wrapper and is disposed once.
    unsafe { LLVMDisposeTargetMachine(target_machine); }
  }
}

/// Returns the registry target of a live target machine.
internal func raw_target_machine_target(
  target_machine: LLVMTargetMachineRef,
) -> Result<LLVMTargetRef, Error> {
  match require_target_machine(target_machine) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The machine is live; LLVM returns its borrowed target registry entry.
  let target = unsafe { LLVMGetTargetMachineTarget(target_machine) };
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(target)
}

/// Copies the triple string of a live target machine.
internal func raw_target_machine_triple(
  target_machine: LLVMTargetMachineRef,
) -> Result<String, Error> {
  match require_target_machine(target_machine) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The machine is live; LLVM returns an owned message disposed on every path.
  let message = unsafe { LLVMGetTargetMachineTriple(target_machine) };
  take_llvm_message(message)
}

/// Copies the CPU string of a live target machine.
internal func raw_target_machine_cpu(
  target_machine: LLVMTargetMachineRef,
) -> Result<String, Error> {
  match require_target_machine(target_machine) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The machine is live; LLVM returns an owned message disposed on every path.
  let message = unsafe { LLVMGetTargetMachineCPU(target_machine) };
  take_llvm_message(message)
}

/// Copies the feature string of a live target machine.
internal func raw_target_machine_features(
  target_machine: LLVMTargetMachineRef,
) -> Result<String, Error> {
  match require_target_machine(target_machine) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The machine is live; LLVM returns an owned message disposed on every path.
  let message = unsafe {
    LLVMGetTargetMachineFeatureString(target_machine)
  };
  take_llvm_message(message)
}

/// Creates an owned target-data layout from a live target machine.
///
/// A null machine returns `ErrorKind::NullHandle`; a null layout allocation
/// returns `ErrorKind::AllocationFailed`.
internal func raw_target_machine_data_layout(
  target_machine: LLVMTargetMachineRef,
) -> Result<LLVMTargetDataRef, Error> {
  match require_target_machine(target_machine) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The machine is live; LLVM returns a new owned layout or null.
  let layout = unsafe { LLVMCreateTargetDataLayout(target_machine) };
  if layout.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(layout)
}

/// Sets assembly verbosity on a live target machine; null is a no-op.
internal func raw_set_target_machine_asm_verbosity(
  target_machine: LLVMTargetMachineRef,
  verbose: bool,
) {
  if target_machine.is_null() {
    return;
  }
  let flag: LLVMBool = if verbose { 1 } else { 0 };
  // The machine is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe { LLVMSetTargetMachineAsmVerbosity(target_machine, flag); }
}

/// Enables or disables fast instruction selection; null is a no-op.
internal func raw_set_target_machine_fast_isel(
  target_machine: LLVMTargetMachineRef,
  enable: bool,
) {
  if target_machine.is_null() {
    return;
  }
  let flag: LLVMBool = if enable { 1 } else { 0 };
  // The machine is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe { LLVMSetTargetMachineFastISel(target_machine, flag); }
}

/// Enables or disables global instruction selection; null is a no-op.
internal func raw_set_target_machine_global_isel(
  target_machine: LLVMTargetMachineRef,
  enable: bool,
) {
  if target_machine.is_null() {
    return;
  }
  let flag: LLVMBool = if enable { 1 } else { 0 };
  // The machine is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe { LLVMSetTargetMachineGlobalISel(target_machine, flag); }
}

/// Sets the global instruction-selection abort mode.
///
/// A null machine returns `ErrorKind::NullHandle`; codes above 2 return
/// `ErrorKind::InvalidArgument` with
/// `global ISel abort mode code is not supported` before LLVM.
internal func raw_set_target_machine_global_isel_abort(
  target_machine: LLVMTargetMachineRef,
  code: u32,
) -> Result<(), Error> {
  match require_target_machine(target_machine) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_global_isel_abort_mode(code) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The machine is live and the code passed range validation.
  unsafe {
    LLVMSetTargetMachineGlobalISelAbort(
      target_machine,
      code as LLVMGlobalISelAbortMode,
    );
  }
  Result::Ok(())
}

/// Enables or disables the machine outliner; null is a no-op.
internal func raw_set_target_machine_machine_outliner(
  target_machine: LLVMTargetMachineRef,
  enable: bool,
) {
  if target_machine.is_null() {
    return;
  }
  let flag: LLVMBool = if enable { 1 } else { 0 };
  // The machine is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe { LLVMSetTargetMachineMachineOutliner(target_machine, flag); }
}

/// Adds a target-dependent attribute to a live function.
///
/// A null or non-function handle returns `NullHandle` or `InvalidArgument`.
/// An empty name returns `InvalidArgument` with
/// `target-dependent attribute name must not be empty`; an interior zero byte
/// in the name or value returns `NulInString`. Empty values are forward
/// unchanged as boolean attributes.
internal func raw_add_target_dependent_function_attr(
  function: LLVMValueRef,
  name: *str,
  value: *str,
) -> Result<(), Error> {
  match require_function(function) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if name.is_empty() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "target-dependent attribute name must not be empty",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_value = match to_c_string(value) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The function is live and both C buffers stay alive for the call.
  unsafe {
    LLVMAddTargetDependentFunctionAttr(
      function,
      c_name.as_c_char_ptr(),
      c_value.as_c_char_ptr(),
    );
  }
  Result::Ok(())
}
