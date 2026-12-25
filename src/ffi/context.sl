//! Internal LLVM context wrappers and the diagnostic capture sink.
//!
//! The context handle is owned by the public `Context` wrapper and is disposed
//! exactly once on drop. Diagnostic messages are copied into a Seal-owned sink
//! from a C callback that must never panic across the C boundary.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::boxed::Box;
use std::mem::replace;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// One diagnostic message captured from the LLVM diagnostic handler.
internal struct CapturedDiagnostic {
  /// Raw numeric `LLVMDiagnosticSeverity` value reported by LLVM.
  internal severity: u32,
  /// Owned copy of the diagnostic description.
  internal message: String,
}

/// Owned buffer installed as the `void *` payload of the diagnostic handler.
internal struct DiagnosticSink {
  internal entries: Vec<CapturedDiagnostic>,
  /// Number of diagnostics dropped because buffering could not allocate.
  internal discarded: usize,
}

impl DiagnosticSink {
  /// Creates an empty sink without allocating an entry buffer yet.
  internal func new() -> DiagnosticSink {
    DiagnosticSink {
      entries: Vec::<CapturedDiagnostic>::new(),
      discarded: 0usize,
    }
  }

  /// Returns the number of buffered diagnostics.
  internal func count(self: *DiagnosticSink) -> usize {
    (*self).entries.len()
  }

  /// Removes and returns all buffered diagnostics in capture order.
  internal func take_all(self: *mut DiagnosticSink) -> Vec<CapturedDiagnostic> {
    let empty = Vec::<CapturedDiagnostic>::new();
    replace(&mut (*self).entries, empty)
  }

  /// Drops every buffered diagnostic.
  internal func clear(self: *mut DiagnosticSink) {
    (*self).entries.clear();
  }
}

/// Allocates a diagnostic sink on the heap so its address stays stable while
/// the context moves and while LLVM holds the callback payload pointer.
internal func create_diagnostic_sink() -> Result<Box<DiagnosticSink>, Error> {
  match Box::new(DiagnosticSink::new()) {
    Result::Ok(value) => Result::Ok(value),
    Result::Err(_) => Result::Err(Error::new(ErrorKind::AllocationFailed)),
  }
}

/// Creates an LLVM context or reports allocation failure.
internal func raw_create_context() -> Result<LLVMContextRef, Error> {
  // `LLVMContextCreate` takes no arguments and returns a newly owned context.
  let context = unsafe { LLVMContextCreate() };
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(context)
}

