//! Owning DIBuilder handle and debug metadata constructors.

module debug;

use blocks::BasicBlock;
use context::Context;
use enums::ChecksumKind;
use enums::DWARFEmissionKind;
use enums::DWARFSourceLanguage;
use enums::DebugFlags;
use enums::TypeEncoding;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use modules::Module;
use std::result::Result;
use std::vec::Vec;
use values::InstructionValue;
use values::Value;

/// Owning LLVM debug-information builder bound to a module.
///
/// `DIBuilder` borrows the module for its lifetime and owns one
/// `LLVMDIBuilderRef`. By default [`DIBuilder::new`] uses
/// `LLVMCreateDIBuilder`, which permits unresolved debug references until
/// finalization (required for forward declarations and cyclic types in the
/// full debug API). [`DIBuilder::new_disallow_unresolved`] uses
/// `LLVMCreateDIBuilderDisallowUnresolved` for callers that reject unresolved
/// references.
///
/// Call [`DIBuilder::finalize`] explicitly after all debug metadata is built.
/// `Drop` finalizes the builder when it was not finalized explicitly and then
/// disposes the LLVM builder exactly once. After `finalize`, mutating builder
/// methods return `ErrorKind::InvalidArgument` with
/// `debug builder is already finalized`.
public struct DIBuilder<'m, 'ctx> {
  raw: ffi::LLVMDIBuilderRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  finalized: bool,
  finalized_subprograms: Vec<ffi::LLVMMetadataRef>,
}

impl<'m, 'ctx> Drop for DIBuilder<'m, 'ctx> {
  func drop(self: *mut DIBuilder<'m, 'ctx>) {
    if !(*self).finalized {
      // The builder handle is non-null by construction; finalization can only
      // fail on a null handle, which cannot happen here.
      match ffi::raw_finalize_di_builder((*self).raw) {
        Result::Ok(_) => {
          (*self).finalized = true;
        }
        Result::Err(_) => {}
      }
    }
    ffi::raw_dispose_di_builder((*self).raw);
    (*self).raw = 0usize as ffi::LLVMDIBuilderRef;
  }
}

impl<'m, 'ctx> DIBuilder<'m, 'ctx> {
  /// Creates a builder that allows unresolved debug nodes until finalization.
  public func new(
    module: *'m Module<'ctx>,
  ) -> Result<DIBuilder<'m, 'ctx>, Error> {
    let raw = match ffi::raw_create_di_builder(module.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIBuilder {
      raw: raw,
      owner: module,
      context: (*module).owner,
      finalized: false,
      finalized_subprograms: Vec::<ffi::LLVMMetadataRef>::new(),
    })
  }

  /// Creates a builder that rejects unresolved debug nodes at finalization.
  public func new_disallow_unresolved(
    module: *'m Module<'ctx>,
  ) -> Result<DIBuilder<'m, 'ctx>, Error> {
    let raw = match ffi::raw_create_di_builder_disallow_unresolved(
      module.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIBuilder {
      raw: raw,
      owner: module,
      context: (*module).owner,
      finalized: false,
      finalized_subprograms: Vec::<ffi::LLVMMetadataRef>::new(),
    })
  }

  internal func raw_handle(self: *DIBuilder<'m, 'ctx>) -> ffi::LLVMDIBuilderRef {
    (*self).raw
  }

