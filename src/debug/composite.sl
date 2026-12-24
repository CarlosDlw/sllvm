//! Composite debug type handle (`DICompositeType`): structs, classes, unions,
//! arrays, vectors, and enumerations.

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

/// Returns the element nodes of a composite type's elements tuple.
func debug_composite_elements(
  node: DebugNode,
) -> Result<Vec<DebugNode>, Error> {
  let tuple = match debug_child_operand_ref(node, 6usize) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let tuple_node = match tuple {
    Option::None => {
      return Result::Ok(Vec::<DebugNode>::new());
    }
    Option::Some(value) => value,
  };
  if tuple_node.kind_code() != 4u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "composite type elements are not an MDTuple",
    ));
  }
  let count = match ffi::raw_di_metadata_operand_count(
    tuple_node.context_handle(),
    tuple_node.raw_handle(),
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut output = match Vec::<DebugNode>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    let raw = match ffi::raw_di_metadata_operand(
      tuple_node.context_handle(),
      tuple_node.raw_handle(),
      index,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "composite type element must not be null",
        ));
      }
      Option::Some(value) => {
        let child = match debug_node_child_any(tuple_node, value) {
          Result::Ok(node_value) => node_value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        output.push(child);
      }
    }
    index += 1usize;
  }
  Result::Ok(output)
}

/// Composite debug type (`DICompositeType`).
public struct DICompositeType<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DICompositeType<'ctx> {}