/// Maps a synchronization scope name to its context-local numeric id.
internal func raw_get_sync_scope_id(
  context: LLVMContextRef,
  name: *str,
) -> Result<u32, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context is live and the validated name buffer stays alive for the
  // call. LLVM registers the scope when it is new and returns its id.
  let id = unsafe {
    LLVMGetSyncScopeID(
      context,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  Result::Ok(id as u32)
}

/// Disposes a live context. A null handle is ignored defensively.
internal func raw_dispose_context(context: LLVMContextRef) {
  if !context.is_null() {
    // The handle is owned by the public wrapper and is disposed once.
    unsafe { LLVMContextDispose(context); }
  }
}

/// Sets whether the context discards value names.
internal func raw_set_discard_value_names(
  context: LLVMContextRef,
  discard: bool,
) {
  if context.is_null() {
    return;
  }
  let flag: LLVMBool = if discard { 1 } else { 0 };
  // The handle is live and the flag is a 0 or 1 `LLVMBool`.
  unsafe { LLVMContextSetDiscardValueNames(context, flag); }
}

/// Reports whether the context discards value names.
internal func raw_should_discard_value_names(context: LLVMContextRef) -> bool {
  if context.is_null() {
    return false;
  }
  // The handle is live; any non-zero `LLVMBool` means true.
  let flag = unsafe { LLVMContextShouldDiscardValueNames(context) };
  flag != 0
}

/// Installs the collector callback on a live context.
///
/// `sink` must point to a live `DiagnosticSink` that stays allocated until the
/// handler is cleared or the context is disposed.
internal func raw_install_diagnostic_sink(
  context: LLVMContextRef,
  sink: *raw mut DiagnosticSink,
) {
  if context.is_null() || sink.is_null() {
    return;
  }
  // The context is live, the callback has the exact C signature, and the sink
  // address remains stable for the lifetime of the installed handler.
  unsafe {
    let callback = diagnostic_trampoline
      as *raw extern "c" func(LLVMDiagnosticInfoRef, *raw mut c_void) -> ();
    LLVMContextSetDiagnosticHandler(
      context,
      callback,
      sink as *raw mut c_void,
    );
  }
}

/// Restores LLVM's default diagnostic handler on a live context.
internal func raw_clear_diagnostic_handler(context: LLVMContextRef) {
  if context.is_null() {
    return;
  }
  // The context is live and a null handler with a null payload is the
  // documented way to restore the default handler.
  unsafe {
    let no_handler = 0usize
      as *raw extern "c" func(LLVMDiagnosticInfoRef, *raw mut c_void) -> ();
    LLVMContextSetDiagnosticHandler(
      context,
      no_handler,
      0usize as *raw mut c_void,
    );
  }
}

/// Saves the callback currently installed on the context.
///
/// The returned callback is null when LLVM's default handler is active. The
/// caller must pair it with `raw_diagnostic_payload` and
/// `raw_restore_diagnostic_handler` to restore the exact previous state.
internal func raw_get_diagnostic_handler(
  context: LLVMContextRef,
) -> LLVMDiagnosticHandler {
  if context.is_null() {
    return unsafe { 0usize as LLVMDiagnosticHandler };
  }
  // The handle is live; LLVM returns the installed callback or null.
  unsafe { LLVMContextGetDiagnosticHandler(context) }
}

/// Replaces the context diagnostic handler and payload exactly as given.
///
/// Passing a null handler and a null payload restores LLVM's default handler.
internal func raw_restore_diagnostic_handler(
  context: LLVMContextRef,
  handler: LLVMDiagnosticHandler,
  payload: *raw mut c_void,
) {
  if context.is_null() {
    return;
  }
  // The context is live and the handler/payload pair is in the exact state
  // previously returned by LLVM for this context.
  unsafe { LLVMContextSetDiagnosticHandler(context, handler, payload); }
}

/// Reports whether the context currently has a non-null diagnostic handler.
internal func raw_has_diagnostic_handler(context: LLVMContextRef) -> bool {
  if context.is_null() {
    return false;
  }
  let handler = raw_get_diagnostic_handler(context);
  let address = handler as usize;
  address != 0usize
}

/// Returns the opaque payload pointer currently installed on the context.
internal func raw_diagnostic_payload(context: LLVMContextRef) -> *raw mut c_void {
  if context.is_null() {
    return 0usize as *raw mut c_void;
  }
  // The handle is live; LLVM returns the installed payload or null.
  unsafe { LLVMContextGetDiagnosticContext(context) }
}

/// Buffers one diagnostic in the sink, counting allocation failures instead
/// of panicking across the C callback boundary.
internal func push_captured_diagnostic(
  sink: *mut DiagnosticSink,
  severity: u32,
  message: String,
) {
  let entry = CapturedDiagnostic {
    severity: severity,
    message: message,
  };
  match (*sink).entries.try_push(entry) {
    Result::Ok(_) => {}
    Result::Err(_) => {
      // `try_push` dropped the entry on failure; record the loss explicitly.
      (*sink).discarded = (*sink).discarded.saturating_add(1usize);
    }
  }
}

/// C callback invoked by LLVM when the context emits a diagnostic.
///
/// The callback must not unwind or panic. Every operation here is total:
/// allocation failures increment the sink's discarded counter, and an invalid
/// UTF-8 diagnostic message is recorded as an explicit error description.
func diagnostic_trampoline(
  info: LLVMDiagnosticInfoRef,
  data: *raw mut c_void,
) {
  if data.is_null() || info.is_null() {
    return;
  }
  // The payload pointer was installed by `raw_install_diagnostic_sink` and
  // points to the Box-owned sink, which outlives every callback.
  let sink: *mut DiagnosticSink =
    unsafe { raw_view(data as *raw mut DiagnosticSink) };
  // Both calls borrow the diagnostic descriptor passed by LLVM.
  let severity = unsafe { LLVMGetDiagInfoSeverity(info) };
  let description = unsafe { LLVMGetDiagInfoDescription(info) };
  let code = severity as u32;
  match take_llvm_message(description) {
    Result::Ok(text) => {
      push_captured_diagnostic(sink, code, text);
    }
    Result::Err(error) => {
      // `take_llvm_message` already disposed the LLVM message. Preserve an
      // explicit description of the conversion failure when one exists.
      match error.message() {
        Option::Some(text) => {
          match String::from_str(text) {
            Result::Ok(copy) => {
              push_captured_diagnostic(sink, code, copy);
            }
            Result::Err(_) => {
              (*sink).discarded = (*sink).discarded.saturating_add(1usize);
            }
          }
        }
        Option::None => {
          (*sink).discarded = (*sink).discarded.saturating_add(1usize);
        }
      }
    }
  }
}

/// Joins every buffered diagnostic into one owned message.
///
/// Returns `Option::None` when no diagnostic was captured or when the joined
/// message cannot allocate. The sink is drained on every path.
internal func diagnostic_text_from_sink(
  sink: *mut DiagnosticSink,
) -> Option<String> {
  let entries = (*sink).take_all();
  if entries.len() == 0usize {
    return Option::None;
  }
  let mut output = match String::try_with_capacity(64usize) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Option::None;
    }
  };
  let mut iterator = entries.into_iter();
  let mut first = true;
  while iterator.has_next() {
    let entry = iterator.next();
    if !first {
      match output.try_push_str("\n") {
        Result::Ok(_) => {}
        Result::Err(_) => {
          return Option::None;
        }
      }
    }
    match output.try_push_str(entry.message.as_str()) {
      Result::Ok(_) => {}
      Result::Err(_) => {
        return Option::None;
      }
    }
    first = false;
  }
  Option::Some(output)
}

