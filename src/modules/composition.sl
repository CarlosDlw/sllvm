//! Module cloning and linking operations.
//!
//! Cloning creates an independent module in the same context. Linking consumes
//! the source module because LLVM destroys it on every outcome, rejects modules
//! from another context, and invalidates every destination handle epoch.

module modules;

use error::Error;
use error::ErrorKind;
use std::result::Result;

impl<'ctx> Module<'ctx> {
  /// Returns an independent copy of this module in the same context.
  ///
  /// Cloning copies the IR, metadata, functions, globals, and inline assembly
  /// into a new LLVM module. The clone has fresh private epoch state and fresh
  /// handles; modifying the clone does not affect the original module and
  /// vice versa. An allocation failure returns
  /// `ErrorKind::AllocationFailed`.
  public func clone<'m>(self: *'m Module<'ctx>) -> Result<Module<'ctx>, Error> {
    let raw = match ffi::raw_clone_module(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Module::from_owned_raw((*self).owner, raw)
  }

  /// Links `source` into this module and consumes `source`.
  ///
  /// The source module is consumed by value because `LLVMLinkModules2`
  /// destroys it on success and failure. A source from a different LLVM
  /// context returns `ErrorKind::WrongOwner` with
  /// `source module belongs to a different LLVM context`; the destination is
  /// unchanged and the source is still consumed. A link error returns
  /// `ErrorKind::LinkFailed` with the captured LLVM diagnostic when one is
  /// available. Because linking can replace or remove destinations symbols,
  /// all destination global, block, and instruction handle epochs advance
  /// before this method returns, even on failure; callers must reload handles
  /// and verify the destination after a failed link. The caller's diagnostic
  /// handler, payload, and buffered diagnostics stay unchanged.
  public func link_from(
    self: *Module<'ctx>,
    source: Module<'ctx>,
  ) -> Result<(), Error> {
    if self.raw_context() as usize != source.raw_context() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "source module belongs to a different LLVM context",
      ));
    }
    let mut owned_source = source;
    let source_raw = owned_source.take_raw();
    let result = ffi::raw_link_modules(self.raw_handle(), source_raw);
    self.bump_global_epoch();
    self.bump_block_epoch();
    self.bump_instruction_epoch();
    result
  }
}
