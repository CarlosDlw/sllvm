//! Internal LLVM New Pass Manager wrappers.
//!
//! The wrapper exposes only `LLVMCreatePassBuilderOptions`,
//! `LLVMPassBuilderOptionsSet*`, `LLVMDisposePassBuilderOptions`,
//! `LLVMRunPasses`, and `LLVMRunPassesOnFunction`. Every wrapper validates
//! null handles and raw numeric ranges before calling LLVM. Pipeline failures
//! consume the returned `LLVMErrorRef`, copy its message, and dispose the
//! message with `LLVMDisposeErrorMessage` on every path.
//!
//! The alias-analysis pipeline pointer passed to
//! `LLVMPassBuilderOptionsSetAAPipeline` is borrowed by LLVM for the lifetime
//! of the options object; the public wrapper keeps the owning `CString` alive.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

extern "c" {
  // llvm-c/Transforms/PassBuilder.h — New Pass Manager runners and options
  func LLVMRunPasses(
    module: LLVMModuleRef,
    passes: *raw c_char,
    target_machine: LLVMTargetMachineRef,
    options: LLVMPassBuilderOptionsRef,
  ) -> LLVMErrorRef;
  func LLVMRunPassesOnFunction(
    function: LLVMValueRef,
    passes: *raw c_char,
    target_machine: LLVMTargetMachineRef,
    options: LLVMPassBuilderOptionsRef,
  ) -> LLVMErrorRef;
  func LLVMCreatePassBuilderOptions() -> LLVMPassBuilderOptionsRef;
  func LLVMDisposePassBuilderOptions(
    options: LLVMPassBuilderOptionsRef,
  );
  func LLVMPassBuilderOptionsSetVerifyEach(
    options: LLVMPassBuilderOptionsRef,
    verify_each: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetDebugLogging(
    options: LLVMPassBuilderOptionsRef,
    debug_logging: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetAAPipeline(
    options: LLVMPassBuilderOptionsRef,
    pipeline: *raw c_char,
  );
  func LLVMPassBuilderOptionsSetLoopInterleaving(
    options: LLVMPassBuilderOptionsRef,
    loop_interleaving: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetLoopVectorization(
    options: LLVMPassBuilderOptionsRef,
    loop_vectorization: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetSLPVectorization(
    options: LLVMPassBuilderOptionsRef,
    slp_vectorization: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetLoopUnrolling(
    options: LLVMPassBuilderOptionsRef,
    loop_unrolling: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetForgetAllSCEVInLoopUnroll(
    options: LLVMPassBuilderOptionsRef,
    forget_all_scev: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetLicmMssaOptCap(
    options: LLVMPassBuilderOptionsRef,
    cap: c_uint,
  );
  func LLVMPassBuilderOptionsSetLicmMssaNoAccForPromotionCap(
    options: LLVMPassBuilderOptionsRef,
    cap: c_uint,
  );
  func LLVMPassBuilderOptionsSetCallGraphProfile(
    options: LLVMPassBuilderOptionsRef,
    call_graph_profile: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetMergeFunctions(
    options: LLVMPassBuilderOptionsRef,
    merge_functions: LLVMBool,
  );
  func LLVMPassBuilderOptionsSetInlinerThreshold(
    options: LLVMPassBuilderOptionsRef,
    threshold: c_int,
  );
}

/// Requires a live pass-builder options handle.
func require_pass_builder_options(
  options: LLVMPassBuilderOptionsRef,
) -> Result<(), Error> {
  if options.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(())
}

/// Converts a boolean to an LLVM C boolean flag.
func pass_builder_flag(value: bool) -> LLVMBool {
  if value {
    1
  } else {
    0
  }
}

/// Validates that an inliner threshold fits in the C `int` width.
func validate_inliner_threshold(threshold: i64) -> Result<(), Error> {
  if threshold < -2147483648i64 || threshold > 2147483647i64 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "inliner threshold must fit in a 32-bit signed integer",
    ));
  }
  Result::Ok(())
}

/// Consumes an LLVM error reference as a `PassPipelineFailed` error.
///
/// `LLVMGetErrorMessage` consumes the error reference. The returned message is
/// copied into Seal-owned memory and disposed with `LLVMDisposeErrorMessage`;
/// a missing or empty message synthesizes `pass pipeline failed`.
func pass_pipeline_error(reference: LLVMErrorRef) -> Error {
  if reference.is_null() {
    return Error::with_message(
      ErrorKind::PassPipelineFailed,
      "pass pipeline failed",
    );
  }
  // The reference is a failure value returned by LLVM and is consumed once.
  let message = unsafe { LLVMGetErrorMessage(reference) };
  if message.is_null() {
    return Error::with_message(
      ErrorKind::PassPipelineFailed,
      "pass pipeline failed",
    );
  }
  match take_llvm_error_message(message) {
    Result::Ok(text) => {
      if text.is_empty() {
        return Error::with_message(
          ErrorKind::PassPipelineFailed,
          "pass pipeline failed",
        );
      }
      Error::from_string(ErrorKind::PassPipelineFailed, text)
    }
    Result::Err(error) => error,
  }
}

/// Creates owned pass-builder options.
///
/// A null allocation result returns `ErrorKind::AllocationFailed`.
internal func raw_create_pass_builder_options(
) -> Result<LLVMPassBuilderOptionsRef, Error> {
  // The call has no preconditions and returns an owned options allocation.
  let options = unsafe { LLVMCreatePassBuilderOptions() };
  if options.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(options)
}

/// Disposes a live pass-builder options handle. Null is ignored defensively.
internal func raw_dispose_pass_builder_options(
  options: LLVMPassBuilderOptionsRef,
) {
  if !options.is_null() {
    // The handle is owned by the public wrapper and is disposed once.
    unsafe { LLVMDisposePassBuilderOptions(options); }
  }
}

/// Sets the verifier-each flag on live options.
internal func raw_pass_builder_options_set_verify_each(
  options: LLVMPassBuilderOptionsRef,
  verify_each: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetVerifyEach(options, pass_builder_flag(verify_each));
  }
  Result::Ok(())
}

/// Sets the debug-logging flag on live options.
internal func raw_pass_builder_options_set_debug_logging(
  options: LLVMPassBuilderOptionsRef,
  debug_logging: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetDebugLogging(
      options,
      pass_builder_flag(debug_logging),
    );
  }
  Result::Ok(())
}

/// Sets a borrowed alias-analysis pipeline pointer on live options.
///
/// `pipeline` must be a readable NUL-terminated C string that stays alive for
/// the entire lifetime of `options`; LLVM stores the pointer without copying.
internal func raw_pass_builder_options_set_aa_pipeline(
  options: LLVMPassBuilderOptionsRef,
  pipeline: *raw c_char,
) -> Result<(), Error> {
  if options.is_null() || pipeline.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The options handle is live and the borrowed pipeline outlives it.
  unsafe { LLVMPassBuilderOptionsSetAAPipeline(options, pipeline); }
  Result::Ok(())
}

/// Sets the loop-interleaving flag on live options.
internal func raw_pass_builder_options_set_loop_interleaving(
  options: LLVMPassBuilderOptionsRef,
  loop_interleaving: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetLoopInterleaving(
      options,
      pass_builder_flag(loop_interleaving),
    );
  }
  Result::Ok(())
}

/// Sets the loop-vectorization flag on live options.
internal func raw_pass_builder_options_set_loop_vectorization(
  options: LLVMPassBuilderOptionsRef,
  loop_vectorization: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetLoopVectorization(
      options,
      pass_builder_flag(loop_vectorization),
    );
  }
  Result::Ok(())
}

/// Sets the SLP-vectorization flag on live options.
internal func raw_pass_builder_options_set_slp_vectorization(
  options: LLVMPassBuilderOptionsRef,
  slp_vectorization: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetSLPVectorization(
      options,
      pass_builder_flag(slp_vectorization),
    );
  }
  Result::Ok(())
}

