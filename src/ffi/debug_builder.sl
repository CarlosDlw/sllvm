//! Internal DIBuilder lifecycle, debug metadata constructors, and debug-record
//! insertion wrappers.
//!
//! Every wrapper validates handles, metadata kinds, enum codes, and string
//! arguments before calling LLVM. Strings use `to_c_string` so interior NUL
//! bytes are rejected as `ErrorKind::NulInString`; LLVM allocation failures
//! become `ErrorKind::AllocationFailed`.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

// Metadata kind codes used by the debug APIs.
const DI_KIND_DI_BASIC_TYPE: u32 = 11u32;
const DI_KIND_DI_DERIVED_TYPE: u32 = 12u32;
const DI_KIND_DI_COMPOSITE_TYPE: u32 = 13u32;
const DI_KIND_DI_SUBROUTINE_TYPE: u32 = 14u32;
const DI_KIND_DI_FILE: u32 = 15u32;
const DI_KIND_DI_COMPILE_UNIT: u32 = 16u32;
const DI_KIND_DI_SUBPROGRAM: u32 = 17u32;
const DI_KIND_DI_LEXICAL_BLOCK: u32 = 18u32;
const DI_KIND_DI_LEXICAL_BLOCK_FILE: u32 = 19u32;
const DI_KIND_DI_NAMESPACE: u32 = 20u32;
const DI_KIND_DI_MODULE: u32 = 21u32;
const DI_KIND_DI_GLOBAL_VARIABLE: u32 = 24u32;
const DI_KIND_DI_LOCAL_VARIABLE: u32 = 25u32;
const DI_KIND_DI_IMPORTED_ENTITY: u32 = 28u32;
const DI_KIND_DI_STRING_TYPE: u32 = 32u32;
const DI_KIND_DI_SUBRANGE_TYPE: u32 = 36u32;
const DI_KIND_DI_FIXED_POINT_TYPE: u32 = 37u32;

const DI_KIND_DI_EXPRESSION: u32 = 6u32;
const DI_KIND_DI_LOCATION: u32 = 5u32;
const DI_KIND_DI_GLOBAL_VARIABLE_EXPRESSION: u32 = 7u32;

const DEBUG_FLAG_UNSUPPORTED_MASK: u32 = 0x80200000u32;

func debug_bool(value: bool) -> LLVMBool {
  if value {
    return 1;
  }
  0
}

/// Requires a non-null DIBuilder handle.
func require_di_builder(builder: LLVMDIBuilderRef) -> Result<(), Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(())
}

/// Requires a non-null metadata handle and returns its metadata kind.
func require_di_metadata_kind(metadata: LLVMMetadataRef) -> Result<u32, Error> {
  match require_metadata_handle(metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(raw_metadata_kind(metadata))
}

/// Requires `metadata` to have the exact kind `expected`; `label` is the
/// developer-facing kind name in the error message.
func require_di_kind(
  metadata: LLVMMetadataRef,
  expected: u32,
  label: *str,
) -> Result<(), Error> {
  let kind = match require_di_metadata_kind(metadata) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != expected {
    let message = format!("metadata is not a {}", label);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(())
}

/// Reports whether `kind` is a debug scope kind accepted as a parent scope.
func debug_kind_is_scope(kind: u32) -> bool {
  kind == DI_KIND_DI_BASIC_TYPE
    || kind == DI_KIND_DI_DERIVED_TYPE
    || kind == DI_KIND_DI_COMPOSITE_TYPE
    || kind == DI_KIND_DI_SUBROUTINE_TYPE
    || kind == DI_KIND_DI_FILE
    || kind == DI_KIND_DI_COMPILE_UNIT
    || kind == DI_KIND_DI_SUBPROGRAM
    || kind == DI_KIND_DI_LEXICAL_BLOCK
    || kind == DI_KIND_DI_LEXICAL_BLOCK_FILE
    || kind == DI_KIND_DI_NAMESPACE
    || kind == DI_KIND_DI_MODULE
    || kind == DI_KIND_DI_STRING_TYPE
    || kind == DI_KIND_DI_SUBRANGE_TYPE
    || kind == DI_KIND_DI_FIXED_POINT_TYPE
}

/// Reports whether `kind` is a local debug scope for lexical blocks,
/// variables, labels, and debug locations.
func debug_kind_is_local_scope(kind: u32) -> bool {
  kind == DI_KIND_DI_SUBPROGRAM
    || kind == DI_KIND_DI_LEXICAL_BLOCK
    || kind == DI_KIND_DI_LEXICAL_BLOCK_FILE
}

/// Reports whether `kind` is a debug type kind.
func debug_kind_is_type(kind: u32) -> bool {
  kind == DI_KIND_DI_BASIC_TYPE
    || kind == DI_KIND_DI_DERIVED_TYPE
    || kind == DI_KIND_DI_COMPOSITE_TYPE
    || kind == DI_KIND_DI_SUBROUTINE_TYPE
    || kind == DI_KIND_DI_STRING_TYPE
    || kind == DI_KIND_DI_SUBRANGE_TYPE
    || kind == DI_KIND_DI_FIXED_POINT_TYPE
}

/// Requires a debug scope metadata handle.
func require_di_scope(metadata: LLVMMetadataRef) -> Result<(), Error> {
  let kind = match require_di_metadata_kind(metadata) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !debug_kind_is_scope(kind) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a debug scope",
    ));
  }
  Result::Ok(())
}

