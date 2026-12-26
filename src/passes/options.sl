//! Owned New Pass Manager options for the public `passes` module.

module passes;

use error::Error;
use error::ErrorKind;
use std::ffi::CString;
use std::result::Result;

/// An owned set of options attached to a New Pass Manager run.
///
/// The options own their LLVM allocation and dispose it exactly once when
/// dropped. Every setter validates its input before calling LLVM. The
/// alias-analysis pipeline string is copied into a Seal-owned `CString` stored
/// in this object, because LLVM retains the pointer without copying it until
/// the options are disposed.
public struct PassBuilderOptions {
  raw: ffi::LLVMPassBuilderOptionsRef,
  verify_each: bool,
  aa_pipeline: Option<CString>,
}

impl PassBuilderOptions {
  /// Returns the private LLVM pass-builder options handle.
  internal func raw_handle(
    self: *PassBuilderOptions,
  ) -> ffi::LLVMPassBuilderOptionsRef {
    (*self).raw
  }

  /// Reports whether `set_verify_each(true)` requested post-run verification.
  internal func verification_enabled(self: *PassBuilderOptions) -> bool {
    (*self).verify_each
  }

  /// Creates default pass-builder options.
  ///
  /// A null LLVM allocation returns `ErrorKind::AllocationFailed`.
  public func new() -> Result<PassBuilderOptions, Error> {
    let raw = match ffi::raw_create_pass_builder_options() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(PassBuilderOptions {
      raw: raw,
      verify_each: false,
      aa_pipeline: Option::None,
    })
  }

  /// Enables or disables verifier passes and post-run module verification.
  ///
  /// When enabled, LLVM adds the VerifierPass to the pipeline, and the sllvm
  /// runner also verifies the whole module after the pipeline succeeds.
  /// Modules and functions are always verified before any pass runs.
  public func set_verify_each(
    self: *mut PassBuilderOptions,
    verify_each: bool,
  ) -> Result<(), Error> {
    match ffi::raw_pass_builder_options_set_verify_each(
      (*self).raw,
      verify_each,
    ) {
      Result::Ok(_) => {
        (*self).verify_each = verify_each;
        Result::Ok(())
      }
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Enables or disables debug logging for the pass run.
  public func set_debug_logging(
    self: *mut PassBuilderOptions,
    debug_logging: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_debug_logging(
      (*self).raw,
      debug_logging,
    )
  }

  /// Sets a custom alias-analysis pipeline string.
  ///
  /// The string is copied into an owned buffer stored in this options object
  /// and remains valid until the options are dropped or this setter is called
  /// again. An empty string returns `ErrorKind::InvalidArgument` with
  /// `AA pipeline must not be empty`; an interior zero byte returns
  /// `ErrorKind::NulInString` with its byte position. The previous pipeline
  /// stays installed when validation fails.
  public func set_aa_pipeline(
    self: *mut PassBuilderOptions,
    pipeline: *str,
  ) -> Result<(), Error> {
    if pipeline.is_empty() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "AA pipeline must not be empty",
      ));
    }
    let owned = match ffi::to_c_string(pipeline) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    // LLVM stores this pointer without copying it; `owned` is moved into the
    // options immediately after the setter succeeds.
    match ffi::raw_pass_builder_options_set_aa_pipeline(
      (*self).raw,
      owned.as_c_char_ptr(),
    ) {
      Result::Ok(_) => {
        (*self).aa_pipeline = Option::Some(owned);
        Result::Ok(())
      }
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Enables or disables loop interleaving in the pipeline.
  public func set_loop_interleaving(
    self: *mut PassBuilderOptions,
    loop_interleaving: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_loop_interleaving(
      (*self).raw,
      loop_interleaving,
    )
  }

  /// Enables or disables loop vectorization in the pipeline.
  public func set_loop_vectorization(
    self: *mut PassBuilderOptions,
    loop_vectorization: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_loop_vectorization(
      (*self).raw,
      loop_vectorization,
    )
  }

  /// Enables or disables superword-level parallelism vectorization.
  public func set_slp_vectorization(
    self: *mut PassBuilderOptions,
    slp_vectorization: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_slp_vectorization(
      (*self).raw,
      slp_vectorization,
    )
  }

  /// Enables or disables loop unrolling in the pipeline.
  public func set_loop_unrolling(
    self: *mut PassBuilderOptions,
    loop_unrolling: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_loop_unrolling(
      (*self).raw,
      loop_unrolling,
    )
  }

  /// Enables or disables forgetting all SCEV state during loop unrolling.
  public func set_forget_all_scev_in_loop_unroll(
    self: *mut PassBuilderOptions,
    forget_all_scev: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_forget_all_scev_in_loop_unroll(
      (*self).raw,
      forget_all_scev,
    )
  }

  /// Sets the LICM MSSA optimization cap.
  public func set_licm_mssa_opt_cap(
    self: *mut PassBuilderOptions,
    cap: u32,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_licm_mssa_opt_cap((*self).raw, cap)
  }

  /// Sets the LICM MSSA no-accumulation-for-promotion cap.
  public func set_licm_mssa_no_acc_for_promotion_cap(
    self: *mut PassBuilderOptions,
    cap: u32,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_licm_mssa_no_acc_for_promotion_cap(
      (*self).raw,
      cap,
    )
  }

  /// Enables or disables call-graph profile processing.
  public func set_call_graph_profile(
    self: *mut PassBuilderOptions,
    call_graph_profile: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_call_graph_profile(
      (*self).raw,
      call_graph_profile,
    )
  }

  /// Enables or disables function merging.
  public func set_merge_functions(
    self: *mut PassBuilderOptions,
    merge_functions: bool,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_merge_functions(
      (*self).raw,
      merge_functions,
    )
  }

  /// Sets the inliner threshold.
  ///
  /// The threshold must fit in a 32-bit signed integer. Values outside
  /// `-2147483648` through `2147483647` return `ErrorKind::InvalidArgument`
  /// with `inliner threshold must fit in a 32-bit signed integer` before LLVM.
  public func set_inliner_threshold(
    self: *mut PassBuilderOptions,
    threshold: i64,
  ) -> Result<(), Error> {
    ffi::raw_pass_builder_options_set_inliner_threshold(
      (*self).raw,
      threshold,
    )
  }
}

impl Drop for PassBuilderOptions {
  func drop(self: *mut PassBuilderOptions) {
    if !(*self).raw.is_null() {
      ffi::raw_dispose_pass_builder_options((*self).raw);
      (*self).raw = 0usize as ffi::LLVMPassBuilderOptionsRef;
    }
  }
}
