//! Debug scopes: files, compile units, subprograms, lexical blocks,
//! namespaces, modules, and imported entities.

module debug;

use context::Context;
use enums::DWARFEmissionKind;
use enums::DWARFSourceLanguage;
use enums::DebugFlags;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// Returns a nullable scope operand from a parent debug node.
func debug_scope_operand<'ctx>(
  owner: *'ctx Context,
  parent: DebugNode,
  index: usize,
) -> Result<Option<DIScope<'ctx>>, Error> {
  let raw_operand = match ffi::raw_di_metadata_operand(
    parent.context_handle(),
    parent.raw_handle(),
    index,
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw_operand {
    Option::None => Result::Ok(Option::None),
    Option::Some(raw) => {
      let kind = ffi::raw_metadata_kind(raw);
      if !debug_scope_kind(kind) {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "metadata is not a debug scope",
        ));
      }
      let child = match debug_node_child_any(parent, raw) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      Result::Ok(Option::Some(DIScope::from_node(child, owner)))
    }
  }
}

/// Returns a nullable file operand from a parent debug node.
func debug_file_operand<'ctx>(
  owner: *'ctx Context,
  parent: DebugNode,
  index: usize,
) -> Result<Option<DIFile<'ctx>>, Error> {
  let child = match debug_child_operand_ref(parent, index) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match child {
    Option::None => Result::Ok(Option::None),
    Option::Some(node) => {
      if node.kind_code() != 15u32 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "metadata is not a DIFile",
        ));
      }
      Result::Ok(Option::Some(DIFile::from_node(node, owner)))
    }
  }
}

/// Generic debug scope handle.
public struct DIScope<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIScope<'ctx> {}

impl<'ctx> Clone for DIScope<'ctx> {
  func clone(self: *DIScope<'ctx>) -> DIScope<'ctx> {
    *self
  }
}

impl<'ctx> DIScope<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIScope<'ctx> {
    DIScope { node: node, owner: owner }
  }

