//! Minimal debug type handles used by slice 4b: generic debug types, basic
//! types, and subroutine types. Slice 4c extends this module with the complete
//! type constructor surface.

module debug;

use context::Context;
use enums::DebugFlags;
use enums::TypeEncoding;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use metadata::metadata_context_owner;
use metadata::MetadataKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// Generic debug type handle.
public struct DIType<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIType<'ctx> {}

impl<'ctx> Clone for DIType<'ctx> {
  func clone(self: *DIType<'ctx>) -> DIType<'ctx> {
    *self
  }
}

impl<'ctx> DIType<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIType<'ctx> {
    DIType { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIType<'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      ffi::raw_metadata_kind(raw),
      "debug type",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !debug_type_kind(node.kind_code()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "metadata is not a debug type",
      ));
    }
    Result::Ok(DIType { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a debug type.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIType<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_type_metadata(metadata) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIType { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIType<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(self: *DIType<'ctx>) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Returns this type's metadata kind.
  public func kind(self: *DIType<'ctx>) -> MetadataKind {
    MetadataKind::from_code((*self).node.kind_code())
  }

  /// Reports whether both handles name the same debug type.
  public func is_same(self: *DIType<'ctx>, other: DIType<'ctx>) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the type name.
  public func name(self: *DIType<'ctx>) -> Result<String, Error> {
    ffi::raw_di_type_name((*self).node.raw_handle())
  }

  /// Returns the type size in bits.
  public func size_in_bits(self: *DIType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_size_in_bits((*self).node.raw_handle())
  }

  /// Returns the type offset in bits.
  public func offset_in_bits(self: *DIType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_offset_in_bits((*self).node.raw_handle())
  }

  /// Returns the type alignment in bits.
  public func align_in_bits(self: *DIType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_align_in_bits((*self).node.raw_handle())
  }

  /// Returns the declaration line of the type.
  public func line(self: *DIType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_line((*self).node.raw_handle())
  }

  /// Returns the DWARF tag of the type.
  public func tag(self: *DIType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_node_tag((*self).node.raw_handle())
  }

  /// Returns the source file that declares the type, if any.
  public func file(
    self: *DIType<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    debug_file_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the parent scope of the type, if any.
  public func scope(
    self: *DIType<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the base type operand of derived, composite, string, and
  /// subrange types; other type kinds have no base type.
  public func base_type(
    self: *DIType<'ctx>,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    let kind = (*self).node.kind_code();
    if kind == 11u32 || kind == 14u32 {
      return Result::Ok(Option::None);
    }
    match debug_type_operand_ref((*self).node, 5usize) {
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Ok(Option::Some(node)) => {
        Result::Ok(Option::Some(DIType::from_node(node, (*self).owner)))
      }
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the debug flags of the type.
  public func flags(self: *DIType<'ctx>) -> Result<DebugFlags, Error> {
    let bits = match ffi::raw_di_type_flags((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DebugFlags::from_bits(bits)
  }

  /// Views this handle as a basic type when its kind is `DIBasicType`.
  public func as_basic_type(
    self: *DIType<'ctx>,
  ) -> Result<Option<DIBasicType<'ctx>>, Error> {
    if (*self).node.kind_code() == 11u32 {
      return Result::Ok(Option::Some(DIBasicType::from_node((*self).node, (*self).owner)));
    }
    Result::Ok(Option::None)
  }

  /// Views this handle as a subroutine type when its kind is
  /// `DISubroutineType`.
  public func as_subroutine_type(
    self: *DIType<'ctx>,
  ) -> Result<Option<DISubroutineType<'ctx>>, Error> {
    if (*self).node.kind_code() == 14u32 {
      return Result::Ok(Option::Some(
        DISubroutineType::from_node((*self).node, (*self).owner),
      ));
    }
    Result::Ok(Option::None)
  }

  /// Views this handle as a derived type when its kind is `DIDerivedType`.
  public func as_derived_type(
    self: *DIType<'ctx>,
  ) -> Result<Option<DIDerivedType<'ctx>>, Error> {
    if (*self).node.kind_code() == 12u32 {
      return Result::Ok(Option::Some(
        DIDerivedType::from_node((*self).node, (*self).owner),
      ));
    }
    Result::Ok(Option::None)
  }

  /// Views this handle as a composite type when its kind is `DICompositeType`.
  public func as_composite_type(
    self: *DIType<'ctx>,
  ) -> Result<Option<DICompositeType<'ctx>>, Error> {
    if (*self).node.kind_code() == 13u32 {
      return Result::Ok(Option::Some(
        DICompositeType::from_node((*self).node, (*self).owner),
      ));
    }
    Result::Ok(Option::None)
  }

  /// Views this handle as a string type when its kind is `DIStringType`.
  public func as_string_type(
    self: *DIType<'ctx>,
  ) -> Result<Option<DIStringType<'ctx>>, Error> {
    if (*self).node.kind_code() == 32u32 {
      return Result::Ok(Option::Some(
        DIStringType::from_node((*self).node, (*self).owner),
      ));
    }
    Result::Ok(Option::None)
  }

  /// Views this handle as a subrange type when its kind is
  /// `DISubrangeType`.
  public func as_subrange_type(
    self: *DIType<'ctx>,
  ) -> Result<Option<DISubrangeType<'ctx>>, Error> {
    if (*self).node.kind_code() == 36u32 {
      return Result::Ok(Option::Some(
        DISubrangeType::from_node((*self).node, (*self).owner),
      ));
    }
    Result::Ok(Option::None)
  }

  /// Returns this type as a generic debug scope.
  public func as_scope(self: *DIType<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this type's metadata text as LLVM prints it.
  public func print_to_string(self: *DIType<'ctx>) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Basic debug type (`DIBasicType`).
public struct DIBasicType<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DIBasicType<'ctx> {}

impl<'ctx> Clone for DIBasicType<'ctx> {
  func clone(self: *DIBasicType<'ctx>) -> DIBasicType<'ctx> {
    *self
  }
}

impl<'ctx> DIBasicType<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DIBasicType<'ctx> {
    DIBasicType { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DIBasicType<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      11u32,
      "DIBasicType",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIBasicType { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DIBasicType`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DIBasicType<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 11u32, "DIBasicType") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIBasicType { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DIBasicType<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DIBasicType<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same basic type.
  public func is_same(
    self: *DIBasicType<'ctx>,
    other: DIBasicType<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the type name.
  public func name(self: *DIBasicType<'ctx>) -> Result<String, Error> {
    ffi::raw_di_type_name((*self).node.raw_handle())
  }

  /// Returns the type size in bits.
  public func size_in_bits(self: *DIBasicType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_size_in_bits((*self).node.raw_handle())
  }

  /// Returns the type offset in bits.
  public func offset_in_bits(self: *DIBasicType<'ctx>) -> Result<u64, Error> {
    ffi::raw_di_type_offset_in_bits((*self).node.raw_handle())
  }

  /// Returns the type alignment in bits.
  public func align_in_bits(self: *DIBasicType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_align_in_bits((*self).node.raw_handle())
  }

  /// Returns the declaration line of the type.
  public func line(self: *DIBasicType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_line((*self).node.raw_handle())
  }

  /// Returns the DWARF tag of the basic type.
  public func tag(self: *DIBasicType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_node_tag((*self).node.raw_handle())
  }

  /// Returns the source file that declares the basic type, if any.
  public func file(
    self: *DIBasicType<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    debug_file_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the parent scope of the basic type, if any.
  public func scope(
    self: *DIBasicType<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the debug flags of the type.
  public func flags(self: *DIBasicType<'ctx>) -> Result<DebugFlags, Error> {
    let bits = match ffi::raw_di_type_flags((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DebugFlags::from_bits(bits)
  }

  /// Returns the DWARF base-type encoding.
  public func encoding(self: *DIBasicType<'ctx>) -> Result<TypeEncoding, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_required_field(&text, "DIBasicType", "encoding") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    TypeEncoding::from_ir_name(raw.as_str())
  }

  /// Returns this basic type as a generic debug type.
  public func as_type(self: *DIBasicType<'ctx>) -> DIType<'ctx> {
    DIType { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this basic type as a generic debug scope.
  public func as_scope(self: *DIBasicType<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this basic type's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DIBasicType<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

/// Subroutine debug type (`DISubroutineType`).
public struct DISubroutineType<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DISubroutineType<'ctx> {}

impl<'ctx> Clone for DISubroutineType<'ctx> {
  func clone(self: *DISubroutineType<'ctx>) -> DISubroutineType<'ctx> {
    *self
  }
}

impl<'ctx> DISubroutineType<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DISubroutineType<'ctx> {
    DISubroutineType { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DISubroutineType<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      14u32,
      "DISubroutineType",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubroutineType { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DISubroutineType`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DISubroutineType<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(
      metadata,
      14u32,
      "DISubroutineType",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DISubroutineType { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DISubroutineType<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DISubroutineType<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same subroutine type.
  public func is_same(
    self: *DISubroutineType<'ctx>,
    other: DISubroutineType<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the DWARF tag of the subroutine type.
  public func tag(self: *DISubroutineType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_node_tag((*self).node.raw_handle())
  }

  /// Returns the file that declares the subroutine type, if any.
  public func file(
    self: *DISubroutineType<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    debug_file_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the parent scope of the subroutine type, if any.
  public func scope(
    self: *DISubroutineType<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the debug flags of the subroutine type.
  public func flags(
    self: *DISubroutineType<'ctx>,
  ) -> Result<DebugFlags, Error> {
    let bits = match ffi::raw_di_type_flags((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DebugFlags::from_bits(bits)
  }

  /// Returns the type array of the subroutine type.
  public func type_array(
    self: *DISubroutineType<'ctx>,
  ) -> Result<DITypeArray<'ctx>, Error> {
    let child = match debug_child_operand_ref((*self).node, 5usize) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match child {
      Option::None => Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "subroutine type is missing a type array",
      )),
      Option::Some(node) => {
        if node.kind_code() != 4u32 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "metadata is not an MDTuple",
          ));
        }
        Result::Ok(DITypeArray::from_node(node, (*self).owner))
      }
    }
  }

  /// Returns the return type, or `Option::None` for a void return.
  public func return_type(
    self: *DISubroutineType<'ctx>,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    let array = match self.type_array() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = match array.len() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if count == 0usize {
      return Result::Ok(Option::None);
    }
    array.get(0usize)
  }

  /// Returns all parameter types after the return type slot.
  public func parameter_types(
    self: *DISubroutineType<'ctx>,
  ) -> Result<Vec<DIType<'ctx>>, Error> {
    let array = match self.type_array() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = match array.len() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut output = Vec::<DIType<'ctx>>::new();
    let mut index = 1usize;
    while index < count {
      match array.get(index) {
        Result::Ok(Option::Some(ty)) => output.push(ty),
        Result::Ok(Option::None) => {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "subroutine type parameter is missing",
          ));
        }
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      index += 1usize;
    }
    Result::Ok(output)
  }

  /// Returns this subroutine type as a generic debug type.
  public func as_type(self: *DISubroutineType<'ctx>) -> DIType<'ctx> {
    DIType { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this subroutine type as a generic debug scope.
  public func as_scope(self: *DISubroutineType<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this subroutine type's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DISubroutineType<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
