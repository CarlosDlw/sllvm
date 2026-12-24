//! Subrange debug type handle (`DISubrangeType`).

module debug;

use context::Context;
use enums::DebugFlags;
use error::Error;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// Subrange debug type (`DISubrangeType`).
public struct DISubrangeType<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DISubrangeType<'ctx> {}

impl<'ctx> Clone for DISubrangeType<'ctx> {
  func clone(self: *DISubrangeType<'ctx>) -> DISubrangeType<'ctx> {
    *self
  }
}

impl<'ctx> DISubrangeType<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DISubrangeType<'ctx> {
    DISubrangeType { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DISubrangeType<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      36u32,
      "DISubrangeType",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubrangeType { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DISubrangeType`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DISubrangeType<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 36u32, "DISubrangeType") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubrangeType { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DISubrangeType<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same subrange type.
  public func is_same(
    self: *DISubrangeType<'ctx>,
    other: DISubrangeType<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the DWARF tag.
  public func tag(self: *DISubrangeType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_node_tag((*self).node.raw_handle())
  }

  /// Returns the type name.
  public func name(self: *DISubrangeType<'ctx>) -> Result<String, Error> {
    ffi::raw_di_type_name((*self).node.raw_handle())
  }

  /// Returns the declaring file, if any.
  public func file(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    debug_file_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the parent scope, if any.
  public func scope(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the size in bits.
  public func size_in_bits(
    self: *DISubrangeType<'ctx>,
  ) -> Result<u64, Error> {
    ffi::raw_di_type_size_in_bits((*self).node.raw_handle())
  }

  /// Returns the offset in bits.
  public func offset_in_bits(
    self: *DISubrangeType<'ctx>,
  ) -> Result<u64, Error> {
    ffi::raw_di_type_offset_in_bits((*self).node.raw_handle())
  }

  /// Returns the alignment in bits.
  public func align_in_bits(
    self: *DISubrangeType<'ctx>,
  ) -> Result<u32, Error> {
    ffi::raw_di_type_align_in_bits((*self).node.raw_handle())
  }

  /// Returns the declaration line.
  public func line(self: *DISubrangeType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_line((*self).node.raw_handle())
  }

  /// Returns the debug flags.
  public func flags(
    self: *DISubrangeType<'ctx>,
  ) -> Result<DebugFlags, Error> {
    let bits = match ffi::raw_di_type_flags((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DebugFlags::from_bits(bits)
  }

  /// Returns the base type operand, if any.
  public func base_type(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    match debug_type_operand_ref((*self).node, 5usize) {
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Ok(Option::Some(node)) => {
        Result::Ok(Option::Some(DIType::from_node(node, (*self).owner)))
      }
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the lower bound, if present.
  public func lower_bound(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Option<i64>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_i64_field(&text, "DISubrangeType", "lowerBound")
  }

  /// Returns the upper bound, if present.
  public func upper_bound(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Option<i64>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_i64_field(&text, "DISubrangeType", "upperBound")
  }

  /// Returns the stride, if present.
  public func stride(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Option<i64>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_i64_field(&text, "DISubrangeType", "stride")
  }

  /// Returns the bias, if present.
  public func bias(
    self: *DISubrangeType<'ctx>,
  ) -> Result<Option<i64>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_i64_field(&text, "DISubrangeType", "bias")
  }

  /// Returns this subrange type as a generic debug type.
  public func as_type(self: *DISubrangeType<'ctx>) -> DIType<'ctx> {
    DIType { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this subrange type as a generic debug scope.
  public func as_scope(self: *DISubrangeType<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this subrange type's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DISubrangeType<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
