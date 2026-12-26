//! Borrowed JIT symbols, lookup, and typed entry invocation.

module jit;

use error::Error;
use error::ErrorKind;
use io::validate_text_no_nul;
use std::result::Result;
use std::string::String;

/// A resolved symbol borrowed from a [`Jit`] engine.
///
/// The symbol carries an executable address, the name used to resolve it, and
/// the function signature recorded when its defining module was added. Typed
/// `call_*` methods verify that recorded signature before invoking the entry
/// through the matching C ABI. A symbol cannot outlive its engine.
public struct JitSymbol<'j> {
  address: ffi::LLVMOrcExecutorAddress,
  signature: JitSignature,
  name: String,
  owner: *'j Jit,
}

impl<'j> JitSymbol<'j> {
  /// Returns the symbol name used for lookup.
  public func name(self: *JitSymbol<'j>) -> *str {
    (*self).name.as_str()
  }

  /// Returns the recorded JIT call signature.
  ///
  /// Symbols defined only by an object buffer or not defined by a JIT module
  /// report `JitSignature::Unsupported`.
  public func signature(self: *JitSymbol<'j>) -> JitSignature {
    (*self).signature
  }

  /// Returns the engine that owns this symbol.
  public func jit(self: *JitSymbol<'j>) -> *'j Jit {
    (*self).owner
  }

  /// Rejects a call whose typed helper does not match the recorded signature.
  func require_signature(
    self: *JitSymbol<'j>,
    expected: JitSignature,
    caller: *str,
  ) -> Result<(), Error> {
    let actual = (*self).signature;
    if actual == expected {
      return Result::Ok(());
    }
    let message = if actual == JitSignature::Unsupported {
      format!(
        "symbol '{}' has an unsupported JIT signature; {} requires {}",
        (*self).name.as_str(),
        caller,
        expected.display_name(),
      )
    } else {
      format!(
        "symbol '{}' has JIT signature {}, but {} requires {}",
        (*self).name.as_str(),
        actual.display_name(),
        caller,
        expected.display_name(),
      )
    };
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ))
  }

  /// Calls a `void ()` entry and discards its empty result.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_void(self: *JitSymbol<'j>) -> Result<(), Error> {
    match self.require_signature(JitSignature::Void, "call_void") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_void((*self).address)
  }

  /// Calls an `i32 ()` entry.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_i32(self: *JitSymbol<'j>) -> Result<i32, Error> {
    match self.require_signature(JitSignature::I32, "call_i32") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_i32((*self).address)
  }

  /// Calls an `i32 (i32)` entry with `value`.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_i32_with(
    self: *JitSymbol<'j>,
    value: i32,
  ) -> Result<i32, Error> {
    match self.require_signature(JitSignature::I32FromI32, "call_i32_with") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_i32_with((*self).address, value)
  }

  /// Calls an `i32 (i32, i32)` entry with `left` and `right`.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_i32_with_two(
    self: *JitSymbol<'j>,
    left: i32,
    right: i32,
  ) -> Result<i32, Error> {
    match self.require_signature(
      JitSignature::I32FromI32I32,
      "call_i32_with_two",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_i32_with_two((*self).address, left, right)
  }

  /// Calls an `i64 ()` entry.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_i64(self: *JitSymbol<'j>) -> Result<i64, Error> {
    match self.require_signature(JitSignature::I64, "call_i64") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_i64((*self).address)
  }

  /// Calls an `i64 (i64)` entry with `value`.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_i64_with(
    self: *JitSymbol<'j>,
    value: i64,
  ) -> Result<i64, Error> {
    match self.require_signature(JitSignature::I64FromI64, "call_i64_with") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_i64_with((*self).address, value)
  }

  /// Calls an `i64 (i64, i64)` entry with `left` and `right`.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_i64_with_two(
    self: *JitSymbol<'j>,
    left: i64,
    right: i64,
  ) -> Result<i64, Error> {
    match self.require_signature(
      JitSignature::I64FromI64I64,
      "call_i64_with_two",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_i64_with_two((*self).address, left, right)
  }

  /// Calls an `f64 ()` entry.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_f64(self: *JitSymbol<'j>) -> Result<f64, Error> {
    match self.require_signature(JitSignature::F64, "call_f64") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_f64((*self).address)
  }

  /// Calls an `f64 (f64)` entry with `value`.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_f64_with(
    self: *JitSymbol<'j>,
    value: f64,
  ) -> Result<f64, Error> {
    match self.require_signature(JitSignature::F64FromF64, "call_f64_with") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_f64_with((*self).address, value)
  }

  /// Calls an `f64 (f64, f64)` entry with `left` and `right`.
  ///
  /// A mismatched signature returns `ErrorKind::InvalidArgument` with the
  /// recorded and required signatures before the entry is called.
  public func call_f64_with_two(
    self: *JitSymbol<'j>,
    left: f64,
    right: f64,
  ) -> Result<f64, Error> {
    match self.require_signature(
      JitSignature::F64FromF64F64,
      "call_f64_with_two",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_jit_call_f64_with_two((*self).address, left, right)
  }
}

impl Jit {
  /// Resolves `name` in the main JITDylib and returns a borrowed symbol.
  ///
  /// An empty name returns `ErrorKind::InvalidArgument` with
  /// `symbol name must not be empty`; an interior zero byte returns
  /// `ErrorKind::NulInString`. An unresolved symbol returns
  /// `ErrorKind::JitLookupFailed` with LLVM's copied diagnostic.
  public func lookup<'j>(
    self: *'j Jit,
    name: *str,
  ) -> Result<JitSymbol<'j>, Error> {
    if name.is_empty() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "symbol name must not be empty",
      ));
    }
    match validate_text_no_nul(name) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let owned_name = match String::from_str(name) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let address = match ffi::raw_jit_lookup((*self).raw, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let signature = match (*self).signature_for(name) {
      Option::Some(value) => value,
      Option::None => JitSignature::Unsupported,
    };
    Result::Ok(JitSymbol {
      address: address,
      signature: signature,
      name: owned_name,
      owner: self,
    })
  }
}
