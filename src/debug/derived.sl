//! Derived debug type handle (`DIDerivedType`): pointers, references, typedefs,
//! qualifiers, members, bit-fields, member pointers, and inheritance links.

module debug;

use context::Context;
use enums::DebugFlag;
use enums::DebugFlags;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;

/// Derived debug type (`DIDerivedType`).
public struct DIDerivedType<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIDerivedType<'ctx> {}

impl<'ctx> Clone for DIDerivedType<'ctx> {
  func clone(self: *DIDerivedType<'ctx>) -> DIDerivedType<'ctx> {
    *self
  }
}

impl<'ctx> DIDerivedType<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIDerivedType<'ctx> {
    DIDerivedType { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      12u32,
      "DIDerivedType",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIDerivedType { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIDerivedType`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 12u32, "DIDerivedType") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIDerivedType { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIDerivedType<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIDerivedType<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same derived type.
  public func is_same(
    self: *DIDerivedType<'ctx>,
    other: DIDerivedType<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the DWARF tag.
  public func tag(self: *DIDerivedType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_node_tag((*self).node.raw_handle())
  }

  /// Returns the type name.
  public func name(self: *DIDerivedType<'ctx>) -> Result<String, Error> {
    ffi::raw_di_type_name((*self).node.raw_handle())
  }

  /// Returns the declaring file, if any.
  public func file(
    self: *DIDerivedType<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    debug_file_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the parent scope, if any.
  public func scope(
    self: *DIDerivedType<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the size in bits.
  public func size_in_bits(self: *DIDerivedType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_size_in_bits((*self).node.raw_handle())
  }

  /// Returns the offset in bits.
  public func offset_in_bits(self: *DIDerivedType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_offset_in_bits((*self).node.raw_handle())
  }

  /// Returns the alignment in bits.
  public func align_in_bits(self: *DIDerivedType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_align_in_bits((*self).node.raw_handle())
  }

  /// Returns the declaration line.
  public func line(self: *DIDerivedType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_line((*self).node.raw_handle())
  }

  /// Returns the debug flags.
  public func flags(self: *DIDerivedType<'ctx>) -> Result<DebugFlags, Error> {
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
    self: *DIDerivedType<'ctx>,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    match debug_type_operand_ref((*self).node, 5usize) {
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Ok(Option::Some(node)) => {
        Result::Ok(Option::Some(DIType::from_node(node, (*self).owner)))
      }
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the class type of a member pointer, if this derived type has one.
  public func class_type(
    self: *DIDerivedType<'ctx>,
  ) -> Result<Option<DICompositeType<'ctx>>, Error> {
    let count = match ffi::raw_di_metadata_operand_count(
      (*self).node.context_handle(),
      (*self).node.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if count <= 6usize {
      return Result::Ok(Option::None);
    }
    let child = match debug_child_operand_ref((*self).node, 6usize) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Ok(Option::None),
      Option::Some(node) => {
        if node.kind_code() == 13u32 {
          return Result::Ok(Option::Some(
            DICompositeType::from_node(node, (*self).owner),
          ));
        }
        Result::Ok(Option::None)
      }
    }
  }

  /// Reports whether this member is a bit-field.
  public func is_bit_field(self: *DIDerivedType<'ctx>) -> Result<bool, Error> {
    let flags = match self.flags() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(flags.contains(DebugFlag::BitField))
  }

  /// Returns the bit-field storage offset in bits, if this is a bit-field.
  public func storage_offset_in_bits(
    self: *DIDerivedType<'ctx>,
  ) -> Result<Option<u64>, Error> {
    let is_bit_field = match self.is_bit_field() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !is_bit_field {
      return Result::Ok(Option::None);
    }
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_i64_field(&text, "DIDerivedType", "extraData") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bit-field is missing a storage offset",
      )),
      Option::Some(value) => {
        if value < 0i64 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "bit-field storage offset is negative",
          ));
        }
        Result::Ok(Option::Some(value as u64))
      }
    }
  }

  /// Returns this derived type as a generic debug type.
  public func as_type(self: *DIDerivedType<'ctx>) -> DIType<'ctx> {
    DIType { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this derived type as a generic debug scope.
  public func as_scope(self: *DIDerivedType<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this derived type's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIDerivedType<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
