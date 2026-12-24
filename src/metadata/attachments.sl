//! Metadata attachments on instructions, functions, globals, and values.

module metadata;

use context::Context;
use error::Error;
use error::ErrorKind;
use functions::Function;
use globals::GlobalVariable;
use std::result::Result;
use values::InstructionValue;
use values::Value;

func require_attachment_target(raw: ffi::LLVMValueRef) -> Result<u32, Error> {
  let code = match ffi::raw_value_kind(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code == 25u32 || code == 5u32 || code == 8u32 {
    return Result::Ok(code);
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "value does not support metadata attachments",
  ))
}

func value_metadata<'ctx>(
  raw: ffi::LLVMValueRef,
  context: *'ctx Context,
  kind: *str,
) -> Result<Option<Metadata<'ctx>>, Error> {
  let code = match require_attachment_target(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let kind_id = match context.metadata_kind_id(kind) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw_metadata = if code == 25u32 {
    match ffi::raw_instruction_metadata(raw, kind_id) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  } else {
    match ffi::raw_global_metadata(raw, kind_id) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  };
  match raw_metadata {
    Option::Some(value) => match Metadata::from_raw(value, context) {
      Result::Ok(metadata) => Result::Ok(Option::Some(metadata)),
      Result::Err(error) => Result::Err(error),
    },
    Option::None => Result::Ok(Option::None),
  }
}

func value_set_metadata<'ctx>(
  raw: ffi::LLVMValueRef,
  context: *'ctx Context,
  kind: *str,
  metadata: Metadata<'ctx>,
) -> Result<(), Error> {
  let code = match require_attachment_target(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let kind_id = match context.metadata_kind_id(kind) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_metadata_context(context, metadata) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !metadata_is_node(metadata) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata attachment value must be an MDNode",
    ));
  }
  if code == 25u32 {
    return ffi::raw_instruction_set_metadata(
      context.raw_handle(),
      raw,
      kind_id,
      metadata.raw_handle(),
    );
  }
  ffi::raw_global_set_metadata(raw, kind_id, metadata.raw_handle())
}

func value_erase_metadata(
  raw: ffi::LLVMValueRef,
  context: *Context,
  kind: *str,
) -> Result<(), Error> {
  let code = match require_attachment_target(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let kind_id = match context.metadata_kind_id(kind) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code == 25u32 {
    return ffi::raw_instruction_erase_metadata(raw, kind_id);
  }
  ffi::raw_global_erase_metadata(raw, kind_id)
}

impl<'m, 'ctx> Value<'m, 'ctx> {
  /// Returns the metadata attached to this value under `kind`.
  ///
  /// The kind name uses the IR spelling without the leading `!`. Instructions,
  /// functions, and global variables support attachments; other value kinds
  /// return `ErrorKind::InvalidArgument` with
  /// `value does not support metadata attachments`. Stale values return
  /// `ErrorKind::InvalidArgument` with `value is no longer valid`.
  public func metadata(
    self: *Value<'m, 'ctx>,
    kind: *str,
  ) -> Result<Option<Metadata<'ctx>>, Error> {
    let raw = match self.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_metadata(raw, (*self).context, kind)
  }

  /// Attaches `metadata` to this value under `kind`, replacing any existing
  /// attachment for that kind.
  ///
  /// The kind uses the IR spelling without the leading `!`. `metadata` must
  /// belong to the same context and must be an MDNode; validation and error
  /// kinds match [`Value::metadata`]. Unsupported value kinds return
  /// `ErrorKind::InvalidArgument` with
  /// `value does not support metadata attachments`.
  public func set_metadata(
    self: *Value<'m, 'ctx>,
    kind: *str,
    metadata: Metadata<'ctx>,
  ) -> Result<(), Error> {
    let raw = match self.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_set_metadata(raw, (*self).context, kind, metadata)
  }

  /// Erases the metadata attached to this value under `kind`.
  ///
  /// Erasing an absent kind is a no-op. Validation and unsupported-kind errors
  /// match [`Value::metadata`].
  public func erase_metadata(
    self: *Value<'m, 'ctx>,
    kind: *str,
  ) -> Result<(), Error> {
    let raw = match self.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_erase_metadata(raw, (*self).context, kind)
  }
}

impl<'m, 'ctx> InstructionValue<'m, 'ctx> {
  /// Returns the metadata attachment of this instruction under `kind`.
  public func metadata(
    self: *InstructionValue<'m, 'ctx>,
    kind: *str,
  ) -> Result<Option<Metadata<'ctx>>, Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_metadata((*self).raw_handle(), (*self).context, kind)
  }

  /// Replaces the metadata attachment of this instruction under `kind`.
  public func set_metadata(
    self: *InstructionValue<'m, 'ctx>,
    kind: *str,
    metadata: Metadata<'ctx>,
  ) -> Result<(), Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_set_metadata(
      (*self).raw_handle(),
      (*self).context,
      kind,
      metadata,
    )
  }

  /// Erases the metadata attachment of this instruction under `kind`.
  public func erase_metadata(
    self: *InstructionValue<'m, 'ctx>,
    kind: *str,
  ) -> Result<(), Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_erase_metadata(
      (*self).raw_handle(),
      (*self).context,
      kind,
    )
  }
}

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Returns the metadata attachment of this function under `kind`.
  public func metadata(
    self: *Function<'m, 'ctx>,
    kind: *str,
  ) -> Result<Option<Metadata<'ctx>>, Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_metadata((*self).raw_handle(), (*self).context, kind)
  }

  /// Replaces the metadata attachment of this function under `kind`.
  public func set_metadata(
    self: *Function<'m, 'ctx>,
    kind: *str,
    metadata: Metadata<'ctx>,
  ) -> Result<(), Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_set_metadata(
      (*self).raw_handle(),
      (*self).context,
      kind,
      metadata,
    )
  }

  /// Erases the metadata attachment of this function under `kind`.
  public func erase_metadata(
    self: *Function<'m, 'ctx>,
    kind: *str,
  ) -> Result<(), Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_erase_metadata(
      (*self).raw_handle(),
      (*self).context,
      kind,
    )
  }
}

impl<'m, 'ctx> GlobalVariable<'m, 'ctx> {
  /// Returns the metadata attachment of this global variable under `kind`.
  public func metadata(
    self: *GlobalVariable<'m, 'ctx>,
    kind: *str,
  ) -> Result<Option<Metadata<'ctx>>, Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_metadata((*self).raw_handle(), (*self).context, kind)
  }

  /// Replaces the metadata attachment of this global variable under `kind`.
  public func set_metadata(
    self: *GlobalVariable<'m, 'ctx>,
    kind: *str,
    metadata: Metadata<'ctx>,
  ) -> Result<(), Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_set_metadata(
      (*self).raw_handle(),
      (*self).context,
      kind,
      metadata,
    )
  }

  /// Erases the metadata attachment of this global variable under `kind`.
  public func erase_metadata(
    self: *GlobalVariable<'m, 'ctx>,
    kind: *str,
  ) -> Result<(), Error> {
    match self.to_value() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    value_erase_metadata(
      (*self).raw_handle(),
      (*self).context,
      kind,
    )
  }
}
