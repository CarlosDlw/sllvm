//! Debug type array metadata (an `MDTuple` of `DIType` handles).

module debug;

use context::Context;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// A debug type array stored as an `MDTuple` of debug types.
///
/// Array elements may be null; `DISubroutineType` uses a null first slot for a
/// void return type. Non-null elements are always debug types.
public struct DITypeArray<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DITypeArray<'ctx> {}

impl<'ctx> Clone for DITypeArray<'ctx> {
  func clone(self: *DITypeArray<'ctx>) -> DITypeArray<'ctx> {
    *self
  }
}

impl<'ctx> DITypeArray<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DITypeArray<'ctx> {
    DITypeArray { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DITypeArray<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      4u32,
      "MDTuple",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DITypeArray { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a debug type array.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DITypeArray<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 4u32, "MDTuple") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DITypeArray { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DITypeArray<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DITypeArray<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same type array.
  public func is_same(
    self: *DITypeArray<'ctx>,
    other: DITypeArray<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the number of slots in the type array.
  public func len(self: *DITypeArray<'ctx>) -> Result<usize, Error> {
    ffi::raw_di_metadata_operand_count(
      (*self).node.context_handle(),
      (*self).node.raw_handle(),
    )
  }

  /// Returns the type at `index`, or `Option::None` for a null slot.
  public func get(
    self: *DITypeArray<'ctx>,
    index: usize,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    let count = match self.len() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index >= count {
      let message = format!("type array index {} is out of bounds", index);
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    let raw = match ffi::raw_di_metadata_operand(
      (*self).node.context_handle(),
      (*self).node.raw_handle(),
      index,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(Option::None),
      Option::Some(value) => {
        let kind = ffi::raw_metadata_kind(value);
        if !debug_type_kind(kind) {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "metadata is not a debug type",
          ));
        }
        let child = match debug_node_child_any((*self).node, value) {
          Result::Ok(node) => node,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(DIType::from_node(child, (*self).owner)))
      }
    }
  }

  /// Returns this type array's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DITypeArray<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
