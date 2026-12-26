//! Typed errors returned by every fallible sllvm operation.
//!
//! An `Error` carries a stable [`ErrorKind`] and an optional diagnostic
//! message. The message is a Seal-owned copy of any LLVM diagnostic text, so
//! it never borrows from LLVM after the error is created.

module error;

use std::error::Error as StdError;
use std::fmt::Developer;
use std::fmt::Error as FmtError;
use std::fmt::Format;
use std::fmt::Formatter;
use std::fmt::Human;
use std::option::Option;
use std::result::Result;
use std::string::String;

/// The stable category of an sllvm failure.
public enum ErrorKind {
  /// A Seal string passed to C contained an interior zero byte.
  NulInString,
  /// Bytes produced by LLVM were not valid UTF-8.
  InvalidUtf8,
  /// An operation received a null handle where a live object is required.
  NullHandle,
  /// An argument violated a documented precondition.
  InvalidArgument,
  /// A handle belongs to a different context or module than the operation.
  WrongOwner,
  /// LLVM verification rejected the module or function.
  VerifyFailed,
  /// Native code emission failed.
  EmitFailed,
  /// A file read or write failed.
  IoFailed,
  /// Linking a source module into a destination module failed.
  LinkFailed,
  /// A pass pipeline could not be parsed or executed.
  PassPipelineFailed,
  /// The loaded LLVM version is not compatible with this build.
  UnsupportedVersion,
  /// An LLVM operation reported an error message.
  LlvmMessage,
  /// JIT engine creation, module addition, or execution setup failed.
  JitFailed,
  /// A JIT symbol could not be resolved.
  JitLookupFailed,
  /// A JIT module defined a symbol that is already defined in the engine.
  JitDuplicateSymbol,
  /// A Seal allocation could not be completed.
  AllocationFailed,
}

impl Copy for ErrorKind {}

impl Clone for ErrorKind {
  func clone(self: *ErrorKind) -> ErrorKind {
    *self
  }
}

impl PartialEq for ErrorKind {
  func eq(self: *ErrorKind, other: *ErrorKind) -> bool {
    (*self).name() == (*other).name()
  }
}

impl Eq for ErrorKind {}

impl ErrorKind {
  /// Returns the stable developer-facing name of this kind.
  public func name(self: *ErrorKind) -> *str {
    match *self {
      ErrorKind::NulInString => "NulInString",
      ErrorKind::InvalidUtf8 => "InvalidUtf8",
      ErrorKind::NullHandle => "NullHandle",
      ErrorKind::InvalidArgument => "InvalidArgument",
      ErrorKind::WrongOwner => "WrongOwner",
      ErrorKind::VerifyFailed => "VerifyFailed",
      ErrorKind::EmitFailed => "EmitFailed",
      ErrorKind::IoFailed => "IoFailed",
      ErrorKind::LinkFailed => "LinkFailed",
      ErrorKind::PassPipelineFailed => "PassPipelineFailed",
      ErrorKind::UnsupportedVersion => "UnsupportedVersion",
      ErrorKind::LlvmMessage => "LlvmMessage",
      ErrorKind::JitFailed => "JitFailed",
      ErrorKind::JitLookupFailed => "JitLookupFailed",
      ErrorKind::JitDuplicateSymbol => "JitDuplicateSymbol",
      ErrorKind::AllocationFailed => "AllocationFailed",
    }
  }
}

impl Format<Human> for ErrorKind {
  func fmt(self: *ErrorKind, f: *mut Formatter) -> Result<(), FmtError> {
    f.text((*self).name())
  }
}

impl Format<Developer> for ErrorKind {
  func fmt(self: *ErrorKind, f: *mut Formatter) -> Result<(), FmtError> {
    f.text("ErrorKind::")?;
    f.text((*self).name())
  }
}

/// An sllvm error: a stable kind plus an optional diagnostic message.
public struct Error {
  kind: ErrorKind,
  message: Option<String>,
}

impl Error {
  /// Creates an error with no diagnostic message.
  public func new(kind: ErrorKind) -> Error {
    Error {
      kind: kind,
      message: Option::None,
    }
  }

  /// Creates an error with a Seal-owned copy of `message`.
  public func with_message(kind: ErrorKind, message: *str) -> Error {
    match String::from_str(message) {
      Result::Ok(text) => Error {
        kind: kind,
        message: Option::Some(text),
      },
      Result::Err(_) => Error {
        kind: ErrorKind::AllocationFailed,
        message: Option::None,
      },
    }
  }

  /// Creates an error from an already owned diagnostic message.
  internal func from_string(kind: ErrorKind, message: String) -> Error {
    Error {
      kind: kind,
      message: Option::Some(message),
    }
  }

  /// Returns the error category.
  public func kind(self: *Error) -> ErrorKind {
    (*self).kind
  }

  /// Returns the diagnostic message, when one is available.
  public func message(self: *Error) -> Option<*str> {
    match (*self).message.as_ref() {
      Option::Some(text) => Option::Some((*text).as_str()),
      Option::None => Option::None,
    }
  }

  /// Reports whether this error has the given kind.
  public func is(self: *Error, kind: ErrorKind) -> bool {
    (*self).kind == kind
  }
}

impl Format<Human> for Error {
  func fmt(self: *Error, f: *mut Formatter) -> Result<(), FmtError> {
    f.text((*self).kind.name())?;
    match (*self).message.as_ref() {
      Option::Some(text) => {
        f.text(": ")?;
        f.text((*text).as_str())
      }
      Option::None => Result::Ok(()),
    }
  }
}

impl Format<Developer> for Error {
  func fmt(self: *Error, f: *mut Formatter) -> Result<(), FmtError> {
    f.text("Error { kind: ")?;
    f.text((*self).kind.name())?;
    match (*self).message.as_ref() {
      Option::Some(text) => {
        f.text(", message: Some(")?;
        f.debug_text((*text).as_str())?;
        f.text(") }")
      }
      Option::None => f.text(", message: None }"),
    }
  }
}

impl<'a> StdError<'a> for Error {}
