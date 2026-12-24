//! Context-owned attribute handles and constructors.

module attributes;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// A borrowed, context-owned LLVM attribute.
///
/// LLVM owns attribute storage for the lifetime of the context; this handle
/// never disposes it. Copying an `Attribute` copies the handle and the context
/// loan. Dropping or mutably borrowing the context while the handle is live is
/// a compile error.
public struct Attribute<'ctx> {
  raw: ffi::LLVMAttributeRef,
  owner: *'ctx Context,
}

impl<'ctx> Copy for Attribute<'ctx> {}

impl<'ctx> Clone for Attribute<'ctx> {
  func clone(self: *Attribute<'ctx>) -> Attribute<'ctx> {
    *self
  }
}

impl<'ctx> Attribute<'ctx> {
  /// Wraps a live LLVM attribute handle.
  internal func from_raw(
    raw: ffi::LLVMAttributeRef,
    owner: *'ctx Context,
  ) -> Result<Attribute<'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
    Result::Ok(Attribute { raw: raw, owner: owner })
  }

  /// Returns the private LLVM attribute handle.
  internal func raw_handle(self: *Attribute<'ctx>) -> ffi::LLVMAttributeRef {
    (*self).raw
  }

  /// Returns the private LLVM context handle of the owning context.
  internal func raw_context_handle(
    self: *Attribute<'ctx>,
  ) -> ffi::LLVMContextRef {
    (*self).owner.raw_handle()
  }

  /// Returns the context that owns this attribute.
  public func context(self: *Attribute<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Reports whether both handles name the same LLVM attribute.
  public func is_same(self: *Attribute<'ctx>, other: Attribute<'ctx>) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Reports whether this attribute is an enum or integer attribute.
  public func is_enum_attribute(self: *Attribute<'ctx>) -> bool {
    ffi::raw_attribute_is_enum((*self).raw)
  }

  /// Reports whether this attribute is a string attribute.
  public func is_string_attribute(self: *Attribute<'ctx>) -> bool {
    ffi::raw_attribute_is_string((*self).raw)
  }

  /// Reports whether this attribute is a type attribute.
  public func is_type_attribute(self: *Attribute<'ctx>) -> bool {
    ffi::raw_attribute_is_type((*self).raw)
  }

  /// Returns the storage category of this attribute.
  ///
  /// An unrecognized attribute category returns `ErrorKind::InvalidArgument`
  /// with `unknown attribute kind`.
  public func kind(self: *Attribute<'ctx>) -> Result<AttributeKind, Error> {
    if self.is_enum_attribute() {
      return Result::Ok(AttributeKind::Enum);
    }
    if self.is_string_attribute() {
      return Result::Ok(AttributeKind::String);
    }
    if self.is_type_attribute() {
      return Result::Ok(AttributeKind::Type);
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown attribute kind",
    ))
  }

  /// Returns the catalog entry of this enum attribute.
  ///
  /// A non-enum attribute returns `ErrorKind::InvalidArgument` with
  /// `attribute is not an enum attribute`.
  public func enum_kind(self: *Attribute<'ctx>) -> Result<EnumAttribute, Error> {
    if !self.is_enum_attribute() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "attribute is not an enum attribute",
      ));
    }
    let code = match ffi::raw_attribute_enum_kind((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(EnumAttribute::from_code(code))
  }

  /// Returns the integer payload of this enum attribute.
  ///
  /// Pure enum attributes return zero. A non-enum attribute returns
  /// `ErrorKind::InvalidArgument` with `attribute is not an enum attribute`.
  public func enum_value(self: *Attribute<'ctx>) -> Result<u64, Error> {
    if !self.is_enum_attribute() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "attribute is not an enum attribute",
      ));
    }
    ffi::raw_attribute_enum_value((*self).raw)
  }

  /// Returns the key of this string attribute.
  ///
  /// A non-string attribute returns `ErrorKind::InvalidArgument` with
  /// `attribute is not a string attribute`.
  public func string_key(self: *Attribute<'ctx>) -> Result<String, Error> {
    if !self.is_string_attribute() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "attribute is not a string attribute",
      ));
    }
    ffi::raw_attribute_string_key((*self).raw)
  }

  /// Returns the value of this string attribute.
  ///
  /// A non-string attribute returns `ErrorKind::InvalidArgument` with
  /// `attribute is not a string attribute`.
  public func string_value(self: *Attribute<'ctx>) -> Result<String, Error> {
    if !self.is_string_attribute() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "attribute is not a string attribute",
      ));
    }
    ffi::raw_attribute_string_value((*self).raw)
  }
}

impl Context {
  /// Creates an enum attribute without an integer payload.
  ///
  /// `kind` must be a known pure enum attribute. Unknown kinds return
  /// `ErrorKind::InvalidArgument` with `unknown enum attribute kind`; integer
  /// attributes that take a payload return `ErrorKind::InvalidArgument` with
  /// `enum attribute 'NAME' requires a value`.
  public func enum_attribute<'ctx>(
    self: *'ctx Context,
    kind: EnumAttribute,
  ) -> Result<Attribute<'ctx>, Error> {
    let code = match enum_attribute_code(kind) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if kind.takes_value() {
      let message = format!(
        "enum attribute '{}' requires a value",
        kind.name(),
      );
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    let raw = match ffi::raw_create_enum_attribute(self.raw_handle(), code, 0u64) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Attribute::from_raw(raw, self)
  }

  /// Creates an enum attribute with an integer payload.
  ///
  /// `kind` must be a known integer attribute. Pure enum attributes return
  /// `ErrorKind::InvalidArgument` with
  /// `enum attribute 'NAME' does not take a value`. Alignment attributes
  /// (`align` and `alignstack`) require a non-zero power-of-two value; zero or
  /// a non-power-of-two returns `ErrorKind::InvalidArgument` with
  /// `alignment attribute must be a non-zero power of two`.
  public func enum_attribute_with_value<'ctx>(
    self: *'ctx Context,
    kind: EnumAttribute,
    value: u64,
  ) -> Result<Attribute<'ctx>, Error> {
    let code = match enum_attribute_code(kind) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !kind.takes_value() {
      let message = format!(
        "enum attribute '{}' does not take a value",
        kind.name(),
      );
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    match kind {
      EnumAttribute::Alignment => {
        if value == 0u64 || (value & (value - 1u64)) != 0u64 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "alignment attribute must be a non-zero power of two",
          ));
        }
      }
      EnumAttribute::StackAlignment => {
        if value == 0u64 || (value & (value - 1u64)) != 0u64 {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "alignment attribute must be a non-zero power of two",
          ));
        }
      }
      _ => {}
    }
    let raw = match ffi::raw_create_enum_attribute(self.raw_handle(), code, value) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Attribute::from_raw(raw, self)
  }

  /// Creates a string attribute with `key` and `value`.
  ///
  /// An empty key returns `ErrorKind::InvalidArgument` with
  /// `string attribute key cannot be empty`; an interior zero byte in either
  /// string returns `ErrorKind::NulInString`.
  public func string_attribute<'ctx>(
    self: *'ctx Context,
    key: *str,
    value: *str,
  ) -> Result<Attribute<'ctx>, Error> {
    let raw = match ffi::raw_create_string_attribute(self.raw_handle(), key, value) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Attribute::from_raw(raw, self)
  }
}
