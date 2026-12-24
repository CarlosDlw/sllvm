//! Metadata queries, context constructors, and metadata kind ids.

module metadata;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// Requires `metadata` to belong to `context`.
func require_metadata_context<'ctx>(
  context: *'ctx Context,
  metadata: Metadata<'ctx>,
) -> Result<(), Error> {
  if metadata.context().raw_handle() as usize != context.raw_handle() as usize {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "metadata belongs to a different LLVM context",
    ));
  }
  Result::Ok(())
}

impl<'ctx> Metadata<'ctx> {
  /// Returns the metadata category.
  public func kind(self: *Metadata<'ctx>) -> MetadataKind {
    MetadataKind::from_code(ffi::raw_metadata_kind((*self).raw))
  }

  /// Returns the node operands as metadata handles.
  ///
  /// A non-node metadata value returns `Option::None`; an empty node returns
  /// `Option::Some` with an empty vector.
  public func node_operands(
    self: *Metadata<'ctx>,
  ) -> Result<Option<Vec<Metadata<'ctx>>>, Error> {
    let value = match self.as_value() {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_operands = match value.node_operands() {
      Result::Ok(Option::Some(items)) => items,
      Result::Ok(Option::None) => {
        return Result::Ok(Option::None);
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raw_operands.len();
    let mut operands = match Vec::<Metadata<'ctx>>::try_with_capacity(count) {
      Result::Ok(items) => items,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let mut item = raw_operands[index];
      let metadata = match item.as_metadata() {
        Result::Ok(parsed) => parsed,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      operands.push(metadata);
      index += 1usize;
    }
    Result::Ok(Option::Some(operands))
  }

  /// Returns the number of node operands, or `Option::None` for a non-node.
  public func operand_count(
    self: *Metadata<'ctx>,
  ) -> Result<Option<usize>, Error> {
    match self.node_operands() {
      Result::Ok(Option::Some(items)) => Result::Ok(Option::Some(items.len())),
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the node operand at `index`.
  ///
  /// A non-node returns `ErrorKind::InvalidArgument` with
  /// `metadata is not a node`. An out-of-range index returns
  /// `ErrorKind::InvalidArgument` with
  /// `metadata operand index N is out of bounds`.
  public func operand(
    self: *Metadata<'ctx>,
    index: usize,
  ) -> Result<Metadata<'ctx>, Error> {
    let items = match self.node_operands() {
      Result::Ok(Option::Some(value)) => value,
      Result::Ok(Option::None) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "metadata is not a node",
        ));
      }
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index >= items.len() {
      let message = format!("metadata operand index {} is out of bounds", index);
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    Result::Ok(items[index])
  }

  /// Returns the string bytes when this metadata is an MDString.
  ///
  /// Embedded NUL bytes are preserved; a non-string returns `Option::None`.
  public func string_bytes(
    self: *Metadata<'ctx>,
  ) -> Result<Option<Vec<u8>>, Error> {
    let value = match self.as_value() {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value.string_bytes()
  }

  /// Returns the string text when this metadata is an MDString.
  ///
  /// Non-UTF-8 bytes return `ErrorKind::InvalidUtf8`; a non-string returns
  /// `Option::None`.
  public func string(self: *Metadata<'ctx>) -> Result<Option<String>, Error> {
    let value = match self.as_value() {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value.string()
  }

  /// Returns the metadata in LLVM's printed textual form.
  public func print_to_string(self: *Metadata<'ctx>) -> Result<String, Error> {
    let value = match self.as_value() {
      Result::Ok(item) => item,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value.print_to_string()
  }
}

impl Context {
  /// Creates a metadata tuple in this context from metadata operands.
  ///
  /// This is the named tuple form of [`Context::md_node`]; every operand must
  /// belong to this context and an empty slice creates an empty tuple.
  public func md_tuple<'ctx>(
    self: *'ctx Context,
    operands: *[Metadata<'ctx>],
  ) -> Result<Metadata<'ctx>, Error> {
    self.md_node(operands)
  }

  /// Registers or looks up a metadata kind id in this context.
  ///
  /// The `name` uses the IR spelling without the leading `!` (for example
  /// `"tbaa"` or `"range"`). An empty name returns `ErrorKind::InvalidArgument`
  /// with `metadata kind name must not be empty`; a name starting with `!`
  /// returns `ErrorKind::InvalidArgument` with
  /// `metadata kind name must not start with '!'`; an interior zero byte
  /// returns `ErrorKind::NulInString`.
  public func metadata_kind_id(self: *Context, name: *str) -> Result<u32, Error> {
    ffi::raw_metadata_kind_id(self.raw_handle(), name)
  }
}
