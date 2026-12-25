//! Internal LLVM module cloning and linking wrappers.
//!
//! Cloning duplicates a live module into a new owned handle in the same
//! context. Linking destroys the source module on every outcome, captures
//! LLVM's diagnostics in a private scoped sink, and restores the caller's
//! diagnostic handler and payload before returning.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Clones `module` into a new independent module in the same context.
///
/// A null source returns `NullHandle`. LLVM returning no clone returns
/// `AllocationFailed`.
internal func raw_clone_module(
  module: LLVMModuleRef,
) -> Result<LLVMModuleRef, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The source module is live; LLVM returns a newly owned copy or null when
  // allocation fails.
  let clone = unsafe { LLVMCloneModule(module) };
  if clone.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(clone)
}

/// Links `source` into `destination` and consumes `source`.
///
/// `source` ownership transfers to this function on every call, matching
/// `LLVMLinkModules2`. A null source returns `NullHandle`; a null destination
/// disposes the source and returns `NullHandle`. The source module belongs to
/// `destination`'s context when the public wrapper validates ownership first.
/// On link failure the error is `LinkFailed` with the captured LLVM diagnostic
/// when one is produced. The destination may be partially modified.
internal func raw_link_modules(
  destination: LLVMModuleRef,
  source: LLVMModuleRef,
) -> Result<(), Error> {
  if source.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if destination.is_null() {
    raw_dispose_module(source);
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The destination module is live; LLVM returns its owning context.
  let context = unsafe { LLVMGetModuleContext(destination) };
  if context.is_null() {
    raw_dispose_module(source);
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let source_context = unsafe { LLVMGetModuleContext(source) };
  if source_context.is_null() {
    raw_dispose_module(source);
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if context as usize != source_context as usize {
    raw_dispose_module(source);
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "source module belongs to a different LLVM context",
    ));
  }
  let mut capture = match DiagnosticCapture::start(context) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      raw_dispose_module(source);
      return Result::Err(error);
    }
  };
  // Both modules are live and share `context`; LLVM destroys `source` on both
  // success and failure, and sends link diagnostics to the private sink.
  let failed = unsafe { LLVMLinkModules2(destination, source) };
  let captured = capture.finish();
  if failed != 0 {
    match captured {
      Option::Some(text) => {
        return Result::Err(Error::from_string(ErrorKind::LinkFailed, text));
      }
      Option::None => {
        return Result::Err(Error::with_message(
          ErrorKind::LinkFailed,
          "failed to link module",
        ));
      }
    }
  }
  Result::Ok(())
}
