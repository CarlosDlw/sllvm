//! Owned LLJIT engine lifecycle, inspection, and recorded symbols.

module jit;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;
use target_machine::TargetMachine;

/// One defined function recorded when a module was added to a [`Jit`].
struct JitEntry {
  name: String,
  signature: JitSignature,
}

/// An owned LLJIT execution engine.
///
/// The engine owns every module, context, and generated code allocation
/// transferred into it. Dropping the engine disposes all of them in LLVM's
/// required order. [`JitSymbol`] values borrow the engine, so the compiler
/// prevents a symbol from outliving its engine.
///
/// The engine is single-threaded like the rest of sllvm: use one thread at a
/// time and do not call into a [`JitSymbol`] after its engine is dropped.
public struct Jit {
  raw: ffi::LLVMOrcLLJITRef,
  entries: Vec<JitEntry>,
}

impl Jit {
  /// Returns the private LLVM engine handle for internal operations.
  internal func raw_handle(self: *Jit) -> ffi::LLVMOrcLLJITRef {
    (*self).raw
  }

  /// Returns the recorded signature for `name`, if the JIT knows it.
  internal func signature_for(self: *Jit, name: *str) -> Option<JitSignature> {
    let mut index = 0usize;
    while index < (*self).entries.len() {
      if (*self).entries[index].name.as_str() == name {
        return Option::Some((*self).entries[index].signature);
      }
      index += 1usize;
    }
    Option::None
  }

  /// Creates a JIT engine configured for the detected host target.
  ///
  /// The runtime LLVM version is checked and all target backends are
  /// initialized first. Engine creation failures return `ErrorKind::JitFailed`
  /// with LLVM's copied diagnostic when one is available.
  public func new_host() -> Result<Jit, Error> {
    match targets::ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_jit_create_host() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Jit {
      raw: raw,
      entries: Vec::<JitEntry>::new(),
    })
  }

  /// Creates a JIT engine from an owned target machine.
  ///
  /// The runtime LLVM version is checked and all target backends are
  /// initialized first. The target machine is consumed on every outcome
  /// because LLVM's JIT target-machine builder takes ownership of the machine;
  /// a null machine returns `ErrorKind::NullHandle`. Engine creation failures
  /// return `ErrorKind::JitFailed` with LLVM's copied diagnostic when one is
  /// available.
  public func new(machine: TargetMachine) -> Result<Jit, Error> {
    match targets::ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut owned_machine = machine;
    let raw_machine = owned_machine.take_raw();
    let raw = match ffi::raw_jit_create_from_target_machine(raw_machine) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Jit {
      raw: raw,
      entries: Vec::<JitEntry>::new(),
    })
  }

  /// Returns an owned copy of the engine target triple.
  public func triple(self: *Jit) -> Result<String, Error> {
    ffi::raw_jit_triple((*self).raw)
  }

  /// Returns an owned copy of the engine data layout string.
  public func data_layout(self: *Jit) -> Result<String, Error> {
    ffi::raw_jit_data_layout((*self).raw)
  }

  /// Returns the global symbol prefix byte defined by the engine layout.
  ///
  /// Targets without a symbol prefix report `0u8`; targets that prefix
  /// symbols with an underscore report `b'_'`.
  public func global_prefix(self: *Jit) -> Result<u8, Error> {
    ffi::raw_jit_global_prefix((*self).raw)
  }

  /// Returns the engine-mangled and interned form of `name`.
  ///
  /// An empty name returns `ErrorKind::InvalidArgument` with
  /// `symbol name must not be empty`; an interior zero byte returns
  /// `ErrorKind::NulInString`. An intern failure returns
  /// `ErrorKind::JitFailed`.
  public func mangled_name(self: *Jit, name: *str) -> Result<String, Error> {
    if name.is_empty() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "symbol name must not be empty",
      ));
    }
    ffi::raw_jit_mangled_name((*self).raw, name)
  }

  /// Enables LLVM GDB JIT debug support for subsequently added code.
  ///
  /// A failure returns `ErrorKind::JitFailed` with LLVM's copied diagnostic
  /// when one is available.
  public func enable_debug_support(self: *mut Jit) -> Result<(), Error> {
    ffi::raw_jit_enable_debug_support((*self).raw)
  }
}

impl Drop for Jit {
  func drop(self: *mut Jit) {
    if !(*self).raw.is_null() {
      ffi::raw_jit_dispose((*self).raw);
      (*self).raw = 0usize as ffi::LLVMOrcLLJITRef;
    }
  }
}