  /// Wraps generic metadata that must be a debug scope.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIScope<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_scope_metadata(metadata) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIScope { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIScope<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(self: *DIScope<'ctx>) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same metadata entity.
  public func is_same(self: *DIScope<'ctx>, other: DIScope<'ctx>) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the file associated with this scope, if any.
  public func file(
    self: *DIScope<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    if (*self).node.kind_code() == 15u32 {
      return Result::Ok(Option::Some(DIFile::from_node((*self).node, (*self).owner)));
    }
    let raw_file = match ffi::raw_di_scope_file((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw_file {
      Option::None => Result::Ok(Option::None),
      Option::Some(raw) => {
        let child = match debug_node_child(
          (*self).node,
          raw,
          15u32,
          "DIFile",
        ) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(DIFile::from_node(child, (*self).owner)))
      }
    }
  }

  /// Returns this scope's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIScope<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug source file descriptor.
public struct DIFile<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIFile<'ctx> {}

impl<'ctx> Clone for DIFile<'ctx> {
  func clone(self: *DIFile<'ctx>) -> DIFile<'ctx> {
    *self
  }
}

impl<'ctx> DIFile<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIFile<'ctx> {
    DIFile { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIFile<'ctx>, Error> {
    let node = match debug_node_from_raw(raw, owner, module, 15u32, "DIFile") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIFile { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIFile`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIFile<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 15u32, "DIFile") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIFile { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIFile<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(self: *DIFile<'ctx>) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same file.
  public func is_same(self: *DIFile<'ctx>, other: DIFile<'ctx>) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the file directory.
  public func directory(self: *DIFile<'ctx>) -> Result<String, Error> {
    ffi::raw_di_file_directory((*self).node.raw_handle())
  }

  /// Returns the file name.
  public func filename(self: *DIFile<'ctx>) -> Result<String, Error> {
    ffi::raw_di_file_filename((*self).node.raw_handle())
  }

  /// Returns the embedded source text (empty when no source was embedded).
  public func source(self: *DIFile<'ctx>) -> Result<String, Error> {
    ffi::raw_di_file_source((*self).node.raw_handle())
  }

  /// Returns this file as a generic debug scope.
  public func as_scope(self: *DIFile<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this file's metadata text as LLVM prints it.
  public func print_to_string(self: *DIFile<'ctx>) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug compile unit.
public struct DICompileUnit<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DICompileUnit<'ctx> {}

impl<'ctx> Clone for DICompileUnit<'ctx> {
  func clone(self: *DICompileUnit<'ctx>) -> DICompileUnit<'ctx> {
    *self
  }
}

impl<'ctx> DICompileUnit<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DICompileUnit<'ctx> {
    DICompileUnit { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DICompileUnit<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      16u32,
      "DICompileUnit",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DICompileUnit { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DICompileUnit`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DICompileUnit<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 16u32, "DICompileUnit") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DICompileUnit { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DICompileUnit<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DICompileUnit<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same compile unit.
  public func is_same(
    self: *DICompileUnit<'ctx>,
    other: DICompileUnit<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the main source file of the compile unit.
  public func file(
    self: *DICompileUnit<'ctx>,
  ) -> Result<DIFile<'ctx>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      0usize,
      15u32,
      "DIFile",
    ) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "compile unit has no file",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIFile::from_node(child, (*self).owner))
  }

  /// Returns the source language.
  public func language(
    self: *DICompileUnit<'ctx>,
  ) -> Result<DWARFSourceLanguage, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_required_field(&text, "DICompileUnit", "language") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DWARFSourceLanguage::from_ir_name(raw.as_str())
  }

  /// Returns the producer string.
  public func producer(self: *DICompileUnit<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let value = match debug_string_field(&text, "DICompileUnit", "producer") {
      Result::Ok(Option::Some(item)) => item,
      Result::Ok(Option::None) => String::new(),
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(value)
  }

  /// Reports whether optimizations were enabled.
  public func is_optimized(self: *DICompileUnit<'ctx>) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_bool_field(&text, "DICompileUnit", "isOptimized") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(false),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the compile flags string.
  public func flags(self: *DICompileUnit<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let value = match debug_string_field(&text, "DICompileUnit", "flags") {
      Result::Ok(Option::Some(item)) => item,
      Result::Ok(Option::None) => String::new(),
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(value)
  }

  /// Returns the DWARF runtime version.
  public func runtime_version(
    self: *DICompileUnit<'ctx>,
  ) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DICompileUnit", "runtimeVersion") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the split debug filename.
  public func split_name(self: *DICompileUnit<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let value = match debug_string_field(
      &text,
      "DICompileUnit",
      "splitDebugFilename",
    ) {
      Result::Ok(Option::Some(item)) => item,
      Result::Ok(Option::None) => String::new(),
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(value)
  }

  /// Returns the compile unit emission kind.
  public func emission_kind(
    self: *DICompileUnit<'ctx>,
  ) -> Result<DWARFEmissionKind, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_required_field(&text, "DICompileUnit", "emissionKind") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DWARFEmissionKind::from_ir_name(raw.as_str())
  }

  /// Returns the split-DWO identifier.
  public func dwo_id(self: *DICompileUnit<'ctx>) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DICompileUnit", "dwoId") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Reports whether split debug inlining is enabled (LLVM defaults to true
  /// when the field is omitted).
  public func split_debug_inlining(
    self: *DICompileUnit<'ctx>,
  ) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_bool_field(&text, "DICompileUnit", "splitDebugInlining") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(true),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Reports whether debug info is emitted for profiling.
  public func debug_info_for_profiling(
    self: *DICompileUnit<'ctx>,
  ) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_bool_field(&text, "DICompileUnit", "debugInfoForProfiling") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(false),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the system root path.
  public func sys_root(self: *DICompileUnit<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let value = match debug_string_field(&text, "DICompileUnit", "sysroot") {
      Result::Ok(Option::Some(item)) => item,
      Result::Ok(Option::None) => String::new(),
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(value)
  }

  /// Returns the SDK path.
  public func sdk(self: *DICompileUnit<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let value = match debug_string_field(&text, "DICompileUnit", "sdk") {
      Result::Ok(Option::Some(item)) => item,
      Result::Ok(Option::None) => String::new(),
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(value)
  }

  /// Returns this compile unit as a generic debug scope.
  public func as_scope(self: *DICompileUnit<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this compile unit's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DICompileUnit<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug subprogram descriptor.
public struct DISubprogram<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DISubprogram<'ctx> {}

impl<'ctx> Clone for DISubprogram<'ctx> {
  func clone(self: *DISubprogram<'ctx>) -> DISubprogram<'ctx> {
    *self
  }
}

impl<'ctx> DISubprogram<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DISubprogram<'ctx> {
    DISubprogram { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DISubprogram<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      17u32,
      "DISubprogram",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubprogram { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DISubprogram`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DISubprogram<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 17u32, "DISubprogram") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubprogram { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DISubprogram<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DISubprogram<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same subprogram.
  public func is_same(
    self: *DISubprogram<'ctx>,
    other: DISubprogram<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the subprogram name.
  public func name(self: *DISubprogram<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DISubprogram", "name") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the linkage (mangled) name.
  public func linkage_name(
    self: *DISubprogram<'ctx>,
  ) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DISubprogram", "linkageName") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the parent scope, or `Option::None` when LLVM omitted it.
  public func scope(
    self: *DISubprogram<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the source file, or `Option::None` when absent.
  public func file(
    self: *DISubprogram<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      0usize,
      15u32,
      "DIFile",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Ok(Option::None),
      Option::Some(found) => Result::Ok(Option::Some(DIFile::from_node(found, (*self).owner))),
    }
  }

  /// Returns the source line of the subprogram.
  public func line(self: *DISubprogram<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_subprogram_line((*self).node.raw_handle())
  }

  /// Returns the scope line of the subprogram.
  public func scope_line(self: *DISubprogram<'ctx>) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DISubprogram", "scopeLine") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the subroutine type of the subprogram.
  public func function_type(
    self: *DISubprogram<'ctx>,
  ) -> Result<DISubroutineType<'ctx>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      4usize,
      14u32,
      "DISubroutineType",
    ) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "subprogram has no type",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubroutineType::from_node(child, (*self).owner))
  }

  /// Returns the compile unit that owns the subprogram, if present.
  public func unit(
    self: *DISubprogram<'ctx>,
  ) -> Result<Option<DICompileUnit<'ctx>>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      5usize,
      16u32,
      "DICompileUnit",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Ok(Option::None),
      Option::Some(found) => {
        Result::Ok(Option::Some(DICompileUnit::from_node(found, (*self).owner)))
      }
    }
  }

  /// Returns the subprogram debug flags.
  public func flags(self: *DISubprogram<'ctx>) -> Result<DebugFlags, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_flags_field(&text, "DISubprogram", "flags")
  }

  /// Reports whether the subprogram is local to its compile unit.
  public func is_local_to_unit(
    self: *DISubprogram<'ctx>,
  ) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_printed_field(&text, "DISubprogram", "spFlags") {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Ok(false);
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(debug_token_present(raw.as_str(), "DISPFlagLocalToUnit"))
  }

  /// Reports whether the subprogram is a definition.
  public func is_definition(self: *DISubprogram<'ctx>) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_printed_field(&text, "DISubprogram", "spFlags") {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Ok(false);
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(debug_token_present(raw.as_str(), "DISPFlagDefinition"))
  }

  /// Reports whether the subprogram was compiled with optimizations.
  public func is_optimized(self: *DISubprogram<'ctx>) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_printed_field(&text, "DISubprogram", "spFlags") {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Ok(false);
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(debug_token_present(raw.as_str(), "DISPFlagOptimized"))
  }

  /// Returns this subprogram as a generic debug scope.
  public func as_scope(self: *DISubprogram<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this subprogram's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DISubprogram<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug lexical block scope.
public struct DILexicalBlock<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DILexicalBlock<'ctx> {}

impl<'ctx> Clone for DILexicalBlock<'ctx> {
  func clone(self: *DILexicalBlock<'ctx>) -> DILexicalBlock<'ctx> {
    *self
  }
}

impl<'ctx> DILexicalBlock<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DILexicalBlock<'ctx> {
    DILexicalBlock { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DILexicalBlock<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      18u32,
      "DILexicalBlock",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILexicalBlock { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DILexicalBlock`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DILexicalBlock<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 18u32, "DILexicalBlock") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILexicalBlock { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DILexicalBlock<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DILexicalBlock<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same lexical block.
  public func is_same(
    self: *DILexicalBlock<'ctx>,
    other: DILexicalBlock<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the parent scope.
  public func scope(
    self: *DILexicalBlock<'ctx>,
  ) -> Result<DIScope<'ctx>, Error> {
    let child = match debug_scope_operand((*self).owner, (*self).node, 1usize) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "lexical block has no scope",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(child)
  }

  /// Returns the source file of the block.
  public func file(self: *DILexicalBlock<'ctx>) -> Result<DIFile<'ctx>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      0usize,
      15u32,
      "DIFile",
    ) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "lexical block has no file",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIFile::from_node(child, (*self).owner))
  }

  /// Returns the block source line.
  public func line(self: *DILexicalBlock<'ctx>) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DILexicalBlock", "line") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the block source column.
  public func column(self: *DILexicalBlock<'ctx>) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DILexicalBlock", "column") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns this block as a generic debug scope.
  public func as_scope(self: *DILexicalBlock<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this block's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DILexicalBlock<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug lexical block file scope.
public struct DILexicalBlockFile<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DILexicalBlockFile<'ctx> {}

impl<'ctx> Clone for DILexicalBlockFile<'ctx> {
  func clone(self: *DILexicalBlockFile<'ctx>) -> DILexicalBlockFile<'ctx> {
    *self
  }
}

impl<'ctx> DILexicalBlockFile<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DILexicalBlockFile<'ctx> {
    DILexicalBlockFile { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DILexicalBlockFile<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      19u32,
      "DILexicalBlockFile",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILexicalBlockFile { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DILexicalBlockFile`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DILexicalBlockFile<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(
      metadata,
      19u32,
      "DILexicalBlockFile",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILexicalBlockFile { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DILexicalBlockFile<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DILexicalBlockFile<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same lexical block file.
  public func is_same(
    self: *DILexicalBlockFile<'ctx>,
    other: DILexicalBlockFile<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the parent scope.
  public func scope(
    self: *DILexicalBlockFile<'ctx>,
  ) -> Result<DIScope<'ctx>, Error> {
    let child = match debug_scope_operand((*self).owner, (*self).node, 1usize) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "lexical block file has no scope",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(child)
  }

  /// Returns the source file of the block.
  public func file(
    self: *DILexicalBlockFile<'ctx>,
  ) -> Result<DIFile<'ctx>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      0usize,
      15u32,
      "DIFile",
    ) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "lexical block file has no file",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIFile::from_node(child, (*self).owner))
  }

  /// Returns the DWARF path discriminator.
  public func discriminator(
    self: *DILexicalBlockFile<'ctx>,
  ) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DILexicalBlockFile", "discriminator") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns this block file as a generic debug scope.
  public func as_scope(self: *DILexicalBlockFile<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this block file's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DILexicalBlockFile<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug namespace scope.
public struct DINamespace<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DINamespace<'ctx> {}

impl<'ctx> Clone for DINamespace<'ctx> {
  func clone(self: *DINamespace<'ctx>) -> DINamespace<'ctx> {
    *self
  }
}

impl<'ctx> DINamespace<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DINamespace<'ctx> {
    DINamespace { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DINamespace<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      20u32,
      "DINamespace",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DINamespace { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DINamespace`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DINamespace<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 20u32, "DINamespace") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DINamespace { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DINamespace<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DINamespace<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same namespace.
  public func is_same(
    self: *DINamespace<'ctx>,
    other: DINamespace<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the namespace name.
  public func name(self: *DINamespace<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DINamespace", "name") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the parent scope, or `Option::None` when LLVM omitted it.
  public func scope(
    self: *DINamespace<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Reports whether this namespace exports its symbols.
  public func export_symbols(self: *DINamespace<'ctx>) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_bool_field(&text, "DINamespace", "exportSymbols") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(false),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns this namespace as a generic debug scope.
  public func as_scope(self: *DINamespace<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this namespace's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DINamespace<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug module scope.
public struct DIModule<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIModule<'ctx> {}

impl<'ctx> Clone for DIModule<'ctx> {
  func clone(self: *DIModule<'ctx>) -> DIModule<'ctx> {
    *self
  }
}

impl<'ctx> DIModule<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIModule<'ctx> {
    DIModule { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIModule<'ctx>, Error> {
    let node = match debug_node_from_raw(raw, owner, module, 21u32, "DIModule") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIModule { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIModule`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIModule<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 21u32, "DIModule") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIModule { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIModule<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(self: *DIModule<'ctx>) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same module.
  public func is_same(self: *DIModule<'ctx>, other: DIModule<'ctx>) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the module name.
  public func name(self: *DIModule<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DIModule", "name") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the parent scope, or `Option::None` when absent.
  public func scope(
    self: *DIModule<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the configuration macros string.
  public func config_macros(self: *DIModule<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DIModule", "configMacros") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the include path string.
  public func include_path(self: *DIModule<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DIModule", "includePath") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the API notes file string.
  public func api_notes_file(self: *DIModule<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DIModule", "apinotes") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns this module as a generic debug scope.
  public func as_scope(self: *DIModule<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this module's metadata text as LLVM prints it.
  public func print_to_string(self: *DIModule<'ctx>) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug imported entity (module or declaration import).
public struct DIImportedEntity<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIImportedEntity<'ctx> {}

impl<'ctx> Clone for DIImportedEntity<'ctx> {
  func clone(
    self: *DIImportedEntity<'ctx>,
  ) -> DIImportedEntity<'ctx> {
    *self
  }
}

impl<'ctx> DIImportedEntity<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIImportedEntity<'ctx> {
    DIImportedEntity { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIImportedEntity<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      28u32,
      "DIImportedEntity",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIImportedEntity { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIImportedEntity`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIImportedEntity<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(
      metadata,
      28u32,
      "DIImportedEntity",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIImportedEntity { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIImportedEntity<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIImportedEntity<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same imported entity.
  public func is_same(
    self: *DIImportedEntity<'ctx>,
    other: DIImportedEntity<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the importing scope.
  public func scope(
    self: *DIImportedEntity<'ctx>,
  ) -> Result<DIScope<'ctx>, Error> {
    let child = match debug_scope_operand((*self).owner, (*self).node, 0usize) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "imported entity has no scope",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(child)
  }

  /// Returns the imported entity metadata.
  public func entity(self: *DIImportedEntity<'ctx>) -> Result<Metadata<'ctx>, Error> {
    let raw = match ffi::raw_di_metadata_operand(
      (*self).owner.raw_handle(),
      (*self).node.raw_handle(),
      1usize,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => debug_child_metadata(
        (*self).node,
        (*self).owner,
        value,
      ),
      Option::None => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "imported entity has no entity metadata",
      )),
    }
  }

  /// Returns the source file, if present.
  public func file(
    self: *DIImportedEntity<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      3usize,
      15u32,
      "DIFile",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Ok(Option::None),
      Option::Some(found) => Result::Ok(Option::Some(DIFile::from_node(found, (*self).owner))),
    }
  }

  /// Returns the source line of the import.
  public func line(self: *DIImportedEntity<'ctx>) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DIImportedEntity", "line") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the optional import name.
  public func name(
    self: *DIImportedEntity<'ctx>,
  ) -> Result<Option<String>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_string_field(&text, "DIImportedEntity", "name")
  }

  /// Returns the DWARF tag spelling of the import.
  public func tag_name(self: *DIImportedEntity<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_required_field(&text, "DIImportedEntity", "tag")
  }

  /// Returns this imported entity's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIImportedEntity<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}