/// Requires a local debug scope metadata handle.
func require_di_local_scope(metadata: LLVMMetadataRef) -> Result<(), Error> {
  let kind = match require_di_metadata_kind(metadata) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !debug_kind_is_local_scope(kind) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a local debug scope",
    ));
  }
  Result::Ok(())
}

/// Requires a debug type metadata handle.
func require_di_type(metadata: LLVMMetadataRef) -> Result<(), Error> {
  let kind = match require_di_metadata_kind(metadata) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !debug_kind_is_type(kind) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a debug type",
    ));
  }
  Result::Ok(())
}

/// Requires a debug location metadata handle or null.
func require_di_location_or_null(metadata: LLVMMetadataRef) -> Result<(), Error> {
  if metadata.is_null() {
    return Result::Ok(());
  }
  require_di_kind(metadata, DI_KIND_DI_LOCATION, "DILocation")
}

/// Requires flags to use only defined LLVM debug-flag bits.
func require_debug_flags(flags: u32) -> Result<(), Error> {
  if (flags & DEBUG_FLAG_UNSUPPORTED_MASK) != 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug flags contain unsupported bits",
    ));
  }
  Result::Ok(())
}

/// Creates a DIBuilder that allows unresolved nodes until finalization.
internal func raw_create_di_builder(
  module: LLVMModuleRef,
) -> Result<LLVMDIBuilderRef, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live and owns its context.
  let builder = unsafe { LLVMCreateDIBuilder(module) };
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(builder)
}

/// Creates a DIBuilder that disallows unresolved nodes.
internal func raw_create_di_builder_disallow_unresolved(
  module: LLVMModuleRef,
) -> Result<LLVMDIBuilderRef, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live and owns its context.
  let builder = unsafe { LLVMCreateDIBuilderDisallowUnresolved(module) };
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(builder)
}

/// Disposes a DIBuilder; null is ignored defensively.
internal func raw_dispose_di_builder(builder: LLVMDIBuilderRef) {
  if !builder.is_null() {
    // The public wrapper owns the builder and disposes it once after
    // finalization.
    unsafe { LLVMDisposeDIBuilder(builder); }
  }
}

/// Finalizes all deferred debug metadata in `builder`.
internal func raw_finalize_di_builder(
  builder: LLVMDIBuilderRef,
) -> Result<(), Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The builder is live.
  unsafe { LLVMDIBuilderFinalize(builder); }
  Result::Ok(())
}

/// Finalizes one subprogram in `builder`.
internal func raw_finalize_di_subprogram(
  builder: LLVMDIBuilderRef,
  subprogram: LLVMMetadataRef,
) -> Result<(), Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(subprogram, DI_KIND_DI_SUBPROGRAM, "DISubprogram") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Both handles are live and the subprogram is a DISubprogram.
  unsafe { LLVMDIBuilderFinalizeSubprogram(builder, subprogram); }
  Result::Ok(())
}