impl<'ctx> Clone for DICompositeType<'ctx> {
  func clone(self: *DICompositeType<'ctx>) -> DICompositeType<'ctx> {
    *self
  }
}

impl<'ctx> DICompositeType<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DICompositeType<'ctx> {
    DICompositeType { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DICompositeType<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      13u32,
      "DICompositeType",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DICompositeType { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DICompositeType`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DICompositeType<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 13u32, "DICompositeType") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DICompositeType { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DICompositeType<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DICompositeType<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw(
      (*self).node.raw_handle(),
      (*self).owner,
    )
  }

  /// Reports whether both handles name the same composite type.
  public func is_same(
    self: *DICompositeType<'ctx>,
    other: DICompositeType<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the DWARF tag.
  public func tag(self: *DICompositeType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_node_tag((*self).node.raw_handle())
  }

  /// Returns the type name.
  public func name(self: *DICompositeType<'ctx>) -> Result<String, Error> {
    ffi::raw_di_type_name((*self).node.raw_handle())
  }

  /// Returns the declaring file, if any.
  public func file(
    self: *DICompositeType<'ctx>,
  ) -> Result<Option<DIFile<'ctx>>, Error> {
    debug_file_operand((*self).owner, (*self).node, 0usize)
  }

  /// Returns the parent scope, if any.
  public func scope(
    self: *DICompositeType<'ctx>,
  ) -> Result<Option<DIScope<'ctx>>, Error> {
    debug_scope_operand((*self).owner, (*self).node, 1usize)
  }

  /// Returns the size in bits.
  public func size_in_bits(
    self: *DICompositeType<'ctx>,
  ) -> Result<u64, Error> {
    ffi::raw_di_type_size_in_bits((*self).node.raw_handle())
  }

  /// Returns the offset in bits.
  public func offset_in_bits(
    self: *DICompositeType<'ctx>,
  ) -> Result<u64, Error> {
    ffi::raw_di_type_offset_in_bits((*self).node.raw_handle())
  }

  /// Returns the alignment in bits.
  public func align_in_bits(
    self: *DICompositeType<'ctx>,
  ) -> Result<u32, Error> {
    ffi::raw_di_type_align_in_bits((*self).node.raw_handle())
  }

  /// Returns the declaration line.
  public func line(self: *DICompositeType<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_type_line((*self).node.raw_handle())
  }

  /// Returns the debug flags.
  public func flags(
    self: *DICompositeType<'ctx>,
  ) -> Result<DebugFlags, Error> {
    let bits = match ffi::raw_di_type_flags((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    DebugFlags::from_bits(bits)
  }

  /// Returns the base or element type operand, if any.
  public func base_type(
    self: *DICompositeType<'ctx>,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    match debug_type_operand_ref((*self).node, 5usize) {
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Ok(Option::Some(node)) => {
        Result::Ok(Option::Some(DIType::from_node(node, (*self).owner)))
      }
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the base or element type operand, if any.
  public func element_type(
    self: *DICompositeType<'ctx>,
  ) -> Result<Option<DIType<'ctx>>, Error> {
    self.base_type()
  }

  /// Returns the unique identifier, if any.
  public func identifier(
    self: *DICompositeType<'ctx>,
  ) -> Result<Option<String>, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    debug_string_field(&text, "DICompositeType", "identifier")
  }

  /// Returns the runtime language code (zero when omitted).
  public func runtime_lang(
    self: *DICompositeType<'ctx>,
  ) -> Result<u32, Error> {
    let text = match debug_node_text((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match debug_u32_field(&text, "DICompositeType", "runtimeLang") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(0u32),
      Option::Some(value) => Result::Ok(value),
    }
  }

  /// Returns the number of member (`DIDerivedType`) elements.
  public func member_count(
    self: *DICompositeType<'ctx>,
  ) -> Result<usize, Error> {
    let elements = match debug_composite_elements((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut count = 0usize;
    let mut index = 0usize;
    while index < elements.len() {
      if elements[index].kind_code() == 12u32 {
        count += 1usize;
      }
      index += 1usize;
    }
    Result::Ok(count)
  }

  /// Returns member element `index`.
  public func member_at(
    self: *DICompositeType<'ctx>,
    index: usize,
  ) -> Result<DIDerivedType<'ctx>, Error> {
    let elements = match debug_composite_elements((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut member_index = 0usize;
    let mut cursor = 0usize;
    while cursor < elements.len() {
      let element = elements[cursor];
      if element.kind_code() == 12u32 {
        if member_index == index {
          return Result::Ok(DIDerivedType::from_node(
            element,
            (*self).owner,
          ));
        }
        member_index += 1usize;
      }
      cursor += 1usize;
    }
    let message = format!("composite type member index {} is out of bounds", index);
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ))
  }

  /// Returns all member (`DIDerivedType`) elements in index order.
  public func members(
    self: *DICompositeType<'ctx>,
  ) -> Result<Vec<DIDerivedType<'ctx>>, Error> {
    let elements = match debug_composite_elements((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut output = Vec::<DIDerivedType<'ctx>>::new();
    let mut index = 0usize;
    while index < elements.len() {
      if elements[index].kind_code() == 12u32 {
        output.push(DIDerivedType::from_node(
          elements[index],
          (*self).owner,
        ));
      }
      index += 1usize;
    }
    Result::Ok(output)
  }

  /// Returns all inheritance (`DIDerivedType` with `DW_TAG_inheritance`)
  /// elements.
  public func base_classes(
    self: *DICompositeType<'ctx>,
  ) -> Result<Vec<DIDerivedType<'ctx>>, Error> {
    let elements = match debug_composite_elements((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut output = Vec::<DIDerivedType<'ctx>>::new();
    let mut index = 0usize;
    while index < elements.len() {
      let element = elements[index];
      if element.kind_code() == 12u32 {
        let raw_tag = match ffi::raw_di_node_tag(element.raw_handle()) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        if raw_tag == 28u32 {
          output.push(DIDerivedType::from_node(element, (*self).owner));
        }
      }
      index += 1usize;
    }
    Result::Ok(output)
  }

  /// Returns all array dimension (`DISubrange`) elements.
  public func array_dimensions(
    self: *DICompositeType<'ctx>,
  ) -> Result<Vec<DISubrange<'ctx>>, Error> {
    let elements = match debug_composite_elements((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut output = Vec::<DISubrange<'ctx>>::new();
    let mut index = 0usize;
    while index < elements.len() {
      let element = elements[index];
      if element.kind_code() != 9u32 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "composite type element is not a DISubrange",
        ));
      }
      output.push(DISubrange::from_node(element, (*self).owner));
      index += 1usize;
    }
    Result::Ok(output)
  }

  /// Returns all enumeration (`DIEnumerator`) elements.
  public func enum_values(
    self: *DICompositeType<'ctx>,
  ) -> Result<Vec<DIEnumerator<'ctx>>, Error> {
    let elements = match debug_composite_elements((*self).node) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut output = Vec::<DIEnumerator<'ctx>>::new();
    let mut index = 0usize;
    while index < elements.len() {
      let element = elements[index];
      if element.kind_code() != 10u32 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "composite type element is not a DIEnumerator",
        ));
      }
      output.push(DIEnumerator::from_node(element, (*self).owner));
      index += 1usize;
    }
    Result::Ok(output)
  }

  /// Returns this composite type as a generic debug type.
  public func as_type(self: *DICompositeType<'ctx>) -> DIType<'ctx> {
    DIType { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this composite type as a generic debug scope.
  public func as_scope(self: *DICompositeType<'ctx>) -> DIScope<'ctx> {
    DIScope { node: (*self).node, owner: (*self).owner }
  }

  /// Returns this composite type's metadata text as LLVM prints it.
  public func print_to_string(
    self: *DICompositeType<'ctx>,
  ) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}
