//! LLVM call tail-call kinds.

module enums;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Tail-call kind of a call instruction.
///
/// The numeric codes mirror `LLVMTailCallKind` for LLVM 23.1.
public enum TailCallKind {
  /// No tail-call marker.
  None,
  /// Ordinary tail-call marker.
  Tail,
  /// Required tail call.
  MustTail,
  /// Explicitly not a tail call.
  NoTail,
  /// A kind code not defined by this build's LLVM baseline.
  Unknown(u32),
}

impl Copy for TailCallKind {}

impl Clone for TailCallKind {
  func clone(self: *TailCallKind) -> TailCallKind {
    *self
  }
}

impl PartialEq for TailCallKind {
  func eq(self: *TailCallKind, other: *TailCallKind) -> bool {
    (*self).code() == (*other).code()
  }
}

impl Eq for TailCallKind {}

impl TailCallKind {
  /// Returns the numeric `LLVMTailCallKind` code.
  public func code(self: *TailCallKind) -> u32 {
    match *self {
      TailCallKind::None => 0u32,
      TailCallKind::Tail => 1u32,
      TailCallKind::MustTail => 2u32,
      TailCallKind::NoTail => 3u32,
      TailCallKind::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name of this kind.
  public func name(self: *TailCallKind) -> *str {
    match *self {
      TailCallKind::None => "None",
      TailCallKind::Tail => "Tail",
      TailCallKind::MustTail => "MustTail",
      TailCallKind::NoTail => "NoTail",
      TailCallKind::Unknown(_) => "Unknown",
    }
  }

  /// Converts the kind to a validated LLVM code.
  internal func to_llvm_code(self: *TailCallKind) -> Result<u32, Error> {
    let code = (*self).code();
    if code > 3u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "unknown tail call kind",
      ));
    }
    Result::Ok(code)
  }
}

/// Converts a raw `LLVMTailCallKind` code into the public enum.
internal func tail_call_kind_from_code(code: u32) -> TailCallKind {
  match code {
    0u32 => TailCallKind::None,
    1u32 => TailCallKind::Tail,
    2u32 => TailCallKind::MustTail,
    3u32 => TailCallKind::NoTail,
    other => TailCallKind::Unknown(other),
  }
}
