//! LLVM debug information: DIBuilder, scopes, variables, expressions,
//! locations, and subprogram attachment.
//!
//! Debug metadata handles are borrowed, context-owned, module-aware wrappers
//! over `Metadata<'ctx>`. Every constructor validates metadata kinds, scope
//! compatibility, and module/context ownership before calling LLVM. Strings
//! reject interior NUL bytes; invalid scope chains and missing compile units
//! return typed `ErrorKind::InvalidArgument` errors before LLVM is called.

module debug;

use context::Context;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// A live debug metadata handle with raw context and module identity.
///
/// Public wrappers store their own `*'ctx Context` owner so the region is
/// expressed directly by the handle type; this node keeps the raw handles
/// used by shared validation and traversal helpers.
struct DebugNode {
  raw: ffi::LLVMMetadataRef,
  context: ffi::LLVMContextRef,
  module: ffi::LLVMModuleRef,
}

impl Copy for DebugNode {}

impl Clone for DebugNode {
  func clone(self: *DebugNode) -> DebugNode {
    *self
  }
}

impl DebugNode {
  internal func raw_handle(self: *DebugNode) -> ffi::LLVMMetadataRef {
    (*self).raw
  }

  internal func context_handle(self: *DebugNode) -> ffi::LLVMContextRef {
    (*self).context
  }

  internal func module_identity(self: *DebugNode) -> ffi::LLVMModuleRef {
    (*self).module
  }

  internal func kind_code(self: *DebugNode) -> u32 {
    // Every DebugNode is created from a non-null metadata handle.
    ffi::raw_metadata_kind((*self).raw)
  }

  internal func is_same(self: *DebugNode, other: DebugNode) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Validates context and module ownership against a target module.
  internal func require_for_module(
    self: *DebugNode,
    owner: *Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<(), Error> {
    if (*self).context as usize != owner.raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "debug metadata belongs to a different LLVM context",
      ));
    }
    if !(*self).module.is_null()
      && (*self).module as usize != module as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "debug metadata belongs to a different LLVM module",
      ));
    }
    Result::Ok(())
  }

  /// Validates local scope kind for lexical blocks, variables, labels, and
  /// debug locations.
  internal func require_local_scope(self: *DebugNode) -> Result<(), Error> {
    if !debug_local_scope_kind(self.kind_code()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "scope metadata must be a local debug scope",
      ));
    }
    Result::Ok(())
  }
}

/// Reports whether a metadata kind code is a debug scope kind.
internal func debug_scope_kind(code: u32) -> bool {
  code == 11u32
    || code == 12u32
    || code == 13u32
    || code == 14u32
    || code == 15u32
    || code == 16u32
    || code == 17u32
    || code == 18u32
    || code == 19u32
    || code == 20u32
    || code == 21u32
    || code == 32u32
    || code == 36u32
    || code == 37u32
}

/// Reports whether a metadata kind code is a local debug scope.
internal func debug_local_scope_kind(code: u32) -> bool {
  code == 17u32 || code == 18u32 || code == 19u32
}

/// Reports whether a metadata kind code is a debug type kind.
internal func debug_type_kind(code: u32) -> bool {
  code == 11u32
    || code == 12u32
    || code == 13u32
    || code == 14u32
    || code == 32u32
    || code == 36u32
    || code == 37u32
}

/// Reports whether a metadata kind code can be the declaration of an imported
/// entity.
internal func debug_declaration_kind(code: u32) -> bool {
  code == 17u32 || code == 24u32 || debug_type_kind(code)
}

/// Creates a module-bound node from a raw metadata handle after checking its
/// exact kind.
internal func debug_node_from_raw(
  raw: ffi::LLVMMetadataRef,
  owner: *Context,
  module: ffi::LLVMModuleRef,
  expected_code: u32,
  expected_name: *str,
) -> Result<DebugNode, Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = ffi::raw_metadata_kind(raw);
  if kind != expected_code {
    let message = format!("metadata is not a {}", expected_name);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(DebugNode {
    raw: raw,
    context: owner.raw_handle(),
    module: module,
  })
}

