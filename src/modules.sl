//! LLVM modules owned by a [`Context`].
//!
//! [`Module`] owns one LLVM module and disposes it exactly once on drop. Its
//! region borrows the context that created it, so dropping or mutably borrowing
//! the context while a module is live is a compile error. Module metadata
//! (identifier, source filename, target triple, and data layout) is copied into
//! owned Seal `String` values on read and validated before reaching LLVM on
//! write. The module also verifies its IR, prints textual LLVM IR, parses IR
//! and bitcode, clones and links modules, and reads or edits module inline
//! assembly, all as fallible Seal operations that dispose LLVM-owned message
//! memory and keep caller diagnostics isolated.

module modules;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// An owning LLVM module associated with one context.
///
/// The module owns the LLVM entity and is disposed exactly once when dropped.
/// It borrows its context for the module lifetime; the context must outlive
/// every value and module derived from it.
public struct Module<'ctx> {
  raw: ffi::LLVMModuleRef,
  // Internal access lets borrowed Function/Parameter handles copy the context
  // owner directly without exposing an FFI handle or widening the API.
  internal owner: *'ctx Context,
  state: *raw mut ffi::RawModuleState,
}

impl<'ctx> Module<'ctx> {
  /// Returns the private LLVM module handle for internal module operations.
  internal func raw_handle(self: *Module<'ctx>) -> ffi::LLVMModuleRef {
    (*self).raw
  }

  /// Returns the private LLVM context handle for internal module operations.
  internal func raw_context(self: *Module<'ctx>) -> ffi::LLVMContextRef {
    (*self).owner.raw_handle()
  }

