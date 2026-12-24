//! String debug type handle (`DIStringType`).
//!
//! LLVM 23.1 exposes `DIStringType` metadata and its fields, but does not
//! export a `LLVMDIBuilderCreateStringType` C API constructor. String types
//! produced by LLVM or by parsed metadata can be inspected through this
//! handle; `DIBuilder::string_type` creates the equivalent basic string type
//! with a `DW_ATE_UTF` / `DW_ATE_ASCII` encoding.

module debug;

use context::Context;
use enums::DebugFlags;
use enums::TypeEncoding;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// String debug type (`DIStringType`).
public struct DIStringType<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIStringType<'ctx> {}

impl<'ctx> Clone for DIStringType<'ctx> {
  func clone(self: *DIStringType<'ctx>) -> DIStringType<'ctx> {
    *self
  }
}

impl<'ctx> DIStringType<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIStringType<'ctx> {
    DIStringType { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIStringType<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      32u32,
      "DIStringType",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIStringType { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIStringType`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIStringType<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 32u32, "DIStringType") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIStringType { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIStringType<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIStringType<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same string type.
  public func is_same(
    self: *DIStringType<'ctx>,
    other: DIStringType<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the DWARF tag.
  public func tag(self: *DIStringType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_node_tag((*self).node.raw_handle())
  }

  /// Returns the type name.
  public func name(self: *DIStringType<'ctx>) -> Result<String, Error> {
    ffi::raw_di_type_name((*self).node.raw_handle())
  }

  /// Returns the declaring file, if any.
  public func file(
    self: *DIStringType<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    debug_file_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the parent scope, if any.
  public func scope(
    self: *DIStringType<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the size in bits.
  public func size_in_bits(self: *DIStringType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_size_in_bits((*self).node.raw_handle())
  }

  /// Returns the offset in bits.
  public func offset_in_bits(self: *DIStringType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_offset_in_bits((*self).node.raw_handle())
  }

  /// Returns the alignment in bits.
  public func align_in_bits(self: *DIStringType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_align_in_bits((*self).node.raw_handle())
  }

  /// Returns the declaration line.
  public func line(self: *DIStringType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_line((*self).node.raw_handle())
  }

  /// Returns the debug flags.
  public func flags(self: *DIStringType<'ctx>) -> Result<DebugFlags, Error> {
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
    self: *DIStringType<'ctx>,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    match debug_type_operand_ref((*self).node, 5usize) {
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Ok(Option::Some(node)) => {
        Result::Ok(Option::Some(DIType::from_node(node, (*self).owner)))
      }
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the string type encoding, if printed.
  public func encoding(
    self: *DIStringType<'ctx>,
  ) -> Result<Option<TypeEncoding>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_printed_field(&text, "DIStringType", "encoding") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(Option::None),
      Option::Some(value) => {
        let encoding = match TypeEncoding::from_ir_name(value.as_str()) {
          Result::Ok(item) => item,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(encoding))
      }
    }
  }

  /// Returns the string-length variable operand, if any.
  public func string_length(
    self: *DIStringType<'ctx>,
  ) -> Result<Option<DILocalVariable<'ctx>>, Error> {
    let child = match debug_child_operand_ref((*self).node, 5usize) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Ok(Option::None),
      Option::Some(node) => {
        if node.kind_code() != 25u32 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "metadata is not a DILocalVariable",
          ));
        }
        Result::Ok(Option::Some(DILocalVariable::from_node(
          node,
          (*self).owner,
        )))
      }
    }
  }

  /// Returns the string-length expression operand, if any.
  public func string_length_expression(
    self: *DIStringType<'ctx>,
  ) -> Result<Option<DIExpression<'ctx>>, Error> {
    let child = match debug_child_operand_ref((*self).node, 6usize) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Ok(Option::None),
      Option::Some(node) => {
        if node.kind_code() != 6u32 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "metadata is not a DIExpression",
          ));
        }
        Result::Ok(Option::Some(DIExpression::from_node(
          node,
          (*self).owner,
        )))
      }
    }
  }

  /// Returns the string-location expression operand, if any.
  public func string_location_expression(
    self: *DIStringType<'ctx>,
  ) -> Result<Option<DIExpression<'ctx>>, Error> {
    let child = match debug_child_operand_ref((*self).node, 7usize) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Ok(Option::None),
      Option::Some(node) => {
        if node.kind_code() != 6u32 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "metadata is not a DIExpression",
          ));
        }
        Result::Ok(Option::Some(DIExpression::from_node(
          node,
          (*self).owner,
        )))
      }
    }
  }

  /// Returns this string type as a generic debug type.
  public func as_type(self: *DIStringType<'ctx>) -> DIType<'ctx> {
    DIType { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this string type as a generic debug scope.
  public func as_scope(self: *DIStringType<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this string type's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIStringType<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
