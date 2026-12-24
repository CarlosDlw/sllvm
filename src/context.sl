//! LLVM context ownership, configuration, and diagnostic capture.
//!
//! [`Context`] owns one LLVM context and disposes it exactly once on drop.
//! Context configuration is explicit: create it with [`ContextOptions`] or
//! change the discard-value-names flag later. Diagnostics are captured into an
//! owned buffer only when capture is enabled.

module context;

use error::Error;
use error::ErrorKind;
use std::boxed::Box;
use std::fmt::Developer;
use std::fmt::Error as FmtError;
use std::fmt::Format;
use std::fmt::Formatter;
use std::fmt::Human;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// The severity reported by an LLVM diagnostic.
public enum DiagnosticSeverity {
  /// An error diagnostic.
  Error,
  /// A warning diagnostic.
  Warning,
  /// A remark diagnostic.
  Remark,
  /// A note diagnostic.
  Note,
  /// A severity value not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for DiagnosticSeverity {}

impl Clone for DiagnosticSeverity {
  func clone(self: *DiagnosticSeverity) -> DiagnosticSeverity {
    *self
  }
}

impl PartialEq for DiagnosticSeverity {
  func eq(self: *DiagnosticSeverity, other: *DiagnosticSeverity) -> bool {
    match *self {
      DiagnosticSeverity::Error => match *other {
        DiagnosticSeverity::Error => true,
        _ => false,
      },
      DiagnosticSeverity::Warning => match *other {
        DiagnosticSeverity::Warning => true,
        _ => false,
      },
      DiagnosticSeverity::Remark => match *other {
        DiagnosticSeverity::Remark => true,
        _ => false,
      },
      DiagnosticSeverity::Note => match *other {
        DiagnosticSeverity::Note => true,
        _ => false,
      },
      DiagnosticSeverity::Unknown(left) => match *other {
        DiagnosticSeverity::Unknown(right) => left == right,
        _ => false,
      },
    }
  }
}

impl Eq for DiagnosticSeverity {}

impl DiagnosticSeverity {
  /// Returns the stable developer-facing name of this severity.
  public func name(self: *DiagnosticSeverity) -> *str {
    match *self {
      DiagnosticSeverity::Error => "Error",
      DiagnosticSeverity::Warning => "Warning",
      DiagnosticSeverity::Remark => "Remark",
      DiagnosticSeverity::Note => "Note",
      DiagnosticSeverity::Unknown(_) => "Unknown",
    }
  }

  /// Returns the lower-case label used in human-readable output.
  public func label(self: *DiagnosticSeverity) -> *str {
    match *self {
      DiagnosticSeverity::Error => "error",
      DiagnosticSeverity::Warning => "warning",
      DiagnosticSeverity::Remark => "remark",
      DiagnosticSeverity::Note => "note",
      DiagnosticSeverity::Unknown(_) => "unknown",
    }
  }
}

impl Format<Human> for DiagnosticSeverity {
  func fmt(self: *DiagnosticSeverity, f: *mut Formatter) -> Result<(), FmtError> {
    write_compact_severity(*self, f)
  }
}

impl Format<Developer> for DiagnosticSeverity {
  func fmt(self: *DiagnosticSeverity, f: *mut Formatter) -> Result<(), FmtError> {
    write_developer_severity(*self, f)
  }
}

/// One owned LLVM diagnostic captured by a context.
public struct Diagnostic {
  severity: DiagnosticSeverity,
  message: String,
}

impl Diagnostic {
  /// Returns the diagnostic severity.
  public func severity(self: *Diagnostic) -> DiagnosticSeverity {
    (*self).severity
  }

