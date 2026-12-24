//! Subrange debug metadata (`DISubrange`).

module debug;

use context::Context;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// Subrange descriptor (`DISubrange`) used by array and vector types.
public struct DISubrange<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DISubrange<'ctx> {}

impl<'ctx> Clone for DISubrange<'ctx> {
  func clone(self: *DISubrange<'ctx>) -> DISubrange<'ctx> {
    *self
  }
}

impl<'ctx> DISubrange<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DISubrange<'ctx> {
    DISubrange { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DISubrange<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      9u32,
      "DISubrange",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubrange { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DISubrange`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DISubrange<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 9u32, "DISubrange") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubrange { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DISubrange<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DISubrange<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same subrange.
  public func is_same(self: *DISubrange<'ctx>, other: DISubrange<'ctx>) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the subrange element count.
  public func count(self: *DISubrange<'ctx>) -> Result<i64, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_i64_field(&text, "DISubrange", "count") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => Result::Ok(value),
      Option::None => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "subrange is missing count",
      )),
    }
  }

  /// Returns the lower bound (zero when omitted).
  public func lower_bound(self: *DISubrange<'ctx>) -> Result<i64, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_i64_field(&text, "DISubrange", "lowerBound") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => Result::Ok(value),
      Option::None => Result::Ok(0i64),
    }
  }

  /// Returns the upper bound, if present.
  public func upper_bound(
    self: *DISubrange<'ctx>,
  ) -> Result<Option<i64>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_i64_field(&text, "DISubrange", "upperBound")
  }

  /// Returns the stride, if present.
  public func stride(self: *DISubrange<'ctx>) -> Result<Option<i64>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_i64_field(&text, "DISubrange", "stride")
  }

  /// Returns this subrange's metadata text as LLVM prints it.
  public func print_to_string(self: *DISubrange<'ctx>) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
