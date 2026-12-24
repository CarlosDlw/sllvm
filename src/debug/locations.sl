//! Debug locations and their attachment to builders and instructions.

module debug;

use builder::Builder;
use context::Context;
use error::Error;
use metadata::Metadata;
use metadata::metadata_context_owner;
use std::result::Result;
use std::string::String;
use values::InstructionValue;

/// Debug source location (`DILocation`).
public struct DILocation<'ctx> {
  node: DebugNode,
  owner: *'ctx Context,
}

impl<'ctx> Copy for DILocation<'ctx> {}

impl<'ctx> Clone for DILocation<'ctx> {
  func clone(self: *DILocation<'ctx>) -> DILocation<'ctx> {
    *self
  }
}

impl<'ctx> DILocation<'ctx> {
  internal func from_node(
    node: DebugNode,
    owner: *'ctx Context,
  ) -> DILocation<'ctx> {
    DILocation { node: node, owner: owner }
  }

  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
    module: ffi::LLVMModuleRef,
  ) -> Result<DILocation<'ctx>, Error> {
    let node = match debug_node_from_raw(
      raw,
      owner,
      module,
      5u32,
      "DILocation",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILocation { node: node, owner: owner })
  }

  /// Wraps generic metadata that must be a `DILocation`.
  public func from_metadata(
    metadata: Metadata<'ctx>,
  ) -> Result<DILocation<'ctx>, Error> {
    let owner = metadata_context_owner(metadata);
    let node = match debug_node_from_metadata(metadata, 5u32, "DILocation") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DILocation { node: node, owner: owner })
  }

  /// Returns the owning context.
  public func context(self: *DILocation<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(
    self: *DILocation<'ctx>,
  ) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw((*self).node.raw_handle(), (*self).owner)
  }

  /// Reports whether both handles name the same location.
  public func is_same(
    self: *DILocation<'ctx>,
    other: DILocation<'ctx>,
  ) -> bool {
    (*self).node.is_same(other.node)
  }

  /// Returns the source line.
  public func line(self: *DILocation<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_location_line((*self).node.raw_handle())
  }

  /// Returns the source column.
  public func column(self: *DILocation<'ctx>) -> Result<u32, Error> {
    ffi::raw_di_location_column((*self).node.raw_handle())
  }

  /// Returns the local scope of the location.
  public func scope(self: *DILocation<'ctx>) -> Result<DIScope<'ctx>, Error> {
    let raw = match ffi::raw_di_location_scope((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let child = match debug_node_child_any((*self).node, raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(DIScope::from_node(child, (*self).owner))
  }

  /// Returns the inlined-at location, if present.
  public func inlined_at(
    self: *DILocation<'ctx>,
  ) -> Result<Option<DILocation<'ctx>>, Error> {
    let raw = match ffi::raw_di_location_inlined_at((*self).node.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(Option::None),
      Option::Some(found) => {
        let child = match debug_node_child(
          (*self).node,
          found,
          5u32,
          "DILocation",
        ) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(DILocation::from_node(child, (*self).owner)))
      }
    }
  }

  /// Returns this location's metadata text as LLVM prints it.
  public func print_to_string(self: *DILocation<'ctx>) -> Result<String, Error> {
    debug_node_text((*self).node)
  }
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Sets the builder's current debug location.
  ///
  /// The location must belong to this builder's module or be unbound metadata
  /// from the same context. A foreign context or module returns
  /// `ErrorKind::WrongOwner` before LLVM is called.
  public func set_debug_location(
    self: *mut Builder<'m, 'ctx>,
    location: DILocation<'ctx>,
  ) -> Result<(), Error> {
    let module = self.raw_module_owner();
    match location.node.require_for_module(
      module.raw_context_owner(),
      module.raw_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_di_builder_set_location(
      self.raw_handle(),
      location.node.raw_handle(),
    )
  }

  /// Clears the builder's current debug location.
  public func clear_debug_location(
    self: *mut Builder<'m, 'ctx>,
  ) -> Result<(), Error> {
    ffi::raw_di_builder_set_location(
      self.raw_handle(),
      0usize as ffi::LLVMMetadataRef,
    )
  }

  /// Returns the builder's current debug location, if any.
  public func current_debug_location(
    self: *Builder<'m, 'ctx>,
  ) -> Result<Option<DILocation<'ctx>>, Error> {
    let raw = match ffi::raw_di_builder_current_location(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(Option::None),
      Option::Some(found) => {
        let module = self.raw_module_owner();
        let location = match DILocation::from_raw(
          found,
          module.raw_context_owner(),
          module.raw_handle(),
        ) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(location))
      }
    }
  }
}

impl<'m, 'ctx> InstructionValue<'m, 'ctx> {
  /// Returns this instruction's debug location, if any.
  ///
  /// A stale instruction handle returns `ErrorKind::InvalidArgument` with
  /// `instruction is no longer valid` before LLVM is called.
  public func debug_location(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<Option<DILocation<'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_di_instruction_debug_location((*self).raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::None => Result::Ok(Option::None),
      Option::Some(found) => {
        let owner_module = (*self).raw_owner_module();
        let location = match DILocation::from_raw(
          found,
          (*self).raw_context_owner(),
          owner_module.raw_handle(),
        ) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(location))
      }
    }
  }

  /// Sets this instruction's debug location.
  ///
  /// A foreign context or module returns `ErrorKind::WrongOwner`; a stale
  /// instruction returns `ErrorKind::InvalidArgument`.
  public func set_debug_location(
    self: *InstructionValue<'m, 'ctx>,
    location: DILocation<'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let owner_module = (*self).raw_owner_module();
    match location.node.require_for_module(
      (*self).raw_context_owner(),
      owner_module.raw_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_di_instruction_set_debug_location(
      (*self).raw_handle(),
      location.node.raw_handle(),
    )
  }

  /// Clears this instruction's debug location.
  public func clear_debug_location(
    self: *InstructionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_di_instruction_set_debug_location(
      (*self).raw_handle(),
      0usize as ffi::LLVMMetadataRef,
    )
  }
}