/// Sets the loop-unrolling flag on live options.
internal func raw_pass_builder_options_set_loop_unrolling(
  options: LLVMPassBuilderOptionsRef,
  loop_unrolling: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetLoopUnrolling(
      options,
      pass_builder_flag(loop_unrolling),
    );
  }
  Result::Ok(())
}

/// Sets the forget-all-SCEV-in-loop-unroll flag on live options.
internal func raw_pass_builder_options_set_forget_all_scev_in_loop_unroll(
  options: LLVMPassBuilderOptionsRef,
  forget_all_scev: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetForgetAllSCEVInLoopUnroll(
      options,
      pass_builder_flag(forget_all_scev),
    );
  }
  Result::Ok(())
}

/// Sets the LICM MSSA optimization cap on live options.
internal func raw_pass_builder_options_set_licm_mssa_opt_cap(
  options: LLVMPassBuilderOptionsRef,
  cap: u32,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the cap fits in C `unsigned`.
  unsafe {
    LLVMPassBuilderOptionsSetLicmMssaOptCap(options, cap as c_uint);
  }
  Result::Ok(())
}

/// Sets the LICM no-accumulation-for-promotion cap on live options.
internal func raw_pass_builder_options_set_licm_mssa_no_acc_for_promotion_cap(
  options: LLVMPassBuilderOptionsRef,
  cap: u32,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the cap fits in C `unsigned`.
  unsafe {
    LLVMPassBuilderOptionsSetLicmMssaNoAccForPromotionCap(
      options,
      cap as c_uint,
    );
  }
  Result::Ok(())
}