  /// Returns the context owner pointer for internal module-bound values.
  internal func raw_context_owner(self: *Module<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the private epoch state pointer for internal handle checks.
  internal func state_ptr(self: *Module<'ctx>) -> *raw mut ffi::RawModuleState {
    (*self).state
  }

  /// Returns the current global-value epoch of this module.
  internal func global_epoch(self: *Module<'ctx>) -> u64 {
    ffi::raw_state_global_epoch((*self).state)
  }

  /// Returns the current basic-block epoch of this module.
  internal func block_epoch(self: *Module<'ctx>) -> u64 {
    ffi::raw_state_block_epoch((*self).state)
  }

  /// Returns the current instruction epoch of this module.
  internal func instruction_epoch(self: *Module<'ctx>) -> u64 {
    ffi::raw_state_instruction_epoch((*self).state)
  }

  /// Advances the global-value epoch after a deletion.
  internal func bump_global_epoch(self: *Module<'ctx>) {
    ffi::raw_state_bump_global((*self).state)
  }

  /// Advances the basic-block epoch after a deletion.
  internal func bump_block_epoch(self: *Module<'ctx>) {
    ffi::raw_state_bump_block((*self).state)
  }

  /// Advances the instruction epoch after a deletion.
  internal func bump_instruction_epoch(self: *Module<'ctx>) {
    ffi::raw_state_bump_instruction((*self).state)
  }

  /// Advances every handle category epoch after a conservative invalidation.
  internal func bump_all_epochs(self: *Module<'ctx>) {
    ffi::raw_state_bump_all((*self).state)
  }

  /// Pins a basic block that owns a block-address constant.
  internal func pin_block(
    self: *Module<'ctx>,
    block: ffi::LLVMBasicBlockRef,
  ) -> Result<(), Error> {
    ffi::raw_state_pin_block((*self).state, block)
  }

  /// Reports whether a basic block has a block-address pin.
  internal func block_is_pinned(
    self: *Module<'ctx>,
    block: ffi::LLVMBasicBlockRef,
  ) -> bool {
    ffi::raw_state_block_is_pinned((*self).state, block)
  }

  /// Creates an empty module named `name` in `context`.
  ///
  /// LLVM initializes both the module identifier and the source filename to
  /// `name`. An interior zero byte in `name` returns `ErrorKind::NulInString`;
  /// an empty name is valid. Creation failure returns
  /// `ErrorKind::AllocationFailed`.
  public func new(
    context: *'ctx Context,
    name: *str,
  ) -> Result<Module<'ctx>, Error> {
    let state = match ffi::raw_state_new() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_create_module(context.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        ffi::raw_state_free(state);
        return Result::Err(error);
      }
    };
    Result::Ok(Module {
      raw: raw,
      owner: context,
      state: state,
    })
  }

  /// Adopts a newly owned raw module and allocates its private epoch state.
  ///
  /// A null raw handle returns `NullHandle`. If state allocation fails, the
  /// owned raw module is disposed before the error is returned.
  internal func from_owned_raw(
    context: *'ctx Context,
    raw: ffi::LLVMModuleRef,
  ) -> Result<Module<'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let state = match ffi::raw_state_new() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        ffi::raw_dispose_module(raw);
        return Result::Err(error);
      }
    };
    Result::Ok(Module {
      raw: raw,
      owner: context,
      state: state,
    })
  }

  /// Releases ownership of the raw module and its private state.
  ///
  /// Used when another LLVM operation consumes the module handle, such as
  /// module linking. The caller receives the live handle and owns its disposal.
  internal func take_raw(self: *mut Module<'ctx>) -> ffi::LLVMModuleRef {
    let raw = (*self).raw;
    (*self).raw = 0usize as ffi::LLVMModuleRef;
    if !(*self).state.is_null() {
      ffi::raw_state_free((*self).state);
      (*self).state = 0usize as *raw mut ffi::RawModuleState;
    }
    raw
  }

  /// Returns the context that owns this module.
  public func context(self: *Module<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns a copy of the module identifier.
  public func identifier(self: *Module<'ctx>) -> Result<String, Error> {
    ffi::raw_get_module_identifier((*self).raw)
  }

  /// Replaces the module identifier with `identifier`.
  ///
  /// An interior zero byte returns `ErrorKind::NulInString` before LLVM is
  /// called; an empty string clears the identifier.
  public func set_identifier(
    self: *mut Module<'ctx>,
    identifier: *str,
  ) -> Result<(), Error> {
    ffi::raw_set_module_identifier((*self).raw, identifier)
  }

  /// Returns a copy of the source filename.
  ///
  /// LLVM initializes it to the module name on creation; setting it to an
  /// empty string clears it.
  public func source_filename(self: *Module<'ctx>) -> Result<String, Error> {
    ffi::raw_get_source_filename((*self).raw)
  }

  /// Replaces the source filename with `source_filename`.
  ///
  /// An interior zero byte returns `ErrorKind::NulInString` before LLVM is
  /// called; an empty string clears the filename.
  public func set_source_filename(
    self: *mut Module<'ctx>,
    source_filename: *str,
  ) -> Result<(), Error> {
    ffi::raw_set_source_filename((*self).raw, source_filename)
  }

  /// Returns a copy of the target triple, or an empty string when none was
  /// set.
  public func target_triple(self: *Module<'ctx>) -> Result<String, Error> {
    ffi::raw_get_target((*self).raw)
  }

  /// Replaces the target triple with `triple`.
  ///
  /// An interior zero byte returns `ErrorKind::NulInString` before LLVM is
  /// called; an empty string clears the triple. Triple validation happens when
  /// a target machine is created, not here.
  public func set_target_triple(
    self: *mut Module<'ctx>,
    triple: *str,
  ) -> Result<(), Error> {
    ffi::raw_set_target((*self).raw, triple)
  }

  /// Returns a copy of the data layout string, or an empty string when none
  /// was set.
  public func data_layout(self: *Module<'ctx>) -> Result<String, Error> {
    ffi::raw_get_data_layout((*self).raw)
  }

  /// Replaces the data layout with `layout`.
  ///
  /// LLVM's C setter aborts on malformed layouts, so sllvm validates `layout`
  /// through LLVM's IR parser in an isolated temporary context first. An
  /// interior zero byte returns `ErrorKind::NulInString`. Non-printable ASCII,
  /// quotes, and backslashes return `ErrorKind::InvalidArgument` with
  /// `data layout must contain printable ASCII characters without quotes or backslashes`.
  /// Other malformed layouts return `ErrorKind::InvalidArgument` with LLVM's
  /// parser message. An empty string clears the layout; the previous layout
  /// stays unchanged on error.
  public func set_data_layout(
    self: *mut Module<'ctx>,
    layout: *str,
  ) -> Result<(), Error> {
    ffi::raw_set_data_layout((*self).raw, layout)
  }

  /// Verifies the module IR with LLVM's verifier.
  ///
  /// Returns `ErrorKind::VerifyFailed` when the module is invalid. The error
  /// carries a copy of LLVM's verification message when LLVM provides one.
  /// Verification does not modify the module or consume its handles.
  public func verify(self: *Module<'ctx>) -> Result<(), Error> {
    ffi::raw_verify_module((*self).raw)
  }

  /// Returns the textual LLVM IR for this module as an owned `String`.
  ///
  /// The LLVM-allocated message is copied and disposed on every path by the
  /// FFI layer.
  public func print_to_string(self: *Module<'ctx>) -> Result<String, Error> {
    ffi::raw_print_module_to_string((*self).raw)
  }
}

impl<'ctx> Drop for Module<'ctx> {
  func drop(self: *mut Module<'ctx>) {
    if !(*self).raw.is_null() {
      ffi::raw_dispose_module((*self).raw);
      (*self).raw = 0usize as ffi::LLVMModuleRef;
    }
    if !(*self).state.is_null() {
      ffi::raw_state_free((*self).state);
      (*self).state = 0usize as *raw mut ffi::RawModuleState;
    }
  }
}
