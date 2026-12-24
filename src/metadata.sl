//! Context-owned LLVM metadata strings and nodes.
//!
//! [`Metadata`] is the internal metadata answer and [`MetadataValue`] is the
//! value form used by instructions and constant expressions. Both are `Copy`
//! borrowed handles tied to the owning context; LLVM owns and uniques the
//! metadata. Query methods validate that a metadata value is a string or node
//! before reading operands.

module metadata;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::str::from_utf8_checked;
use std::string::String;
use std::vec::Vec;
use values::ValueKind;

/// A borrowed, context-owned LLVM metadata handle.
public struct Metadata<'ctx> {
  raw: ffi::LLVMMetadataRef,
  owner: *'ctx Context,
}

/// Copies the context owner out of a metadata value without borrowing it.
internal func metadata_context_owner<'ctx>(
  metadata: Metadata<'ctx>,
) -> *'ctx Context {
  metadata.owner
}

impl<'ctx> Copy for Metadata<'ctx> {}

impl<'ctx> Clone for Metadata<'ctx> {
  func clone(self: *Metadata<'ctx>) -> Metadata<'ctx> {
    *self
  }
}

impl<'ctx> Metadata<'ctx> {
  /// Wraps a live metadata handle after checking for null.
  internal func from_raw(
    raw: ffi::LLVMMetadataRef,
    owner: *'ctx Context,
  ) -> Result<Metadata<'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    Result::Ok(Metadata {
      raw: raw,
      owner: owner,
    })
  }

  /// Returns the private LLVM metadata handle for internal operations.
  internal func raw_handle(self: *Metadata<'ctx>) -> ffi::LLVMMetadataRef {
    (*self).raw
  }

  /// Returns the context that owns this metadata.
  public func context(self: *Metadata<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Reports whether both handles name the same metadata entity.
  public func is_same(self: *Metadata<'ctx>, other: Metadata<'ctx>) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns a metadata-as-value view of this metadata.
  public func as_value(self: *Metadata<'ctx>) -> Result<MetadataValue<'ctx>, Error> {
    let raw = match ffi::raw_metadata_as_value((*self).owner.raw_handle(), (*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    MetadataValue::from_raw(raw, (*self).owner)
  }
}

/// A borrowed, context-owned metadata value handle.
///
/// This is an LLVM value with kind [`ValueKind::MetadataAsValue`]. It is not
/// an LLVM constant and cannot be wrapped by `sllvm::values::ConstantValue`.
public struct MetadataValue<'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'ctx Context,
}

impl<'ctx> Copy for MetadataValue<'ctx> {}

impl<'ctx> Clone for MetadataValue<'ctx> {
  func clone(self: *MetadataValue<'ctx>) -> MetadataValue<'ctx> {
    *self
  }
}

func metadata_bytes_to_string(bytes: Vec<u8>) -> Result<String, Error> {
  let text = bytes.as_slice();
  match from_utf8_checked(text) {
    Result::Ok(value) => match String::from_str(value) {
      Result::Ok(copy) => Result::Ok(copy),
      Result::Err(_) => Result::Err(Error::new(ErrorKind::AllocationFailed)),
    },
    Result::Err(_) => Result::Err(Error::with_message(
      ErrorKind::InvalidUtf8,
      "metadata string is not valid UTF-8",
    )),
  }
}

impl<'ctx> MetadataValue<'ctx> {
  /// Wraps a live metadata-as-value handle after checking context and kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'ctx Context,
  ) -> Result<MetadataValue<'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    match ffi::require_value_context(raw, owner.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if code != 23u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a metadata value",
      ));
    }
    Result::Ok(MetadataValue {
      raw: raw,
      owner: owner,
    })
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(self: *MetadataValue<'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the context that owns this metadata value.
  public func context(self: *MetadataValue<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Returns the value kind, always [`ValueKind::MetadataAsValue`].
  public func kind(self: *MetadataValue<'ctx>) -> ValueKind {
    ValueKind::MetadataAsValue
  }

  /// Reports whether both handles name the same metadata value.
  public func is_same(
    self: *MetadataValue<'ctx>,
    other: MetadataValue<'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns the underlying metadata handle.
  public func as_metadata(self: *MetadataValue<'ctx>) -> Result<Metadata<'ctx>, Error> {
    let raw = match ffi::raw_value_as_metadata((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Metadata::from_raw(raw, (*self).owner)
  }

  /// Returns the string bytes when this value is an MDString.
  ///
  /// A node returns `Option::None`. Embedded NUL bytes are preserved.
  public func string_bytes(
    self: *MetadataValue<'ctx>,
  ) -> Result<Option<Vec<u8>>, Error> {
    ffi::raw_md_value_string_bytes((*self).raw)
  }

  /// Returns the string text when this value is an MDString.
  public func string(self: *MetadataValue<'ctx>) -> Result<Option<String>, Error> {
    let bytes = match ffi::raw_md_value_string_bytes((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match bytes {
      Option::Some(raw) => {
        let text = match metadata_bytes_to_string(raw) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(text))
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Returns the operand values when this value is an MDNode.
  ///
  /// A string returns `Option::None`; every returned operand is an owned
  /// `MetadataValue` handle in the same context.
  public func node_operands(
    self: *MetadataValue<'ctx>,
  ) -> Result<Option<Vec<MetadataValue<'ctx>>>, Error> {
    let raw_operands = match ffi::raw_md_value_node_operands((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw_operands {
      Option::None => Result::Ok(Option::None),
      Option::Some(items) => {
        let count = items.len();
        let mut output = match Vec::<MetadataValue<'ctx>>::try_with_capacity(count) {
          Result::Ok(value) => value,
          Result::Err(_) => {
            return Result::Err(Error::new(ErrorKind::AllocationFailed));
          }
        };
        let mut index = 0usize;
        while index < count {
          let operand = match MetadataValue::from_raw(items[index], (*self).owner) {
            Result::Ok(value) => value,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          output.push(operand);
          index += 1usize;
        }
        Result::Ok(Option::Some(output))
      }
    }
  }

  /// Returns the text of this metadata value as LLVM prints it.
  public func print_to_string(
    self: *MetadataValue<'ctx>,
  ) -> Result<String, Error> {
    ffi::raw_print_value_to_string((*self).raw)
  }
}

impl Context {
  /// Creates a metadata string in this context.
  ///
  /// Bytes are copied by LLVM during creation; embedded NUL bytes are
  /// preserved.
  public func md_string<'ctx>(
    self: *'ctx Context,
    text: *str,
  ) -> Result<Metadata<'ctx>, Error> {
    let raw = match ffi::raw_md_string(self.raw_handle(), text) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Metadata::from_raw(raw, self)
  }

  /// Creates a metadata node in this context from metadata operands.
  ///
  /// Every operand must belong to this context; a foreign operand returns
  /// `ErrorKind::WrongOwner` with
  /// `metadata belongs to a different LLVM context`. An empty operand slice
  /// creates an empty node.
  public func md_node<'ctx>(
    self: *'ctx Context,
    operands: *[Metadata<'ctx>],
  ) -> Result<Metadata<'ctx>, Error> {
    let count = operands.len();
    let mut raw_operands = match Vec::<ffi::LLVMMetadataRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let operand = operands[index];
      let owner = operand.owner;
      let owner_handle = owner.raw_handle();
      if owner_handle as usize != self.raw_handle() as usize {
        return Result::Err(Error::with_message(
          ErrorKind::WrongOwner,
          "metadata belongs to a different LLVM context",
        ));
      }
      raw_operands.push(operand.raw);
      index += 1usize;
    }
    let raw = match ffi::raw_md_node(
      self.raw_handle(),
      raw_operands.as_mut_ptr(),
      count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Metadata::from_raw(raw, self)
  }

  /// Converts metadata in this context to a metadata-as-value handle.
  ///
  /// Metadata from another context returns `ErrorKind::WrongOwner`.
  public func metadata_as_value<'ctx>(
    self: *'ctx Context,
    metadata: Metadata<'ctx>,
  ) -> Result<MetadataValue<'ctx>, Error> {
    let owner = metadata.owner;
    let owner_handle = owner.raw_handle();
    if owner_handle as usize != self.raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "metadata belongs to a different LLVM context",
      ));
    }
    let raw = match ffi::raw_metadata_as_value(self.raw_handle(), metadata.raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    MetadataValue::from_raw(raw, self)
  }
}