/// Sets the call-graph-profile flag on live options.
internal func raw_pass_builder_options_set_call_graph_profile(
  options: LLVMPassBuilderOptionsRef,
  call_graph_profile: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetCallGraphProfile(
      options,
      pass_builder_flag(call_graph_profile),
    );
  }
  Result::Ok(())
}

/// Sets the merge-functions flag on live options.
internal func raw_pass_builder_options_set_merge_functions(
  options: LLVMPassBuilderOptionsRef,
  merge_functions: bool,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe {
    LLVMPassBuilderOptionsSetMergeFunctions(
      options,
      pass_builder_flag(merge_functions),
    );
  }
  Result::Ok(())
}

/// Sets the inliner threshold on live options.
///
/// Values outside the 32-bit signed range return `ErrorKind::InvalidArgument`
/// with `inliner threshold must fit in a 32-bit signed integer` before LLVM.
internal func raw_pass_builder_options_set_inliner_threshold(
  options: LLVMPassBuilderOptionsRef,
  threshold: i64,
) -> Result<(), Error> {
  match require_pass_builder_options(options) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_inliner_threshold(threshold) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The options handle is live and the threshold fits in C `int`.
  unsafe {
    LLVMPassBuilderOptionsSetInlinerThreshold(options, threshold as c_int);
  }
  Result::Ok(())
}

/// Runs `pipeline` on a live module with live target-machine and options.
///
/// Null handles return `ErrorKind::NullHandle`. An interior zero byte in
/// `pipeline` returns `ErrorKind::NulInString`. LLVM pipeline failures consume
/// the returned error, copy its diagnostic, dispose it, and return
/// `ErrorKind::PassPipelineFailed` (or `pass pipeline failed` when LLVM gives
/// no message).
internal func raw_run_passes(
  module: LLVMModuleRef,
  pipeline: *str,
  target_machine: LLVMTargetMachineRef,
  options: LLVMPassBuilderOptionsRef,
) -> Result<(), Error> {
  if module.is_null() || target_machine.is_null() || options.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_pipeline = match to_c_string(pipeline) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The handles are live and the pipeline buffer stays alive for the call.
  let reference = unsafe {
    LLVMRunPasses(
      module,
      c_pipeline.as_c_char_ptr(),
      target_machine,
      options,
    )
  };
  if !reference.is_null() {
    return Result::Err(pass_pipeline_error(reference));
  }
  Result::Ok(())
}

/// Runs `pipeline` on a live function with live target-machine and options.
///
/// Null handles return `ErrorKind::NullHandle`. An interior zero byte in
/// `pipeline` returns `ErrorKind::NulInString`. LLVM pipeline failures consume
/// the returned error, copy its diagnostic, dispose it, and return
/// `ErrorKind::PassPipelineFailed` (or `pass pipeline failed` when LLVM gives
/// no message).
internal func raw_run_passes_on_function(
  function: LLVMValueRef,
  pipeline: *str,
  target_machine: LLVMTargetMachineRef,
  options: LLVMPassBuilderOptionsRef,
) -> Result<(), Error> {
  if function.is_null() || target_machine.is_null() || options.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_pipeline = match to_c_string(pipeline) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The handles are live and the pipeline buffer stays alive for the call.
  let reference = unsafe {
    LLVMRunPassesOnFunction(
      function,
      c_pipeline.as_c_char_ptr(),
      target_machine,
      options,
    )
  };
  if !reference.is_null() {
    return Result::Err(pass_pipeline_error(reference));
  }
  Result::Ok(())
}