/// Scoped replacement of a context's diagnostic handler.
///
/// Construction saves the previous callback and payload, then installs a
/// private sink. `finish` restores the exact previous state and returns the
/// joined diagnostic text. `Drop` also restores the previous state if the
/// caller returns early before `finish`.
internal struct DiagnosticCapture {
  context: LLVMContextRef,
  previous_handler: LLVMDiagnosticHandler,
  previous_payload: *raw mut c_void,
  sink: Box<DiagnosticSink>,
  active: bool,
}

impl DiagnosticCapture {
  /// Starts diagnostic capture on `context`.
  internal func start(
    context: LLVMContextRef,
  ) -> Result<DiagnosticCapture, Error> {
    if context.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let mut sink = match create_diagnostic_sink() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let previous_handler = raw_get_diagnostic_handler(context);
    let previous_payload = raw_diagnostic_payload(context);
    let sink_pointer = sink.as_mut_ptr();
    raw_install_diagnostic_sink(context, sink_pointer);
    Result::Ok(DiagnosticCapture {
      context: context,
      previous_handler: previous_handler,
      previous_payload: previous_payload,
      sink: sink,
      active: true,
    })
  }

  /// Restores the previous handler and returns the captured diagnostic text.
  internal func finish(self: *mut DiagnosticCapture) -> Option<String> {
    if (*self).active {
      raw_restore_diagnostic_handler(
        (*self).context,
        (*self).previous_handler,
        (*self).previous_payload,
      );
      (*self).active = false;
    }
    // The Box owns the sink alive while `self` is borrowed; the raw pointer
    // is converted back to a safe borrow for this synchronous extraction.
    let raw_pointer = (*self).sink.as_mut_ptr();
    let sink_pointer: *mut DiagnosticSink = unsafe { raw_view(raw_pointer) };
    diagnostic_text_from_sink(sink_pointer)
  }
}

impl Drop for DiagnosticCapture {
  func drop(self: *mut DiagnosticCapture) {
    if (*self).active {
      raw_restore_diagnostic_handler(
        (*self).context,
        (*self).previous_handler,
        (*self).previous_payload,
      );
      (*self).active = false;
    }
  }
}
