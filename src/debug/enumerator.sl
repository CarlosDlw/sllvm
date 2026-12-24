//! Enumerator debug metadata (`DIEnumerator`).

module debug;

use context::Context;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// Enumerator descriptor (`DIEnumerator`) used by enumeration types.
public struct DIEnumerator<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIEnumerator<'ctx> {}

impl<'ctx> Clone for DIEnumerator<'ctx> {
  func clone(self: *DIEnumerator<'ctx>) -> DIEnumerator<'ctx> {
    *self
  }
}

impl<'ctx> DIEnumerator<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIEnumerator<'ctx> {
    DIEnumerator { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIEnumerator<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      10u32,
      "DIEnumerator",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIEnumerator { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIEnumerator`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIEnumerator<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 10u32, "DIEnumerator") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIEnumerator { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIEnumerator<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIEnumerator<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same enumerator.
  public func is_same(
    self: *DIEnumerator<'ctx>,
    other: DIEnumerator<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the enumerator name.
  public func name(self: *DIEnumerator<'ctx>) -> Result<String, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_string_field(&text, "DIEnumerator", "name") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => Result::Ok(value),
      Option::None => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "enumerator is missing name",
      )),
    }
  }

  /// Returns the signed enumerator value.
  public func value(self: *DIEnumerator<'ctx>) -> Result<i64, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_i64_field(&text, "DIEnumerator", "value") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => Result::Ok(value),
      Option::None => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "enumerator is missing value",
      )),
    }
  }

  /// Returns the unsigned bit pattern of the enumerator value.
  public func value_u64(self: *DIEnumerator<'ctx>) -> Result<u64, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_u64_field(&text, "DIEnumerator", "value") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => Result::Ok(value),
      Option::None => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "enumerator is missing value",
      )),
    }
  }

  /// Reports whether the enumerator value is unsigned.
  public func is_unsigned(self: *DIEnumerator<'ctx>) -> Result<bool, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_bool_field(&text, "DIEnumerator", "isUnsigned") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(false),
      Option::Some(value) => Result::Ok(value),
    }
  }

  /// Returns this enumerator's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIEnumerator<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