  /// Returns the diagnostic message, owned by this value.
  public func message(self: *Diagnostic) -> *str {
    (*self).message.as_str()
  }
}

impl Format<Human> for Diagnostic {
  func fmt(self: *Diagnostic, f: *mut Formatter) -> Result<(), FmtError> {
    write_compact_severity((*self).severity, f)?;
    f.text(": ")?;
    f.text((*self).message.as_str())
  }
}

impl Format<Developer> for Diagnostic {
  func fmt(self: *Diagnostic, f: *mut Formatter) -> Result<(), FmtError> {
    f.text("Diagnostic { severity: ")?;
    write_developer_severity((*self).severity, f)?;
    f.text(", message: ")?;
    f.debug_text((*self).message.as_str())?;
    f.text(" }")
  }
}

/// Writes the lower-case human label of `severity`, including the numeric code
/// for an unknown LLVM severity value.
func write_compact_severity(
  severity: DiagnosticSeverity,
  f: *mut Formatter,
) -> Result<(), FmtError> {
  match severity {
    DiagnosticSeverity::Error => f.text("error"),
    DiagnosticSeverity::Warning => f.text("warning"),
    DiagnosticSeverity::Remark => f.text("remark"),
    DiagnosticSeverity::Note => f.text("note"),
    DiagnosticSeverity::Unknown(code) => {
      f.text("unknown(")?;
      f.unsigned(code as u128, 32)?;
      f.text(")")
    }
  }
}

/// Writes the developer form of `severity`, including the numeric code for an
/// unknown LLVM severity value.
func write_developer_severity(
  severity: DiagnosticSeverity,
  f: *mut Formatter,
) -> Result<(), FmtError> {
  f.text("DiagnosticSeverity::")?;
  match severity {
    DiagnosticSeverity::Error => f.text("Error"),
    DiagnosticSeverity::Warning => f.text("Warning"),
    DiagnosticSeverity::Remark => f.text("Remark"),
    DiagnosticSeverity::Note => f.text("Note"),
    DiagnosticSeverity::Unknown(code) => {
      f.text("Unknown(")?;
      f.unsigned(code as u128, 32)?;
      f.text(")")
    }
  }
}

/// Configuration used when a context is created.
public struct ContextOptions {
  /// When true, the context discards value names to save memory.
  public discard_value_names: bool,
  /// When true, context diagnostics are captured into the context buffer
  /// instead of being printed by LLVM's default handler.
  public capture_diagnostics: bool,
}

impl ContextOptions {
  /// Creates the default options: keep value names and do not capture
  /// diagnostics.
  public func new() -> ContextOptions {
    ContextOptions {
      discard_value_names: false,
      capture_diagnostics: false,
    }
  }
}

impl Copy for ContextOptions {}

impl Clone for ContextOptions {
  func clone(self: *ContextOptions) -> ContextOptions {
    *self
  }
}

impl PartialEq for ContextOptions {
  func eq(self: *ContextOptions, other: *ContextOptions) -> bool {
    (*self).discard_value_names == (*other).discard_value_names
      && (*self).capture_diagnostics == (*other).capture_diagnostics
  }
}

impl Eq for ContextOptions {}

/// An owning LLVM context.
///
/// The context owns the LLVM entity and every context-scoped object created
/// from it. It is single-thread confined and is disposed exactly once when it
/// is dropped. A context with diagnostics capture enabled removes the callback
/// before disposal, so no LLVM callback can observe a dead buffer.
public struct Context {
  raw: ffi::LLVMContextRef,
  diagnostics: Box<ffi::DiagnosticSink>,
  capturing: bool,
}

impl Context {
  /// Returns the private LLVM context handle for internal type factories.
  internal func raw_handle(self: *Context) -> ffi::LLVMContextRef {
    (*self).raw
  }

  /// Creates a context with the default options.
  public func new() -> Result<Context, Error> {
    Context::with_options(ContextOptions::new())
  }

  /// Creates a context configured by `options`.
  public func with_options(options: ContextOptions) -> Result<Context, Error> {
    let sink = match ffi::create_diagnostic_sink() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_create_context() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut context = Context {
      raw: raw,
      diagnostics: sink,
      capturing: false,
    };
    if options.discard_value_names {
      ffi::raw_set_discard_value_names(raw, true);
    }
    if options.capture_diagnostics {
      let sink_pointer = context.diagnostics.as_mut_ptr();
      ffi::raw_install_diagnostic_sink(raw, sink_pointer);
      context.capturing = true;
    }
    Result::Ok(context)
  }

