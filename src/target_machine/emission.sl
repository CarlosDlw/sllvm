//! Native object and assembly emission methods for [`TargetMachine`].
//!
//! Emission first checks the requested file type, the module's normalized
//! target triple and canonical data layout, and module verification. Only then
//! does LLVM run codegen into an owned memory buffer. Every LLVM emission call
//! conservatively advances all module handle epochs because codegen can mutate
//! IR and replace the module data layout, even on failure. File output copies
//! no bytes: the in-memory buffer is written atomically through
//! `io::write_file_atomic`, so the destination changes only after emission
//! succeeds and is preserved on every failure.

module target_machine;

use enums::CodeGenFileType;
use error::Error;
use error::ErrorKind;
use io::MemoryBuffer;
use io::write_file_atomic;
use modules::Module;
use std::result::Result;
use targets::TargetData;
use targets::normalize_triple;

/// Validates that `module` is configured for this target machine.
///
/// An empty module triple or data layout returns `EmitFailed` with guidance to
/// call `configure_module`. A normalized triple or canonical data-layout
/// mismatch returns `EmitFailed` with an explicit message.
func validate_emission_module<'ctx>(
  self: *TargetMachine,
  module: *Module<'ctx>,
) -> Result<(), Error> {
  let module_triple = match module.target_triple() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if module_triple.is_empty() {
    return Result::Err(Error::with_message(
      ErrorKind::EmitFailed,
      "module target triple is empty; call configure_module before emitting",
    ));
  }
  let module_layout = match module.data_layout() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if module_layout.is_empty() {
    return Result::Err(Error::with_message(
      ErrorKind::EmitFailed,
      "module data layout is empty; call configure_module before emitting",
    ));
  }
  let machine_triple = match self.triple() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let normalized_module = match normalize_triple(module_triple.as_str()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let normalized_machine = match normalize_triple(machine_triple.as_str()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if normalized_module.as_str() != normalized_machine.as_str() {
    return Result::Err(Error::with_message(
      ErrorKind::EmitFailed,
      "module target triple does not match target machine triple",
    ));
  }
  let machine_layout = match self.data_layout() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let machine_layout_text = match machine_layout.layout_string() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let module_data = match TargetData::from_layout(module_layout.as_str()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let module_layout_text = match module_data.layout_string() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if module_layout_text.as_str() != machine_layout_text.as_str() {
    return Result::Err(Error::with_message(
      ErrorKind::EmitFailed,
      "module data layout does not match target machine data layout",
    ));
  }
  Result::Ok(())
}

impl TargetMachine {
  /// Emits `module` into a newly owned memory buffer in `file_type` format.
  ///
  /// An `Unknown` file type returns `ErrorKind::InvalidArgument` with
  /// `codegen file type code is not supported` before LLVM is called. The
  /// module must be configured for this machine: an empty triple or layout
  /// returns `ErrorKind::EmitFailed` with guidance to call
  /// `configure_module`, and a mismatched triple or canonical layout returns
  /// `ErrorKind::EmitFailed` with an explicit message. Verification runs next
  /// and returns `ErrorKind::VerifyFailed` when the module is invalid. LLVM
  /// emission failures return `ErrorKind::EmitFailed` with LLVM's copied
  /// message, or `target machine emission failed` when none is available.
  ///
  /// `module` is borrowed shared because module mutation goes through LLVM
  /// interior handles, as in `Module::link_from`. After the LLVM emission call,
  /// on success or failure, every module global, block, and instruction epoch
  /// advances conservatively because codegen can mutate IR and replace the
  /// module data layout. Handles captured before emission are stale, are
  /// rejected with typed errors, and must be re-fetched; alternatively callers
  /// can emit from a clone and keep the original module and its handles valid.
  public func emit_to_memory_buffer<'ctx>(
    self: *TargetMachine,
    module: *Module<'ctx>,
    file_type: CodeGenFileType,
  ) -> Result<MemoryBuffer, Error> {
    let code = match file_type.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_emission_module(self, module) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match module.verify() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let emitted = ffi::raw_target_machine_emit_to_memory_buffer(
      self.raw_handle(),
      module.raw_handle(),
      code,
    );
    module.bump_all_epochs();
    let raw = match emitted {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    MemoryBuffer::from_owned_raw(raw)
  }

  /// Emits `module` as a native object into a newly owned memory buffer.
  public func emit_object_to_memory_buffer<'ctx>(
    self: *TargetMachine,
    module: *Module<'ctx>,
  ) -> Result<MemoryBuffer, Error> {
    self.emit_to_memory_buffer(module, CodeGenFileType::Object)
  }

  /// Emits `module` as assembly text into a newly owned memory buffer.
  public func emit_assembly_to_memory_buffer<'ctx>(
    self: *TargetMachine,
    module: *Module<'ctx>,
  ) -> Result<MemoryBuffer, Error> {
    self.emit_to_memory_buffer(module, CodeGenFileType::Assembly)
  }

  /// Emits `module` in `file_type` format and writes `path` atomically.
  ///
  /// The bytes are emitted into a memory buffer first and then passed to
  /// `io::write_file_atomic`. The destination changes only after successful
  /// emission and is preserved on every emission, verification, path, or I/O
  /// failure. Empty paths return `ErrorKind::InvalidArgument`, paths with an
  /// interior zero byte return `ErrorKind::NulInString`, and operating-system
  /// failures return `ErrorKind::IoFailed` with the operation, path, and OS
  /// message.
  public func emit_to_file<'ctx>(
    self: *TargetMachine,
    module: *Module<'ctx>,
    file_type: CodeGenFileType,
    path: *str,
  ) -> Result<(), Error> {
    let buffer = match self.emit_to_memory_buffer(module, file_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let bytes = match buffer.bytes() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    write_file_atomic(path, bytes)
  }

  /// Emits `module` as a native object and writes `path` atomically.
  public func emit_object_to_file<'ctx>(
    self: *TargetMachine,
    module: *Module<'ctx>,
    path: *str,
  ) -> Result<(), Error> {
    self.emit_to_file(module, CodeGenFileType::Object, path)
  }

  /// Emits `module` as assembly text and writes `path` atomically.
  public func emit_assembly_to_file<'ctx>(
    self: *TargetMachine,
    module: *Module<'ctx>,
    path: *str,
  ) -> Result<(), Error> {
    self.emit_to_file(module, CodeGenFileType::Assembly, path)
  }
}
