//! Debug variables, expressions, global variable expressions, and labels.

module debug;

use context::Context;
use enums::DebugFlags;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// Debug expression (`DIExpression`).
public struct DIExpression<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIExpression<'ctx> {}

impl<'ctx> Clone for DIExpression<'ctx> {
  func clone(self: *DIExpression<'ctx>) -> DIExpression<'ctx> {
    *self
  }
}

impl<'ctx> DIExpression<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIExpression<'ctx> {
    DIExpression { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIExpression<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      6u32,
      "DIExpression",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIExpression { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIExpression`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIExpression<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 6u32, "DIExpression") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIExpression { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIExpression<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIExpression<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same expression.
  public func is_same(
    self: *DIExpression<'ctx>,
    other: DIExpression<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the expression metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIExpression<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }

  /// Returns the expression elements in order.
  public func elements(self: *DIExpression<'ctx>) -> Result<Vec<String>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_expression_elements(text.as_str())
  }

  /// Reports whether the expression has no elements.
  public func is_empty(self: *DIExpression<'ctx>) -> Result<bool, Error> {
    let items = match self.elements() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(items.len() == 0usize)
  }
}

/// Debug global variable (`DIGlobalVariable`).
public struct DIGlobalVariable<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIGlobalVariable<'ctx> {}

impl<'ctx> Clone for DIGlobalVariable<'ctx> {
  func clone(self: *DIGlobalVariable<'ctx>) -> DIGlobalVariable<'ctx> {
    *self
  }
}

impl<'ctx> DIGlobalVariable<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIGlobalVariable<'ctx> {
    DIGlobalVariable { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIGlobalVariable<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      24u32,
      "DIGlobalVariable",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIGlobalVariable { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIGlobalVariable`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIGlobalVariable<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(
      metadata,
      24u32,
      "DIGlobalVariable",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIGlobalVariable { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIGlobalVariable<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same global variable.
  public func is_same(
    self: *DIGlobalVariable<'ctx>,
    other: DIGlobalVariable<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the variable name.
  public func name(self: *DIGlobalVariable<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DIGlobalVariable", "name") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the linker (mangled) name.
  public func linkage_name(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DIGlobalVariable", "linkageName") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the variable scope, if present.
  public func scope(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the source file, if present.
  public func file(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      2usize,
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

  /// Returns the variable debug type.
  public func ty(self: *DIGlobalVariable<'ctx>) -> Result<DIType<'ctx>, Error> {
    let child = match debug_type_operand_ref((*self).node, 3usize) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "global variable has no type",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIType::from_node(child, (*self).owner))
  }

  /// Returns the source line of the variable.
  public func line(self: *DIGlobalVariable<'ctx>) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DIGlobalVariable", "line") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Reports whether the variable is local to its compile unit.
  public func is_local_to_unit(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_bool_field(&text, "DIGlobalVariable", "isLocal") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(false),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Reports whether the variable is a definition.
  public func is_definition(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_bool_field(&text, "DIGlobalVariable", "isDefinition") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(false),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the variable alignment in bits.
  public func align_in_bits(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DIGlobalVariable", "align") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the global variable debug flags.
  public func flags(self: *DIGlobalVariable<'ctx>) -> Result<DebugFlags, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_flags_field(&text, "DIGlobalVariable", "flags")
  }

  /// Returns this variable's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIGlobalVariable<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug global variable expression (`DIGlobalVariableExpression`).
public struct DIGlobalVariableExpression<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIGlobalVariableExpression<'ctx> {}

impl<'ctx> Clone for DIGlobalVariableExpression<'ctx> {
  func clone(
    self: *DIGlobalVariableExpression<'ctx>,
  ) -> DIGlobalVariableExpression<'ctx> {
    *self
  }
}

impl<'ctx> DIGlobalVariableExpression<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIGlobalVariableExpression<'ctx> {
    DIGlobalVariableExpression { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIGlobalVariableExpression<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      7u32,
      "DIGlobalVariableExpression",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIGlobalVariableExpression { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIGlobalVariableExpression`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIGlobalVariableExpression<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(
      metadata,
      7u32,
      "DIGlobalVariableExpression",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIGlobalVariableExpression { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(
    self: *DIGlobalVariableExpression<'ctx>,
  ) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIGlobalVariableExpression<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same global variable expression.
  public func is_same(
    self: *DIGlobalVariableExpression<'ctx>,
    other: DIGlobalVariableExpression<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the global variable inside this expression.
  public func variable(
    self: *DIGlobalVariableExpression<'ctx>,
  ) -> Result<DIGlobalVariable<'ctx>, Error> {
    let raw = match ffi::raw_di_global_variable_expression_variable(
      (*self).node.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let child = match debug_node_child(
      (*self).node,
      raw,
      24u32,
      "DIGlobalVariable",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIGlobalVariable::from_node(child, (*self).owner))
  }

  /// Returns the location expression of this global variable expression.
  public func expression(
    self: *DIGlobalVariableExpression<'ctx>,
  ) -> Result<DIExpression<'ctx>, Error> {
    let raw = match ffi::raw_di_global_variable_expression_expression(
      (*self).node.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let child = match debug_node_child(
      (*self).node,
      raw,
      6u32,
      "DIExpression",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIExpression::from_node(child, (*self).owner))
  }

  /// Returns this expression's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIGlobalVariableExpression<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Local or parameter debug variable (`DILocalVariable`).
public struct DILocalVariable<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DILocalVariable<'ctx> {}

impl<'ctx> Clone for DILocalVariable<'ctx> {
  func clone(self: *DILocalVariable<'ctx>) -> DILocalVariable<'ctx> {
    *self
  }
}

impl<'ctx> DILocalVariable<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DILocalVariable<'ctx> {
    DILocalVariable { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DILocalVariable<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      25u32,
      "DILocalVariable",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILocalVariable { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DILocalVariable`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DILocalVariable<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(
      metadata,
      25u32,
      "DILocalVariable",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILocalVariable { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DILocalVariable<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DILocalVariable<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same local variable.
  public func is_same(
    self: *DILocalVariable<'ctx>,
    other: DILocalVariable<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the variable name.
  public func name(self: *DILocalVariable<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DILocalVariable", "name") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the variable scope.
  public func scope(
    self: *DILocalVariable<'ctx>,
  ) -> Result<DIScope<'ctx>, Error> {
    let child = match debug_scope_operand((*self).owner, (*self).node, 0usize) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "local variable has no scope",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(child)
  }

  /// Returns the source file, if present.
  public func file(
    self: *DILocalVariable<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    let raw_file = match ffi::raw_di_variable_file((*self).node.raw_handle()) {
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

  /// Returns the source line of the variable.
  public func line(self: *DILocalVariable<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_variable_line((*self).node.raw_handle())
  }

  /// Returns the variable debug type.
  public func ty(self: *DILocalVariable<'ctx>) -> Result<DIType<'ctx>, Error> {
    let child = match debug_type_operand_ref((*self).node, 3usize) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "local variable has no type",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIType::from_node(child, (*self).owner))
  }

  /// Returns the parameter argument number, or `Option::None` for automatic
  /// variables.
  public func arg_index(
    self: *DILocalVariable<'ctx>,
  ) -> Result<Option<u32>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_u32_field(&text, "DILocalVariable", "arg")
  }

  /// Returns the variable debug flags.
  public func flags(self: *DILocalVariable<'ctx>) -> Result<DebugFlags, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_flags_field(&text, "DILocalVariable", "flags")
  }

  /// Returns the variable alignment in bits.
  public func align_in_bits(
    self: *DILocalVariable<'ctx>,
  ) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DILocalVariable", "align") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns this variable's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DILocalVariable<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Debug label (`DILabel`).
public struct DILabel<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DILabel<'ctx> {}

impl<'ctx> Clone for DILabel<'ctx> {
  func clone(self: *DILabel<'ctx>) -> DILabel<'ctx> {
    *self
  }
}

impl<'ctx> DILabel<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DILabel<'ctx> {
    DILabel { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DILabel<'ctx>, Error> {
    let node = match debug_node_from_raw(raw, owner, module, 26u32, "DILabel") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILabel { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DILabel`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DILabel<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 26u32, "DILabel") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILabel { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DILabel<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(self: *DILabel<'ctx>) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same label.
  public func is_same(self: *DILabel<'ctx>, other: DILabel<'ctx>) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the label name.
  public func name(self: *DILabel<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_string_field(&text, "DILabel", "name") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(String::new()),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the label scope.
  public func scope(self: *DILabel<'ctx>) -> Result<DIScope<'ctx>, Error> {
    let child = match debug_scope_operand((*self).owner, (*self).node, 0usize) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "label has no scope",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(child)
  }

  /// Returns the source file, if present.
  public func file(
    self: *DILabel<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    let child = match debug_node_operand_ref(
      (*self).node,
      2usize,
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

  /// Returns the source line of the label.
  public func line(self: *DILabel<'ctx>) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match debug_u32_field(&text, "DILabel", "line") {
      Result::Ok(Option::Some(value)) => Result::Ok(value),
      Result::Ok(Option::None) => Result::Ok(0u32),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns this label's metadata text as LLVM prints it.
  public func print_to_string(self: *DILabel<'ctx>) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
