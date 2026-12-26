//! Named metadata handles and module named-metadata operations.

module metadata;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

func wrap_named_operands<'ctx>(
  raw_operands: Vec<ffi::LLVMMetadataRef>,
  context: *'ctx Context,
) -> Result<Vec<Metadata<'ctx>>, Error> {
  let count = raw_operands.len();
  let mut operands = match Vec::<Metadata<'ctx>>::try_with_capacity(count) {
    Result::Ok(items) => items,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    let metadata = match Metadata::from_raw(raw_operands[index], context) {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    operands.push(metadata);
    index += 1usize;
  }
  Result::Ok(operands)
}

/// A borrowed handle to a named metadata node in a module.
///
/// The handle is `Copy`; the module owns the named metadata node. Dropping or
/// mutably borrowing the module while this handle is live is a compile error.
public struct NamedMetadata<'m, 'ctx> {
  raw: ffi::LLVMNamedMDNodeRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for NamedMetadata<'m, 'ctx> {}

impl<'m, 'ctx> Clone for NamedMetadata<'m, 'ctx> {
  func clone(self: *NamedMetadata<'m, 'ctx>) -> NamedMetadata<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> NamedMetadata<'m, 'ctx> {
  /// Wraps a live named metadata node.
  internal func from_raw(
    raw: ffi::LLVMNamedMDNodeRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> NamedMetadata<'m, 'ctx> {
    NamedMetadata {
      raw: raw,
      owner: owner,
      context: context,
      epoch: owner.global_epoch(),
    }
  }

  /// Rejects a named metadata handle created before a module mutation that
  /// invalidated module-owned handles.
  internal func ensure_current(
    self: *NamedMetadata<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "named metadata is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM named metadata handle.
  internal func raw_handle(self: *NamedMetadata<'m, 'ctx>) -> ffi::LLVMNamedMDNodeRef {
    (*self).raw
  }

  /// Returns the module that owns this named metadata node.
  internal func raw_owner_module(
    self: *NamedMetadata<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the name of this named metadata node without the leading `!`.
  public func name(self: *NamedMetadata<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_named_metadata_name((*self).raw)
  }

  /// Reports whether both handles name the same LLVM named metadata node.
  public func is_same(
    self: *NamedMetadata<'m, 'ctx>,
    other: NamedMetadata<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns the number of metadata operands in this named node.
  public func operand_count(
    self: *NamedMetadata<'m, 'ctx>,
  ) -> Result<usize, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_named_metadata_node_operand_count(
      (*self).owner.raw_handle(),
      (*self).raw,
    )
  }

  /// Returns all metadata operands of this named node in order.
  public func operands(
    self: *NamedMetadata<'m, 'ctx>,
  ) -> Result<Vec<Metadata<'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_operands = match ffi::raw_named_metadata_node_operands(
      (*self).owner.raw_handle(),
      (*self).raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    wrap_named_operands(raw_operands, (*self).context)
  }

  /// Returns the metadata operand at `index`.
  ///
  /// An out-of-range index returns `ErrorKind::InvalidArgument` with
  /// `named metadata operand index N is out of bounds`.
  public func operand(
    self: *NamedMetadata<'m, 'ctx>,
    index: usize,
  ) -> Result<Metadata<'ctx>, Error> {
    let items = match self.operands() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index >= items.len() {
      let message = format!(
        "named metadata operand index {} is out of bounds",
        index,
      );
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    Result::Ok(items[index])
  }

  /// Appends a metadata node operand to this named metadata node.
  ///
  /// `metadata` must belong to the same context and must be an MDNode. A
  /// foreign context returns `ErrorKind::WrongOwner`; a non-node returns
  /// `ErrorKind::InvalidArgument` with
  /// `named metadata operand must be an MDNode`.
  public func append(
    self: *NamedMetadata<'m, 'ctx>,
    metadata: Metadata<'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let context = (*self).context;
    match require_metadata_context(context, metadata) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !metadata_is_node(metadata) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "named metadata operand must be an MDNode",
      ));
    }
    ffi::raw_named_metadata_node_add_operand(
      (*self).owner.raw_handle(),
      (*self).raw,
      metadata.raw_handle(),
    )
  }