/// Creates a debug file descriptor.
internal func raw_di_builder_create_file(
  builder: LLVMDIBuilderRef,
  filename: *str,
  directory: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_filename = match to_c_string(filename) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_directory = match to_c_string(directory) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // Both C strings keep their buffers alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateFile(
      builder,
      c_filename.as_c_char_ptr(),
      c_filename.len() as size_t,
      c_directory.as_c_char_ptr(),
      c_directory.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug file descriptor with checksum and embedded source.
internal func raw_di_builder_create_file_with_checksum(
  builder: LLVMDIBuilderRef,
  filename: *str,
  directory: *str,
  checksum_kind: u32,
  checksum: *str,
  source: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if checksum_kind > 2u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "checksum kind code is not supported",
    ));
  }
  let c_filename = match to_c_string(filename) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_directory = match to_c_string(directory) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_checksum = match to_c_string(checksum) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_source = match to_c_string(source) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // All C strings keep their buffers alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateFileWithChecksum(
      builder,
      c_filename.as_c_char_ptr(),
      c_filename.len() as size_t,
      c_directory.as_c_char_ptr(),
      c_directory.len() as size_t,
      checksum_kind,
      c_checksum.as_c_char_ptr(),
      c_checksum.len() as size_t,
      c_source.as_c_char_ptr(),
      c_source.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a compile unit.