  /// Maps a synchronization scope name to its id in this context.
  ///
  /// The empty name selects the system scope (id 1), `singlethread` selects
  /// the single-thread scope (id 0), and target-specific names such as
  /// `agent` register and return a context-local id. An interior zero byte
  /// returns `ErrorKind::NulInString`.
  public func sync_scope_id(self: *Context, name: *str) -> Result<u32, Error> {
    ffi::raw_get_sync_scope_id((*self).raw, name)
  }

  /// Sets whether the context discards value names.
  ///
  /// Discarding names saves memory and runtime; only global value names stay
  /// available in printed IR.
  public func set_discard_value_names(self: *mut Context, discard: bool) {
    ffi::raw_set_discard_value_names((*self).raw, discard);
  }

  /// Reports whether the context discards value names.
  public func should_discard_value_names(self: *Context) -> bool {
    ffi::raw_should_discard_value_names((*self).raw)
  }

  /// Enables diagnostic capture on this context.
  ///
  /// The first call installs the collector callback; later calls are no-ops.
  /// Buffered diagnostics already collected stay available.
  public func enable_diagnostics(self: *mut Context) {
    if (*self).capturing {
      return;
    }
    let sink_pointer = (*self).diagnostics.as_mut_ptr();
    ffi::raw_install_diagnostic_sink((*self).raw, sink_pointer);
    (*self).capturing = true;
  }

  /// Disables diagnostic capture on this context.
  ///
  /// The callback is removed and LLVM's default diagnostic handler is
  /// restored. Diagnostics collected before this call remain buffered until
  /// they are taken or cleared. Calling this method when capture is already
  /// disabled is a no-op.
  public func disable_diagnostics(self: *mut Context) {
    if !(*self).capturing {
      return;
    }
    ffi::raw_clear_diagnostic_handler((*self).raw);
    (*self).capturing = false;
  }

  /// Reports whether diagnostic capture is enabled.
  public func diagnostics_enabled(self: *Context) -> bool {
    (*self).capturing
  }

  /// Returns the number of buffered diagnostics.
  public func diagnostic_count(self: *Context) -> usize {
    (*self).diagnostics.count()
  }

  /// Removes and returns every buffered diagnostic in capture order.
  ///
  /// Returns `AllocationFailed` when the result vector cannot be allocated;
  /// the buffered diagnostics stay intact in that case.
  public func take_diagnostics(
    self: *mut Context,
  ) -> Result<Vec<Diagnostic>, Error> {
    let count = (*self).diagnostics.count();
    let mut output = match Vec::<Diagnostic>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let entries = (*self).diagnostics.take_all();
    let mut iterator = entries.into_iter();
    while iterator.has_next() {
      let entry = iterator.next();
      let severity = severity_from_code(entry.severity);
      // The output vector has capacity for every drained entry.
      output.push(Diagnostic {
        severity: severity,
        message: entry.message,
      });
    }
    Result::Ok(output)
  }

  /// Drops every buffered diagnostic.
  public func clear_diagnostics(self: *mut Context) {
    (*self).diagnostics.clear();
  }

  /// Returns the number of diagnostics dropped because buffering could not
  /// allocate memory since the context was created.
  public func discarded_diagnostic_count(self: *Context) -> usize {
    (*self).diagnostics.discarded
  }
}

impl Drop for Context {
  func drop(self: *mut Context) {
    if (*self).raw.is_null() {
      return;
    }
    // Remove the callback before disposing the context or the buffered sink
    // can be referenced by a late LLVM diagnostic.
    ffi::raw_clear_diagnostic_handler((*self).raw);
    ffi::raw_dispose_context((*self).raw);
    (*self).raw = 0usize as ffi::LLVMContextRef;
  }
}

/// Converts a raw LLVM diagnostic severity value into the public enum.
func severity_from_code(code: u32) -> DiagnosticSeverity {
  match code {
    0u32 => DiagnosticSeverity::Error,
    1u32 => DiagnosticSeverity::Warning,
    2u32 => DiagnosticSeverity::Remark,
    3u32 => DiagnosticSeverity::Note,
    other => DiagnosticSeverity::Unknown(other),
  }
}