  internal func require_active(self: *DIBuilder<'m, 'ctx>) -> Result<(), Error> {
    if (*self).finalized {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug builder is already finalized",
      ));
    }
    Result::Ok(())
  }

  internal func require_compile_unit(
    self: *DIBuilder<'m, 'ctx>,
  ) -> Result<(), Error> {
    let has_unit = match ffi::raw_module_has_compile_unit(
      (*self).owner.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !has_unit {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug builder requires a compile unit",
      ));
    }
    Result::Ok(())
  }

  internal func validate_node(
    self: *DIBuilder<'m, 'ctx>,
    node: DebugNode,
  ) -> Result<(), Error> {
    node.require_for_module((*self).context, (*self).owner.raw_handle())
  }

  internal func validate_local_scope(
    self: *DIBuilder<'m, 'ctx>,
    scope: DebugNode,
  ) -> Result<(), Error> {
    match self.validate_node(scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    scope.require_local_scope()
  }

  /// Rejects variable creation in a subprogram already finalized through
  /// [`DIBuilder::finalize_subprogram`].
  internal func check_scope_not_finalized(
    self: *DIBuilder<'m, 'ctx>,
    scope: DebugNode,
  ) -> Result<(), Error> {
    let mut current = scope;
    let mut depth = 0usize;
    while depth < 1024usize {
      let kind = current.kind_code();
      if kind == 17u32 {
        let raw_scope = current.raw_handle();
        let count = (*self).finalized_subprograms.len();
        let mut index = 0usize;
        while index < count {
          if (*self).finalized_subprograms[index] as usize == raw_scope as usize
          {
            return Result::Err(Error::with_message(
              ErrorKind::InvalidArgument,
              "subprogram is already finalized",
            ));
          }
          index += 1usize;
        }
        return Result::Ok(());
      }
      if kind == 18u32 || kind == 19u32 {
        let raw_parent = match ffi::raw_di_metadata_operand(
          (*self).context.raw_handle(),
          current.raw_handle(),
          1usize,
        ) {
          Result::Ok(Option::Some(value)) => value,
          Result::Ok(Option::None) => {
            return Result::Ok(());
          }
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        let parent = match debug_node_child_any(current, raw_parent) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        current = parent;
        depth += 1usize;
        continue;
      }
      return Result::Ok(());
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug scope chain is too deep",
    ))
  }

  /// Finalizes all deferred debug metadata and marks the builder finalized.
  ///
  /// Calling `finalize` more than once is a no-op that returns `Ok`.
  public func finalize(self: *mut DIBuilder<'m, 'ctx>) -> Result<(), Error> {
    if (*self).finalized {
      return Result::Ok(());
    }
    match ffi::raw_finalize_di_builder((*self).raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).finalized = true;
    Result::Ok(())
  }

  /// Finalizes one subprogram so no new variables may be added to it.
  ///
  /// A foreign module/context returns `ErrorKind::WrongOwner`; a finalized
  /// builder returns `ErrorKind::InvalidArgument` with
  /// `debug builder is already finalized`. Finalizing the same subprogram
  /// twice is idempotent.
  public func finalize_subprogram(
    self: *mut DIBuilder<'m, 'ctx>,
    subprogram: DISubprogram<'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(subprogram.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = subprogram.node.raw_handle();
    let count = (*self).finalized_subprograms.len();
    let mut index = 0usize;
    while index < count {
      if (*self).finalized_subprograms[index] as usize == raw as usize {
        return Result::Ok(());
      }
      index += 1usize;
    }
    match ffi::raw_finalize_di_subprogram((*self).raw, raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match (*self).finalized_subprograms.try_push(raw) {
      Result::Ok(_) => {}
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    }
    Result::Ok(())
  }

  /// Creates a debug file descriptor.
  ///
  /// The filename must be non-empty; empty returns `ErrorKind::InvalidArgument`
  /// with `file name must not be empty`. Interior NUL bytes in either string
  /// return `ErrorKind::NulInString`.
  public func file(
    self: *mut DIBuilder<'m, 'ctx>,
    filename: *str,
    directory: *str,
  ) -> Result<DIFile<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if filename.as_bytes().len() == 0usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "file name must not be empty",
      ));
    }
    let raw = match ffi::raw_di_builder_create_file((*self).raw, filename, directory)
    {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIFile::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a debug file descriptor with checksum and embedded source.
  ///
  /// `checksum_kind` must be a known checksum kind; `checksum` must contain
  /// exactly 32 (MD5), 40 (SHA1), or 64 (SHA256) hexadecimal digits. Invalid
  /// checksum lengths return `ErrorKind::InvalidArgument` with
  /// `checksum must contain N hexadecimal digits`; non-hexadecimal characters
  /// return `ErrorKind::InvalidArgument` with
  /// `checksum must contain hexadecimal digits`. The filename must be
  /// non-empty.
  public func file_with_checksum(
    self: *mut DIBuilder<'m, 'ctx>,
    filename: *str,
    directory: *str,
    checksum_kind: ChecksumKind,
    checksum: *str,
    source: *str,
  ) -> Result<DIFile<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if filename.as_bytes().len() == 0usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "file name must not be empty",
      ));
    }
    let kind_code = match checksum_kind.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let expected_length = match checksum_kind.hex_length() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let checksum_bytes = checksum.as_bytes();
    if checksum_bytes.len() != expected_length {
      let message = format!(
        "checksum must contain {} hexadecimal digits",
        expected_length,
      );
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    let mut index = 0usize;
    while index < checksum_bytes.len() {
      let byte = checksum_bytes[index];
      let is_digit = byte >= 48u8 && byte <= 57u8;
      let is_lower = byte >= 97u8 && byte <= 102u8;
      let is_upper = byte >= 65u8 && byte <= 70u8;
      if !is_digit && !is_lower && !is_upper {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "checksum must contain hexadecimal digits",
        ));
      }
      index += 1usize;
    }
    let raw = match ffi::raw_di_builder_create_file_with_checksum(
      (*self).raw,
      filename,
      directory,
      kind_code,
      checksum,
      source,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIFile::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a compile unit, which anchors all subsequent debug metadata.
  ///
  /// `file` must belong to this builder's module or be unbound metadata from
  /// the same context; unknown language or emission codes return
  /// `ErrorKind::InvalidArgument`. Interior NUL bytes return
  /// `ErrorKind::NulInString`.
  public func compile_unit(
    self: *mut DIBuilder<'m, 'ctx>,
    language: DWARFSourceLanguage,
    file: DIFile<'ctx>,
    producer: *str,
    is_optimized: bool,
    flags: *str,
    runtime_version: u32,
    split_name: *str,
    emission_kind: DWARFEmissionKind,
    dwo_id: u32,
    split_debug_inlining: bool,
    debug_info_for_profiling: bool,
    sys_root: *str,
    sdk: *str,
  ) -> Result<DICompileUnit<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let language_code = match language.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let emission_code = match emission_kind.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_compile_unit(
      (*self).raw,
      language_code,
      file.node.raw_handle(),
      producer,
      is_optimized,
      flags,
      runtime_version,
      split_name,
      emission_code,
      dwo_id,
      split_debug_inlining,
      debug_info_for_profiling,
      sys_root,
      sdk,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DICompileUnit::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a debug module descriptor (requires a compile unit).
  public func module(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    config_macros: *str,
    include_path: *str,
    api_notes_file: *str,
  ) -> Result<DIModule<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_module(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      config_macros,
      include_path,
      api_notes_file,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIModule::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a debug namespace descriptor (requires a compile unit).
  public func namespace(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    export_symbols: bool,
  ) -> Result<DINamespace<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_namespace(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      export_symbols,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DINamespace::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a debug subprogram descriptor (requires a compile unit).
  ///
  /// The scope must be a debug scope, the file a `DIFile`, and the function
  /// type a `DISubroutineType`. Flags with undefined bits return
  /// `ErrorKind::InvalidArgument` with
  /// `debug flags contain unsupported bits`.
  public func subprogram(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    linkage_name: *str,
    file: DIFile<'ctx>,
    line: u32,
    function_type: DISubroutineType<'ctx>,
    is_local_to_unit: bool,
    is_definition: bool,
    scope_line: u32,
    flags: DebugFlags,
    is_optimized: bool,
  ) -> Result<DISubprogram<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(function_type.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_function(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      linkage_name,
      file.node.raw_handle(),
      line,
      function_type.node.raw_handle(),
      is_local_to_unit,
      is_definition,
      scope_line,
      flags.bits(),
      is_optimized,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DISubprogram::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a lexical block inside a local scope (requires a compile unit).
  ///
  /// A file, compile unit, namespace, module, or type as `scope` returns
  /// `ErrorKind::InvalidArgument` with
  /// `scope metadata must be a local debug scope`.
  public func lexical_block(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    file: DIFile<'ctx>,
    line: u32,
    column: u32,
  ) -> Result<DILexicalBlock<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_local_scope(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.check_scope_not_finalized(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_lexical_block(
      (*self).raw,
      scope.node.raw_handle(),
      file.node.raw_handle(),
      line,
      column,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DILexicalBlock::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a lexical block with a new file (requires a compile unit).
  ///
  /// A non-local `scope` returns `ErrorKind::InvalidArgument` with
  /// `scope metadata must be a local debug scope`.
  public func lexical_block_file(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    file: DIFile<'ctx>,
    discriminator: u32,
  ) -> Result<DILexicalBlockFile<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_local_scope(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.check_scope_not_finalized(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_lexical_block_file(
      (*self).raw,
      scope.node.raw_handle(),
      file.node.raw_handle(),
      discriminator,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DILexicalBlockFile::from_raw(
      raw,
      (*self).context,
      (*self).owner.raw_handle(),
    )
  }

  /// Creates an imported module entity from a namespace (requires a compile
  /// unit).
  public func imported_module_from_namespace(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    namespace: DINamespace<'ctx>,
    file: DIFile<'ctx>,
    line: u32,
  ) -> Result<DIImportedEntity<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(namespace.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_imported_module_from_namespace(
      (*self).raw,
      scope.node.raw_handle(),
      namespace.node.raw_handle(),
      file.node.raw_handle(),
      line,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIImportedEntity::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Validates and copies an imported-entity element slice into raw metadata
  /// handles.
  internal func imported_elements(
    self: *DIBuilder<'m, 'ctx>,
    elements: *[DIImportedEntity<'ctx>],
  ) -> Result<Vec<ffi::LLVMMetadataRef>, Error> {
    let count = elements.len();
    let mut raws = match Vec::<ffi::LLVMMetadataRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let item = elements[index];
      match self.validate_node(item.node) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      raws.push(item.node.raw_handle());
      index += 1usize;
    }
    Result::Ok(raws)
  }

  /// Creates an imported module entity from another module (requires a
  /// compile unit).
  ///
  /// Every element must belong to this builder's module or be unbound
  /// metadata from the same context.
  public func imported_module_from_module(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    module: DIModule<'ctx>,
    file: DIFile<'ctx>,
    line: u32,
    elements: *[DIImportedEntity<'ctx>],
  ) -> Result<DIImportedEntity<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(module.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raws = match self.imported_elements(elements) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raws.len();
    let pointer = if count == 0usize {
      0usize as *raw mut ffi::LLVMMetadataRef
    } else {
      raws.as_mut_ptr()
    };
    let raw = match ffi::raw_di_builder_imported_module_from_module(
      (*self).raw,
      scope.node.raw_handle(),
      module.node.raw_handle(),
      file.node.raw_handle(),
      line,
      pointer,
      count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIImportedEntity::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates an imported module entity aliasing another imported entity
  /// (requires a compile unit).
  public func imported_module_from_alias(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    imported_entity: DIImportedEntity<'ctx>,
    file: DIFile<'ctx>,
    line: u32,
    elements: *[DIImportedEntity<'ctx>],
  ) -> Result<DIImportedEntity<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(imported_entity.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raws = match self.imported_elements(elements) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raws.len();
    let pointer = if count == 0usize {
      0usize as *raw mut ffi::LLVMMetadataRef
    } else {
      raws.as_mut_ptr()
    };
    let raw = match ffi::raw_di_builder_imported_module_from_alias(
      (*self).raw,
      scope.node.raw_handle(),
      imported_entity.node.raw_handle(),
      file.node.raw_handle(),
      line,
      pointer,
      count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIImportedEntity::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates an imported declaration entity (requires a compile unit).
  ///
  /// `declaration` must be metadata from the builder's context with a
  /// function, type, or global-variable kind; other kinds return
  /// `ErrorKind::InvalidArgument` with
  /// `imported declaration metadata must be a function, type, or variable`.
  public func imported_declaration(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    declaration: Metadata<'ctx>,
    file: DIFile<'ctx>,
    line: u32,
    name: *str,
    elements: *[DIImportedEntity<'ctx>],
  ) -> Result<DIImportedEntity<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if declaration.context().raw_handle() as usize
      != (*self).context.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "metadata belongs to a different LLVM context",
      ));
    }
    if !debug_declaration_kind(declaration.kind().code()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "imported declaration metadata must be a function, type, or variable",
      ));
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raws = match self.imported_elements(elements) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raws.len();
    let pointer = if count == 0usize {
      0usize as *raw mut ffi::LLVMMetadataRef
    } else {
      raws.as_mut_ptr()
    };
    let raw = match ffi::raw_di_builder_imported_declaration(
      (*self).raw,
      scope.node.raw_handle(),
      declaration.raw_handle(),
      file.node.raw_handle(),
      line,
      name,
      pointer,
      count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIImportedEntity::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a debug location (requires a compile unit).
  ///
  /// The scope must be a local scope and `inlined_at` must be a location from
  /// this builder's module or unbound metadata from the same context.
  public func debug_location(
    self: *mut DIBuilder<'m, 'ctx>,
    line: u32,
    column: u32,
    scope: DIScope<'ctx>,
    inlined_at: Option<DILocation<'ctx>>,
  ) -> Result<DILocation<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_local_scope(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let inlined_raw = match inlined_at {
      Option::Some(value) => {
        match self.validate_node(value.node) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        value.node.raw_handle()
      }
      Option::None => 0usize as ffi::LLVMMetadataRef,
    };
    let raw = match ffi::raw_di_builder_create_debug_location(
      (*self).context.raw_handle(),
      line,
      column,
      scope.node.raw_handle(),
      inlined_raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DILocation::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a debug expression from numeric DWARF operations.
  ///
  /// An empty slice creates an empty expression. Operations are copied into a
  /// temporary buffer before LLVM reads them.
  public func expression(
    self: *mut DIBuilder<'m, 'ctx>,
    operations: *[u64],
  ) -> Result<DIExpression<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let count = operations.len();
    let mut raws = match Vec::<u64>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      raws.push(operations[index]);
      index += 1usize;
    }
    let pointer = if count == 0usize {
      0usize as *raw mut u64
    } else {
      raws.as_mut_ptr()
    };
    let raw = match ffi::raw_di_builder_create_expression(
      (*self).raw,
      pointer,
      count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIExpression::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a constant-value debug expression.
  public func constant_value_expression(
    self: *mut DIBuilder<'m, 'ctx>,
    value: u64,
  ) -> Result<DIExpression<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_constant_value_expression(
      (*self).raw,
      value,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIExpression::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a basic debug type.
  ///
  /// Unknown encodings return `ErrorKind::InvalidArgument` with
  /// `type encoding code is not supported`; undefined flag bits return
  /// `ErrorKind::InvalidArgument` with
  /// `debug flags contain unsupported bits`.
  public func basic_type(
    self: *mut DIBuilder<'m, 'ctx>,
    name: *str,
    size_in_bits: u64,
    encoding: TypeEncoding,
    flags: DebugFlags,
  ) -> Result<DIBasicType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let encoding_code = match encoding.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_di_builder_create_basic_type(
      (*self).raw,
      name,
      size_in_bits,
      encoding_code,
      flags.bits(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIBasicType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a subroutine debug type.
  ///
  /// The type array starts with the return type (null for void) followed by
  /// every parameter type. Unknown flags return `ErrorKind::InvalidArgument`
  /// with `debug flags contain unsupported bits`.
  public func subroutine_type(
    self: *mut DIBuilder<'m, 'ctx>,
    file: DIFile<'ctx>,
    return_type: Option<DIType<'ctx>>,
    parameter_types: *[DIType<'ctx>],
    flags: DebugFlags,
  ) -> Result<DISubroutineType<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let parameter_count = parameter_types.len();
    if parameter_count > 4294967294usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many subroutine parameter types",
      ));
    }
    let count = parameter_count + 1usize;
    let mut raws = match Vec::<ffi::LLVMMetadataRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    match return_type {
      Option::Some(value) => {
        match self.validate_node(value.node) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        raws.push(value.node.raw_handle());
      }
      Option::None => {
        raws.push(0usize as ffi::LLVMMetadataRef);
      }
    }
    let mut index = 0usize;
    while index < parameter_count {
      let item = parameter_types[index];
      match self.validate_node(item.node) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      raws.push(item.node.raw_handle());
      index += 1usize;
    }
    let raw = match ffi::raw_di_builder_create_subroutine_type(
      (*self).raw,
      file.node.raw_handle(),
      raws.as_mut_ptr(),
      count,
      flags.bits(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DISubroutineType::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a global variable debug expression (requires a compile unit).
  ///
  /// `declaration` is an optional prior declaration of the same variable.
  public func global_variable_expression(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    linkage_name: *str,
    file: DIFile<'ctx>,
    line: u32,
    ty: DIType<'ctx>,
    local_to_unit: bool,
    expression: DIExpression<'ctx>,
    declaration: Option<DIGlobalVariable<'ctx>>,
    align_in_bits: u32,
  ) -> Result<DIGlobalVariableExpression<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(ty.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(expression.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let declaration_raw = match declaration {
      Option::Some(value) => {
        match self.validate_node(value.node) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
        value.node.raw_handle()
      }
      Option::None => 0usize as ffi::LLVMMetadataRef,
    };
    let raw = match ffi::raw_di_builder_create_global_variable_expression(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      linkage_name,
      file.node.raw_handle(),
      line,
      ty.node.raw_handle(),
      local_to_unit,
      expression.node.raw_handle(),
      declaration_raw,
      align_in_bits,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DIGlobalVariableExpression::from_raw(
      raw,
      (*self).context,
      (*self).owner.raw_handle(),
    )
  }

  /// Creates an automatic local variable (requires a compile unit).
  ///
  /// The scope must be a local scope and must not belong to an already
  /// finalized subprogram.
  public func auto_variable(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    ty: DIType<'ctx>,
    always_preserve: bool,
    flags: DebugFlags,
    align_in_bits: u32,
  ) -> Result<DILocalVariable<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_local_scope(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(ty.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.check_scope_not_finalized(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_auto_variable(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      ty.node.raw_handle(),
      always_preserve,
      flags.bits(),
      align_in_bits,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DILocalVariable::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a parameter variable (requires a compile unit).
  ///
  /// `scope` must be a `DISubprogram`; another scope kind returns
  /// `ErrorKind::InvalidArgument` with
  /// `parameter variable requires a subprogram scope`. `arg_no` is one-based;
  /// zero returns `ErrorKind::InvalidArgument` with
  /// `parameter argument number must be at least 1`. A finalized subprogram
  /// returns `ErrorKind::InvalidArgument` with
  /// `subprogram is already finalized`.
  public func parameter_variable(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    arg_no: u32,
    file: DIFile<'ctx>,
    line: u32,
    ty: DIType<'ctx>,
    always_preserve: bool,
    flags: DebugFlags,
  ) -> Result<DILocalVariable<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if scope.node.kind_code() != 17u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "parameter variable requires a subprogram scope",
      ));
    }
    if arg_no < 1u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "parameter argument number must be at least 1",
      ));
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(ty.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.check_scope_not_finalized(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_parameter_variable(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      arg_no,
      file.node.raw_handle(),
      line,
      ty.node.raw_handle(),
      always_preserve,
      flags.bits(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DILocalVariable::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  /// Creates a debug label (requires a compile unit).
  public func label(
    self: *mut DIBuilder<'m, 'ctx>,
    scope: DIScope<'ctx>,
    name: *str,
    file: DIFile<'ctx>,
    line: u32,
    always_preserve: bool,
  ) -> Result<DILabel<'ctx>, Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_local_scope(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(file.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.check_scope_not_finalized(scope.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_builder_create_label(
      (*self).raw,
      scope.node.raw_handle(),
      name,
      file.node.raw_handle(),
      line,
      always_preserve,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DILabel::from_raw(raw, (*self).context, (*self).owner.raw_handle())
  }

  internal func validate_record_value(
    self: *DIBuilder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
  ) -> Result<ffi::LLVMValueRef, Error> {
    match value.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if value.raw_owner_module().raw_handle() as usize
      != (*self).owner.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    match value.raw_handle() {
      Result::Ok(raw) => Result::Ok(raw),
      Result::Err(error) => Result::Err(error),
    }
  }

  internal func validate_record_instruction(
    self: *DIBuilder<'m, 'ctx>,
    instruction: InstructionValue<'m, 'ctx>,
  ) -> Result<ffi::LLVMValueRef, Error> {
    match instruction.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if instruction.raw_owner_module().raw_handle() as usize
      != (*self).owner.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "instruction belongs to a different LLVM module",
      ));
    }
    Result::Ok(instruction.raw_handle())
  }

  internal func validate_record_block(
    self: *DIBuilder<'m, 'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<ffi::LLVMBasicBlockRef, Error> {
    match block.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if block.raw_owner_module().raw_handle() as usize
      != (*self).owner.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "basic block belongs to a different LLVM module",
      ));
    }
    Result::Ok(block.raw_handle())
  }

  internal func validate_record_location(
    self: *DIBuilder<'m, 'ctx>,
    location: DILocation<'ctx>,
  ) -> Result<ffi::LLVMMetadataRef, Error> {
    match self.validate_node(location.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok(location.node.raw_handle())
  }

  /// Inserts a `#dbg_declare` record before `before` (requires a compile
  /// unit).
  ///
  /// All metadata must belong to this builder's module; `storage` and
  /// `before` must belong to the module and be current handles.
  public func insert_declare_before(
    self: *mut DIBuilder<'m, 'ctx>,
    storage: Value<'m, 'ctx>,
    variable: DILocalVariable<'ctx>,
    expression: DIExpression<'ctx>,
    location: DILocation<'ctx>,
    before: InstructionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let storage_raw = match self.validate_record_value(storage) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let before_raw = match self.validate_record_instruction(before) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match self.validate_node(variable.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(expression.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let location_raw = match self.validate_record_location(location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_di_builder_insert_declare_before(
      (*self).raw,
      storage_raw,
      variable.node.raw_handle(),
      expression.node.raw_handle(),
      location_raw,
      before_raw,
    )
  }

  /// Inserts a `#dbg_declare` record at the end of `block` (before its
  /// terminator when present; requires a compile unit).
  public func insert_declare_at_end(
    self: *mut DIBuilder<'m, 'ctx>,
    storage: Value<'m, 'ctx>,
    variable: DILocalVariable<'ctx>,
    expression: DIExpression<'ctx>,
    location: DILocation<'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let storage_raw = match self.validate_record_value(storage) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let block_raw = match self.validate_record_block(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match self.validate_node(variable.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(expression.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let location_raw = match self.validate_record_location(location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_di_builder_insert_declare_at_end(
      (*self).raw,
      storage_raw,
      variable.node.raw_handle(),
      expression.node.raw_handle(),
      location_raw,
      block_raw,
    )
  }

  /// Inserts a `#dbg_value` record before `before` (requires a compile unit).
  public func insert_dbg_value_before(
    self: *mut DIBuilder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    variable: DILocalVariable<'ctx>,
    expression: DIExpression<'ctx>,
    location: DILocation<'ctx>,
    before: InstructionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let value_raw = match self.validate_record_value(value) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let before_raw = match self.validate_record_instruction(before) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match self.validate_node(variable.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(expression.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let location_raw = match self.validate_record_location(location) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_di_builder_insert_dbg_value_before(
      (*self).raw,
      value_raw,
      variable.node.raw_handle(),
      expression.node.raw_handle(),
      location_raw,
      before_raw,
    )
  }

  /// Inserts a `#dbg_value` record at the end of `block` (before its
  /// terminator when present; requires a compile unit).
  public func insert_dbg_value_at_end(
    self: *mut DIBuilder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    variable: DILocalVariable<'ctx>,
    expression: DIExpression<'ctx>,
    location: DILocation<'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let value_raw = match self.validate_record_value(value) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let block_raw = match self.validate_record_block(block) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match self.validate_node(variable.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(expression.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let location_raw = match self.validate_record_location(location) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_di_builder_insert_dbg_value_at_end(
      (*self).raw,
      value_raw,
      variable.node.raw_handle(),
      expression.node.raw_handle(),
      location_raw,
      block_raw,
    )
  }

  /// Inserts a `#dbg_label` record before `before` (requires a compile unit).
  public func insert_label_before(
    self: *mut DIBuilder<'m, 'ctx>,
    label: DILabel<'ctx>,
    location: DILocation<'ctx>,
    before: InstructionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(label.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let location_raw = match self.validate_record_location(location) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let before_raw = match self.validate_record_instruction(before) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_di_builder_insert_label_before(
      (*self).raw,
      label.node.raw_handle(),
      location_raw,
      before_raw,
    )
  }

  /// Inserts a `#dbg_label` record at the end of `block` (before its
  /// terminator when present; requires a compile unit).
  public func insert_label_at_end(
    self: *mut DIBuilder<'m, 'ctx>,
    label: DILabel<'ctx>,
    location: DILocation<'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    match self.require_active() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.require_compile_unit() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match self.validate_node(label.node) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let location_raw = match self.validate_record_location(location) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let block_raw = match self.validate_record_block(block) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_di_builder_insert_label_at_end(
      (*self).raw,
      label.node.raw_handle(),
      location_raw,
      block_raw,
    )
  }
}