internal func raw_di_builder_create_compile_unit(
  builder: LLVMDIBuilderRef,
  language: u32,
  file: LLVMMetadataRef,
  producer: *str,
  is_optimized: bool,
  flags: *str,
  runtime_version: u32,
  split_name: *str,
  emission_kind: u32,
  dwo_id: u32,
  split_debug_inlining: bool,
  debug_info_for_profiling: bool,
  sys_root: *str,
  sdk: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if language > 62u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "DWARF source language code is not supported",
    ));
  }
  if emission_kind > 2u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "DWARF emission kind code is not supported",
    ));
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_producer = match to_c_string(producer) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_flags = match to_c_string(flags) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_split_name = match to_c_string(split_name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_sys_root = match to_c_string(sys_root) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_sdk = match to_c_string(sdk) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // All C strings keep their buffers alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateCompileUnit(
      builder,
      language,
      file,
      c_producer.as_c_char_ptr(),
      c_producer.len() as size_t,
      debug_bool(is_optimized),
      c_flags.as_c_char_ptr(),
      c_flags.len() as size_t,
      runtime_version,
      c_split_name.as_c_char_ptr(),
      c_split_name.len() as size_t,
      emission_kind,
      dwo_id,
      debug_bool(split_debug_inlining),
      debug_bool(debug_info_for_profiling),
      c_sys_root.as_c_char_ptr(),
      c_sys_root.len() as size_t,
      c_sdk.as_c_char_ptr(),
      c_sdk.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug module descriptor.
internal func raw_di_builder_create_module(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  config_macros: *str,
  include_path: *str,
  api_notes_file: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_config_macros = match to_c_string(config_macros) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_include_path = match to_c_string(include_path) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_api_notes_file = match to_c_string(api_notes_file) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // All C strings keep their buffers alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateModule(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      c_config_macros.as_c_char_ptr(),
      c_config_macros.len() as size_t,
      c_include_path.as_c_char_ptr(),
      c_include_path.len() as size_t,
      c_api_notes_file.as_c_char_ptr(),
      c_api_notes_file.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug namespace descriptor.
internal func raw_di_builder_create_namespace(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  export_symbols: bool,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The C string keeps its buffer alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateNameSpace(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      debug_bool(export_symbols),
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug subprogram descriptor.
internal func raw_di_builder_create_function(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  linkage_name: *str,
  file: LLVMMetadataRef,
  line: u32,
  ty: LLVMMetadataRef,
  is_local_to_unit: bool,
  is_definition: bool,
  scope_line: u32,
  flags: u32,
  is_optimized: bool,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(
    ty,
    DI_KIND_DI_SUBROUTINE_TYPE,
    "DISubroutineType",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_linkage = match to_c_string(linkage_name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // Both C strings keep their buffers alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateFunction(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      c_linkage.as_c_char_ptr(),
      c_linkage.len() as size_t,
      file,
      line,
      ty,
      debug_bool(is_local_to_unit),
      debug_bool(is_definition),
      scope_line,
      flags,
      debug_bool(is_optimized),
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a lexical block descriptor.
internal func raw_di_builder_create_lexical_block(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  file: LLVMMetadataRef,
  line: u32,
  column: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_local_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The builder, local scope, and file are live and validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateLexicalBlock(builder, scope, file, line, column)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a lexical block file descriptor.
internal func raw_di_builder_create_lexical_block_file(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  file: LLVMMetadataRef,
  discriminator: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_local_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The builder, local scope, and file are live and validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateLexicalBlockFile(builder, scope, file, discriminator)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Validates an imported-entity element array and returns its count.
func require_di_imported_elements(
  elements: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<u32, Error> {
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many imported entity elements",
    ));
  }
  if count > 0usize && elements.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "imported entity element array is null",
    ));
  }
  let slice: *[LLVMMetadataRef] = unsafe {
    raw_view((elements as *raw LLVMMetadataRef).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    let element = slice[index];
    match require_di_kind(
      element,
      DI_KIND_DI_IMPORTED_ENTITY,
      "DIImportedEntity",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    index += 1usize;
  }
  Result::Ok(count as u32)
}

/// Creates an imported module entity from a namespace.
internal func raw_di_builder_imported_module_from_namespace(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  namespace: LLVMMetadataRef,
  file: LLVMMetadataRef,
  line: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(namespace, DI_KIND_DI_NAMESPACE, "DINamespace") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // All handles are live and validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateImportedModuleFromNamespace(
      builder,
      scope,
      namespace,
      file,
      line,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an imported module entity aliasing another imported entity.
internal func raw_di_builder_imported_module_from_alias(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  imported_entity: LLVMMetadataRef,
  file: LLVMMetadataRef,
  line: u32,
  elements: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(
    imported_entity,
    DI_KIND_DI_IMPORTED_ENTITY,
    "DIImportedEntity",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let element_count = match require_di_imported_elements(elements, count) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // All handles and elements are live and validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateImportedModuleFromAlias(
      builder,
      scope,
      imported_entity,
      file,
      line,
      elements,
      element_count,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an imported module entity from another module.
internal func raw_di_builder_imported_module_from_module(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  module_metadata: LLVMMetadataRef,
  file: LLVMMetadataRef,
  line: u32,
  elements: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(module_metadata, DI_KIND_DI_MODULE, "DIModule") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let element_count = match require_di_imported_elements(elements, count) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // All handles and elements are live and validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateImportedModuleFromModule(
      builder,
      scope,
      module_metadata,
      file,
      line,
      elements,
      element_count,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Reports whether `kind` can be the entity of an imported declaration.
func debug_kind_is_declaration(kind: u32) -> bool {
  kind == DI_KIND_DI_SUBPROGRAM
    || kind == DI_KIND_DI_GLOBAL_VARIABLE
    || debug_kind_is_type(kind)
}

/// Creates an imported declaration entity.
internal func raw_di_builder_imported_declaration(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  decl: LLVMMetadataRef,
  file: LLVMMetadataRef,
  line: u32,
  name: *str,
  elements: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let decl_kind = match require_di_metadata_kind(decl) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !debug_kind_is_declaration(decl_kind) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "imported declaration metadata must be a function, type, or variable",
    ));
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let element_count = match require_di_imported_elements(elements, count) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // All handles, elements, and C string are live and validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateImportedDeclaration(
      builder,
      scope,
      decl,
      file,
      line,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      elements,
      element_count,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug location.
internal func raw_di_builder_create_debug_location(
  context: LLVMContextRef,
  line: u32,
  column: u32,
  scope: LLVMMetadataRef,
  inlined_at: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_di_local_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_location_or_null(inlined_at) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The context, scope, and optional inlined-at location are live and
  // validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateDebugLocation(
      context,
      line,
      column,
      scope,
      inlined_at,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug expression from numeric DWARF operations.
internal func raw_di_builder_create_expression(
  builder: LLVMDIBuilderRef,
  operations: *raw mut u64,
  count: usize,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many expression operations",
    ));
  }
  if count > 0usize && operations.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "expression operation array is null",
    ));
  }
  // The array holds `count` operations or is null when count is zero.
  let metadata = unsafe {
    LLVMDIBuilderCreateExpression(builder, operations, count as size_t)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a constant-value debug expression.
internal func raw_di_builder_create_constant_value_expression(
  builder: LLVMDIBuilderRef,
  value: u64,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The builder is live.
  let metadata = unsafe {
    LLVMDIBuilderCreateConstantValueExpression(builder, value)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a basic debug type.
internal func raw_di_builder_create_basic_type(
  builder: LLVMDIBuilderRef,
  name: *str,
  size_in_bits: u64,
  encoding: u32,
  flags: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if encoding > 18u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type encoding code is not supported",
    ));
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The C string keeps its buffer alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateBasicType(
      builder,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      size_in_bits,
      encoding,
      flags,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a subroutine debug type from a raw type array.
///
/// Index zero is the return type and may be null for a void return. Parameter
/// entries from index one onward must be non-null debug types.
internal func raw_di_builder_create_subroutine_type(
  builder: LLVMDIBuilderRef,
  file: LLVMMetadataRef,
  parameter_types: *raw mut LLVMMetadataRef,
  count: usize,
  flags: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many subroutine parameter types",
    ));
  }
  if count > 0usize && parameter_types.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "subroutine parameter type array is null",
    ));
  }
  let slice: *[LLVMMetadataRef] = unsafe {
    raw_view((parameter_types as *raw LLVMMetadataRef).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    let entry = slice[index];
    if index == 0usize {
      if !entry.is_null() {
        match require_di_type(entry) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
      }
    } else {
      if entry.is_null() {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "subroutine parameter type must not be null",
        ));
      }
      match require_di_type(entry) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
    }
    index += 1usize;
  }
  // The builder, file, and type array are live and validated.
  let metadata = unsafe {
    LLVMDIBuilderCreateSubroutineType(
      builder,
      file,
      parameter_types,
      count as c_uint,
      flags,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a global variable debug expression.
internal func raw_di_builder_create_global_variable_expression(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  linkage_name: *str,
  file: LLVMMetadataRef,
  line: u32,
  ty: LLVMMetadataRef,
  local_to_unit: bool,
  expression: LLVMMetadataRef,
  declaration: LLVMMetadataRef,
  align_in_bits: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(
    expression,
    DI_KIND_DI_EXPRESSION,
    "DIExpression",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !declaration.is_null() {
    match require_di_kind(
      declaration,
      DI_KIND_DI_GLOBAL_VARIABLE,
      "DIGlobalVariable",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_linkage = match to_c_string(linkage_name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // Both C strings keep their buffers alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateGlobalVariableExpression(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      c_linkage.as_c_char_ptr(),
      c_linkage.len() as size_t,
      file,
      line,
      ty,
      debug_bool(local_to_unit),
      expression,
      declaration,
      align_in_bits,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an automatic local variable.
internal func raw_di_builder_create_auto_variable(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  ty: LLVMMetadataRef,
  always_preserve: bool,
  flags: u32,
  align_in_bits: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_local_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The C string keeps its buffer alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateAutoVariable(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line,
      ty,
      debug_bool(always_preserve),
      flags,
      align_in_bits,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a parameter variable.
internal func raw_di_builder_create_parameter_variable(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  arg_no: u32,
  file: LLVMMetadataRef,
  line: u32,
  ty: LLVMMetadataRef,
  always_preserve: bool,
  flags: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if arg_no < 1u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "parameter argument number must be at least 1",
    ));
  }
  match require_di_local_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The C string keeps its buffer alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateParameterVariable(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      arg_no,
      file,
      line,
      ty,
      debug_bool(always_preserve),
      flags,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug label.
internal func raw_di_builder_create_label(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  always_preserve: bool,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_local_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The C string keeps its buffer alive for this call.
  let metadata = unsafe {
    LLVMDIBuilderCreateLabel(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line,
      debug_bool(always_preserve),
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Validates the common operands of debug-record insertion.
func require_di_record_operands(
  builder: LLVMDIBuilderRef,
  value: LLVMValueRef,
  variable: LLVMMetadataRef,
  expression: LLVMMetadataRef,
  location: LLVMMetadataRef,
) -> Result<(), Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_di_kind(
    variable,
    DI_KIND_DI_LOCAL_VARIABLE,
    "DILocalVariable",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(expression, DI_KIND_DI_EXPRESSION, "DIExpression") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(())
}

/// Inserts a declare debug record before `before`.
internal func raw_di_builder_insert_declare_before(
  builder: LLVMDIBuilderRef,
  storage: LLVMValueRef,
  variable: LLVMMetadataRef,
  expression: LLVMMetadataRef,
  location: LLVMMetadataRef,
  before: LLVMValueRef,
) -> Result<(), Error> {
  match require_di_record_operands(
    builder,
    storage,
    variable,
    expression,
    location,
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if before.is_null() || !raw_value_is_instruction(before) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "insertion reference value is not an instruction",
    ));
  }
  // All handles are live; LLVM returns a borrowed debug record or null.
  let record = unsafe {
    LLVMDIBuilderInsertDeclareRecordBefore(
      builder,
      storage,
      variable,
      expression,
      location,
      before,
    )
  };
  if record.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(())
}

/// Inserts a declare debug record at the end of `block`.
///
/// LLVM 23.1 inserts `AtEnd` records after an existing terminator in some
/// cases; when the block already has a terminator this wrapper inserts before
/// that terminator explicitly.
internal func raw_di_builder_insert_declare_at_end(
  builder: LLVMDIBuilderRef,
  storage: LLVMValueRef,
  variable: LLVMMetadataRef,
  expression: LLVMMetadataRef,
  location: LLVMMetadataRef,
  block: LLVMBasicBlockRef,
) -> Result<(), Error> {
  match require_di_record_operands(
    builder,
    storage,
    variable,
    expression,
    location,
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let terminator = match raw_block_terminator(block) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let record = match terminator {
    Option::Some(instruction) => unsafe {
      LLVMDIBuilderInsertDeclareRecordBefore(
        builder,
        storage,
        variable,
        expression,
        location,
        instruction,
      )
    },
    Option::None => unsafe {
      LLVMDIBuilderInsertDeclareRecordAtEnd(
        builder,
        storage,
        variable,
        expression,
        location,
        block,
      )
    },
  };
  if record.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(())
}

/// Inserts a debug-value record before `before`.
internal func raw_di_builder_insert_dbg_value_before(
  builder: LLVMDIBuilderRef,
  value: LLVMValueRef,
  variable: LLVMMetadataRef,
  expression: LLVMMetadataRef,
  location: LLVMMetadataRef,
  before: LLVMValueRef,
) -> Result<(), Error> {
  match require_di_record_operands(
    builder,
    value,
    variable,
    expression,
    location,
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if before.is_null() || !raw_value_is_instruction(before) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "insertion reference value is not an instruction",
    ));
  }
  // All handles are live; LLVM returns a borrowed debug record or null.
  let record = unsafe {
    LLVMDIBuilderInsertDbgValueRecordBefore(
      builder,
      value,
      variable,
      expression,
      location,
      before,
    )
  };
  if record.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(())
}

/// Inserts a debug-value record at the end of `block`.
internal func raw_di_builder_insert_dbg_value_at_end(
  builder: LLVMDIBuilderRef,
  value: LLVMValueRef,
  variable: LLVMMetadataRef,
  expression: LLVMMetadataRef,
  location: LLVMMetadataRef,
  block: LLVMBasicBlockRef,
) -> Result<(), Error> {
  match require_di_record_operands(
    builder,
    value,
    variable,
    expression,
    location,
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let terminator = match raw_block_terminator(block) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let record = match terminator {
    Option::Some(instruction) => unsafe {
      LLVMDIBuilderInsertDbgValueRecordBefore(
        builder,
        value,
        variable,
        expression,
        location,
        instruction,
      )
    },
    Option::None => unsafe {
      LLVMDIBuilderInsertDbgValueRecordAtEnd(
        builder,
        value,
        variable,
        expression,
        location,
        block,
      )
    },
  };
  if record.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(())
}

/// Inserts a label debug record before `before`.
internal func raw_di_builder_insert_label_before(
  builder: LLVMDIBuilderRef,
  label: LLVMMetadataRef,
  location: LLVMMetadataRef,
  before: LLVMValueRef,
) -> Result<(), Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(label, 26u32, "DILabel") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if before.is_null() || !raw_value_is_instruction(before) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "insertion reference value is not an instruction",
    ));
  }
  // All handles are live; LLVM returns a borrowed debug record or null.
  let record = unsafe {
    LLVMDIBuilderInsertLabelBefore(builder, label, location, before)
  };
  if record.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(())
}

/// Inserts a label debug record at the end of `block`.
internal func raw_di_builder_insert_label_at_end(
  builder: LLVMDIBuilderRef,
  label: LLVMMetadataRef,
  location: LLVMMetadataRef,
  block: LLVMBasicBlockRef,
) -> Result<(), Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(label, 26u32, "DILabel") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(location, DI_KIND_DI_LOCATION, "DILocation") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if block.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let terminator = match raw_block_terminator(block) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let record = match terminator {
    Option::Some(instruction) => unsafe {
      LLVMDIBuilderInsertLabelBefore(builder, label, location, instruction)
    },
    Option::None => unsafe {
      LLVMDIBuilderInsertLabelAtEnd(builder, label, location, block)
    },
  };
  if record.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(())
}