  /// Returns the next named metadata node in module order, if any.
  public func next(
    self: *NamedMetadata<'m, 'ctx>,
  ) -> Result<Option<NamedMetadata<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_named_metadata_next((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(node) => Result::Ok(Option::Some(NamedMetadata::from_raw(
        node,
        (*self).owner,
        (*self).context,
      ))),
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Returns the previous named metadata node in module order, if any.
  public func previous(
    self: *NamedMetadata<'m, 'ctx>,
  ) -> Result<Option<NamedMetadata<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_named_metadata_previous((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(node) => Result::Ok(Option::Some(NamedMetadata::from_raw(
        node,
        (*self).owner,
        (*self).context,
      ))),
      Option::None => Result::Ok(Option::None),
    }
  }
}

impl<'ctx> Module<'ctx> {
  /// Looks up a named metadata node by exact name.
  ///
  /// The `name` uses the IR spelling without the leading `!`. A missing node
  /// returns `Option::None`; an empty name returns `ErrorKind::InvalidArgument`
  /// with `named metadata name must not be empty`; a name starting with `!`
  /// returns `ErrorKind::InvalidArgument` with
  /// `named metadata name must not start with '!'`; an interior zero byte
  /// returns `ErrorKind::NulInString`.
  public func named_metadata<'m>(
    self: *'m Module<'ctx>,
    name: *str,
  ) -> Result<Option<NamedMetadata<'m, 'ctx>>, Error> {
    match ffi::raw_named_metadata(self.raw_handle(), name) {
      Result::Ok(Option::Some(raw)) => Result::Ok(Option::Some(
        NamedMetadata::from_raw(raw, self, (*self).owner),
      )),
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the named metadata node with `name`, creating an empty node when
  /// it does not exist.
  ///
  /// Name validation matches [`Module::named_metadata`]. Inserting an
  /// existing name returns the existing node.
  public func named_metadata_or_insert<'m>(
    self: *'m Module<'ctx>,
    name: *str,
  ) -> Result<NamedMetadata<'m, 'ctx>, Error> {
    let raw = match ffi::raw_named_metadata_or_insert(self.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(NamedMetadata::from_raw(
      raw,
      self,
      (*self).owner,
    ))
  }

  /// Returns the first named metadata node in module order, if any.
  public func named_metadata_first<'m>(
    self: *'m Module<'ctx>,
  ) -> Result<Option<NamedMetadata<'m, 'ctx>>, Error> {
    match ffi::raw_named_metadata_first(self.raw_handle()) {
      Result::Ok(Option::Some(raw)) => Result::Ok(Option::Some(
        NamedMetadata::from_raw(raw, self, (*self).owner),
      )),
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the last named metadata node in module order, if any.
  public func named_metadata_last<'m>(
    self: *'m Module<'ctx>,
  ) -> Result<Option<NamedMetadata<'m, 'ctx>>, Error> {
    match ffi::raw_named_metadata_last(self.raw_handle()) {
      Result::Ok(Option::Some(raw)) => Result::Ok(Option::Some(
        NamedMetadata::from_raw(raw, self, (*self).owner),
      )),
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the operands of a named metadata node, or `Option::None` when the
  /// name does not exist.
  public func named_metadata_operands(
    self: *Module<'ctx>,
    name: *str,
  ) -> Result<Option<Vec<Metadata<'ctx>>>, Error> {
    let raw_operands = match ffi::raw_named_metadata_operands(
      self.raw_handle(),
      name,
    ) {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Ok(Option::None);
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match wrap_named_operands(raw_operands, (*self).owner) {
      Result::Ok(operands) => Result::Ok(Option::Some(operands)),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Appends a metadata node operand to the named metadata node `name`,
  /// creating the named node when it does not exist.
  ///
  /// `metadata` must belong to this module's context and must be an MDNode.
  /// A foreign context returns `ErrorKind::WrongOwner`; a non-node returns
  /// `ErrorKind::InvalidArgument` with
  /// `named metadata operand must be an MDNode`. Name validation matches
  /// [`Module::named_metadata`].
  public func add_named_metadata_operand(
    self: *Module<'ctx>,
    name: *str,
    metadata: Metadata<'ctx>,
  ) -> Result<(), Error> {
    let context = (*self).owner;
    match require_metadata_context(context, metadata) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !metadata_is_node(metadata) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "named metadata operand must be an MDNode",
      ));
    }
    ffi::raw_named_metadata_add_operand(
      self.raw_handle(),
      name,
      metadata.raw_handle(),
    )
  }
}
