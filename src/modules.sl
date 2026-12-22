//! LLVM modules owned by a [`Context`].
//!
//! [`Module`] owns one LLVM module and disposes it exactly once on drop. Its
//! region borrows the context that created it, so dropping or mutably borrowing
//! the context while a module is live is a compile error. Module metadata
//! (identifier, source filename, target triple, and data layout) is copied into
//! owned Seal `String` values on read and validated before reaching LLVM on
//! write. The module also verifies its IR and prints textual LLVM IR, both as
//! fallible Seal operations that dispose LLVM-owned message memory.

module modules;

use context::Context;
use error::Error;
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
    let raw = match ffi::raw_create_module(context.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Module {
      raw: raw,
      owner: context,
    })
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
    if (*self).raw.is_null() {
      return;
    }
    ffi::raw_dispose_module((*self).raw);
    (*self).raw = 0usize as ffi::LLVMModuleRef;
  }
}