/// Creates an unbound node from generic metadata after checking its exact
/// kind.
internal func debug_node_from_metadata<'ctx>(
  metadata: Metadata<'ctx>,
  expected_code: u32,
  expected_name: *str,
) -> Result<DebugNode, Error> {
  let owner = metadata_context_owner(metadata);
  let kind = metadata.kind().code();
  if kind != expected_code {
    let message = format!("metadata is not a {}", expected_name);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(DebugNode {
    raw: metadata.raw_handle(),
    context: owner.raw_handle(),
    module: 0usize as ffi::LLVMModuleRef,
  })
}

/// Creates an unbound node from generic metadata that must be a debug scope.
internal func debug_node_from_scope_metadata<'ctx>(
  metadata: Metadata<'ctx>,
) -> Result<DebugNode, Error> {
  let owner = metadata_context_owner(metadata);
  let kind = metadata.kind().code();
  if !debug_scope_kind(kind) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a debug scope",
    ));
  }
  Result::Ok(DebugNode {
    raw: metadata.raw_handle(),
    context: owner.raw_handle(),
    module: 0usize as ffi::LLVMModuleRef,
  })
}

/// Creates an unbound node from generic metadata that must be a debug type.
internal func debug_node_from_type_metadata<'ctx>(
  metadata: Metadata<'ctx>,
) -> Result<DebugNode, Error> {
  let owner = metadata_context_owner(metadata);
  let kind = metadata.kind().code();
  if !debug_type_kind(kind) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata is not a debug type",
    ));
  }
  Result::Ok(DebugNode {
    raw: metadata.raw_handle(),
    context: owner.raw_handle(),
    module: 0usize as ffi::LLVMModuleRef,
  })
}

/// Creates a module-bound node from a metadata handle produced by LLVM or a
/// builder method, checking its exact kind.
internal func debug_node_child(
  parent: DebugNode,
  raw: ffi::LLVMMetadataRef,
  expected_code: u32,
  expected_name: *str,
) -> Result<DebugNode, Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = ffi::raw_metadata_kind(raw);
  if kind != expected_code {
    let message = format!("metadata is not a {}", expected_name);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(DebugNode {
    raw: raw,
    context: parent.context,
    module: parent.module,
  })
}

/// Creates a module-bound node from a non-null child metadata handle without
/// imposing a kind; callers validate the kind they require.
internal func debug_node_child_any(
  parent: DebugNode,
  raw: ffi::LLVMMetadataRef,
) -> Result<DebugNode, Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(DebugNode {
    raw: raw,
    context: parent.context,
    module: parent.module,
  })
}

/// Returns a nullable metadata operand from a parent debug node without
/// imposing a kind on the operand.
internal func debug_child_operand_ref(
  parent: DebugNode,
  index: usize,
) -> Result<Option<DebugNode>, Error> {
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
      match debug_node_child_any(parent, raw) {
        Result::Ok(value) => Result::Ok(Option::Some(value)),
        Result::Err(error) => Result::Err(error),
      }
    }
  }
}

/// Returns a nullable debug-type operand from a parent debug node.
internal func debug_type_operand_ref(
  parent: DebugNode,
  index: usize,
) -> Result<Option<DebugNode>, Error> {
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
      if !debug_type_kind(kind) {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "metadata is not a debug type",
        ));
      }
      let child = match debug_node_child_any(parent, raw) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      Result::Ok(Option::Some(child))
    }
  }
}

/// Wraps a child metadata handle as generic metadata in the parent's context.
internal func debug_child_metadata<'ctx>(
  parent: DebugNode,
  owner: *'ctx Context,
  raw: ffi::LLVMMetadataRef,
) -> Result<Metadata<'ctx>, Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match parent.require_for_module(owner, parent.module) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Metadata::from_raw(raw, owner)
}

/// Returns one named-kind metadata operand of a parent node, or `Option::None`
/// when the operand is null.
internal func debug_node_operand_ref(
  parent: DebugNode,
  index: usize,
  expected_code: u32,
  expected_name: *str,
) -> Result<Option<DebugNode>, Error> {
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
      let child = match debug_node_child(
        parent,
        raw,
        expected_code,
        expected_name,
      ) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      Result::Ok(Option::Some(child))
    }
  }
}

/// Returns the printed text of a node's metadata value.
internal func debug_node_text(
  node: DebugNode,
) -> Result<String, Error> {
  ffi::raw_di_metadata_text(node.context_handle(), node.raw_handle())
}
