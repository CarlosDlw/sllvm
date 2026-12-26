//! Adding IR, bitcode, source modules, and object buffers to a [`Jit`].

module jit;

use error::Error;
use error::ErrorKind;
use io::MemoryBuffer;
use io::validate_text_no_nul;
use modules::Module;
use std::result::Result;
use std::vec::Vec;

/// Collects defined, named functions and their supported C signatures.
func collect_definitions(
  module: ffi::LLVMModuleRef,
) -> Result<Vec<JitEntry>, Error> {
  let count = ffi::raw_function_count(module);
  let mut definitions = match Vec::<JitEntry>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    let function = ffi::raw_function_at(module, index);
    if function.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    if !ffi::raw_function_is_declaration(function) {
      let name = match ffi::raw_get_value_name(function) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if !name.is_empty() {
        let signature = match JitSignature::from_function(function) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        definitions.push(JitEntry {
          name: name,
          signature: signature,
        });
      }
    }
    index += 1usize;
  }
  Result::Ok(definitions)
}

/// Builds the duplicate-definition error for `name`.
func duplicate_symbol_error(name: *str) -> Error {
  let message = format!("symbol '{}' is already defined in this JIT", name);
  Error::with_message(ErrorKind::JitDuplicateSymbol, message.as_str())
}

/// Rejects any new definition whose name is already known to this JIT.
func validate_new_definitions(
  existing: *Vec<JitEntry>,
  definitions: *Vec<JitEntry>,
) -> Result<(), Error> {
  let mut index = 0usize;
  while index < definitions.len() {
    let name = definitions[index].name.as_str();
    let mut existing_index = 0usize;
    while existing_index < existing.len() {
      if existing[existing_index].name.as_str() == name {
        return Result::Err(duplicate_symbol_error(name));
      }
      existing_index += 1usize;
    }
    let mut previous = 0usize;
    while previous < index {
      if definitions[previous].name.as_str() == name {
        return Result::Err(duplicate_symbol_error(name));
      }
      previous += 1usize;
    }
    index += 1usize;
  }
  Result::Ok(())
}

impl Jit {
  /// Transfers a prepared module after recording and reserving its symbols.
  func add_prepared(
    self: *mut Jit,
    prepared: *mut ffi::RawJitModule,
  ) -> Result<(), Error> {
    let mut definitions = match collect_definitions((*prepared).raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_new_definitions(&(*self).entries, &definitions) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let additional = definitions.len();
    match (*self).entries.try_reserve(additional) {
      Result::Ok(_) => {}
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    }
    match ffi::raw_jit_add_prepared(self.raw_handle(), prepared) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).entries.append(&mut definitions);
    Result::Ok(())
  }

  /// Adds textual LLVM IR, parses it in a private context, and verifies it.
  ///
  /// The IR is parsed into a context owned by the JIT, configured with the JIT
  /// target triple and data layout, and verified before transfer; the caller's
  /// contexts and diagnostics stay untouched. An interior zero byte returns
  /// `ErrorKind::NulInString`; invalid IR returns `ErrorKind::InvalidArgument`
  /// with the copied parser diagnostic; invalid verified IR returns
  /// `ErrorKind::VerifyFailed`. A definition whose name is already defined in
  /// this JIT returns `ErrorKind::JitDuplicateSymbol` with
  /// `symbol '<name>' is already defined in this JIT` and leaves the engine
  /// unchanged. LLVM add failures return `ErrorKind::JitFailed`.
  public func add_ir(self: *mut Jit, ir: *str) -> Result<(), Error> {
    match validate_text_no_nul(ir) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut prepared = match ffi::raw_jit_prepare_ir(self.raw_handle(), ir) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    self.add_prepared(&mut prepared)
  }

  /// Adds LLVM bitcode, parses it in a private context, and verifies it.
  ///
  /// An empty buffer returns `ErrorKind::InvalidArgument` with
  /// `bitcode buffer must not be empty`; invalid bitcode returns
  /// `ErrorKind::InvalidArgument` with the copied reader diagnostic; invalid
  /// verified IR returns `ErrorKind::VerifyFailed`. Duplicate and LLVM add
  /// failures use the same errors as [`Jit::add_ir`].
  public func add_bitcode(
    self: *mut Jit,
    bitcode: *[u8],
  ) -> Result<(), Error> {
    if bitcode.is_empty() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bitcode buffer must not be empty",
      ));
    }
    let mut prepared = match ffi::raw_jit_prepare_bitcode(
      self.raw_handle(),
      bitcode,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    self.add_prepared(&mut prepared)
  }

  /// Verifies a source module, copies its IR into the JIT, and consumes it.
  ///
  /// The module is consumed by value; its LLVM context remains valid and
  /// independent because the JIT parses its own IR snapshot. The module is
  /// verified first, so invalid IR returns `ErrorKind::VerifyFailed` before
  /// copying. Print, parse, duplicate, and LLVM add failures leave the engine
  /// unchanged and use the same errors as [`Jit::add_ir`].
  public func add_module<'ctx>(
    self: *mut Jit,
    module: Module<'ctx>,
  ) -> Result<(), Error> {
    match module.verify() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let ir = match module.print_to_string() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    self.add_ir(ir.as_str())
  }

  /// Adds a compiled native object buffer and consumes it on every path.
  ///
  /// The buffer ownership transfers to LLJIT on every outcome after this
  /// method is called. Symbols defined only by the object are resolved by
  /// LLVM's object-linking layer for JIT'd IR calls, but their signatures are
  /// not observable from the object format: looking one up returns
  /// `JitSignature::Unsupported` and typed call helpers reject it. Define the
  /// callable entry in IR, bitcode, or a source module to invoke it directly
  /// through the typed helpers. Invalid or duplicate object definitions return
  /// `ErrorKind::JitFailed` or `ErrorKind::JitDuplicateSymbol` with LLVM's
  /// copied diagnostic.
  public func add_object(
    self: *mut Jit,
    buffer: MemoryBuffer,
  ) -> Result<(), Error> {
    let mut owned_buffer = buffer;
    let raw_buffer = owned_buffer.take_raw();
    ffi::raw_jit_add_object(self.raw_handle(), raw_buffer)
  }
}
