//! LLVM attributes: enum and string handles, the enum attribute catalog,
//! and validated function, parameter, return, and call-site attachment.
//!
//! [`Attribute`] is a `Copy` borrowed handle whose region ties it to the
//! [`Context`] that created it. [`AttributeLocation`] names a return slot,
//! the function slot, or a zero-based parameter slot. Enum attribute
//! applicability and parameter bounds are validated before LLVM is called;
//! type attributes and constant-range attributes are separate LLVM classes
//! that this module does not construct.

module attributes;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// The slot on a function or call site that receives an attribute.
///
/// Parameters are numbered from zero in declaration order. The LLVM C API
/// uses one-based parameter indices internally; this type translates them.
public enum AttributeLocation {
  /// The return value slot.
  Return,
  /// The function or call instruction slot.
  Function,
  /// A parameter slot, numbered from zero.
  Parameter(usize),
}

impl Copy for AttributeLocation {}

impl Clone for AttributeLocation {
  func clone(self: *AttributeLocation) -> AttributeLocation {
    *self
  }
}

impl PartialEq for AttributeLocation {
  func eq(self: *AttributeLocation, other: *AttributeLocation) -> bool {
    match *self {
      AttributeLocation::Return => match *other {
        AttributeLocation::Return => true,
        _ => false,
      },
      AttributeLocation::Function => match *other {
        AttributeLocation::Function => true,
        _ => false,
      },
      AttributeLocation::Parameter(left) => match *other {
        AttributeLocation::Parameter(right) => left == right,
        _ => false,
      },
    }
  }
}

impl Eq for AttributeLocation {}

/// The storage category of an LLVM attribute.
public enum AttributeKind {
  /// An enum or integer attribute from [`EnumAttribute`].
  Enum,
  /// A key/value string attribute.
  String,
  /// A type attribute; queries can observe it but construction is not exposed
  /// in this slice.
  Type,
}

impl Copy for AttributeKind {}

impl Clone for AttributeKind {
  func clone(self: *AttributeKind) -> AttributeKind {
    *self
  }
}

impl PartialEq for AttributeKind {
  func eq(self: *AttributeKind, other: *AttributeKind) -> bool {
    match *self {
      AttributeKind::Enum => match *other {
        AttributeKind::Enum => true,
        _ => false,
      },
      AttributeKind::String => match *other {
        AttributeKind::String => true,
        _ => false,
      },
      AttributeKind::Type => match *other {
        AttributeKind::Type => true,
        _ => false,
      },
    }
  }
}

impl Eq for AttributeKind {}

/// Validates that a zero-based parameter index is inside a parameter list.
func validate_attribute_parameter_index(
  index: usize,
  parameter_count: usize,
) -> Result<(), Error> {
  if index >= parameter_count {
    let message = format!("parameter index {} is out of bounds", index);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(())
}

/// Converts a public location into its LLVM attribute index.
func attribute_slot_index(
  location: AttributeLocation,
  parameter_count: usize,
) -> Result<u32, Error> {
  match location {
    AttributeLocation::Return => Result::Ok(0u32),
    AttributeLocation::Function => Result::Ok(4_294_967_295u32),
    AttributeLocation::Parameter(index) => {
      match validate_attribute_parameter_index(index, parameter_count) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      // `index + 1` fits u32 because it is smaller than the u32 count of
      // parameters in a valid LLVM function or call.
      Result::Ok((index + 1usize) as u32)
    }
  }
}

/// Converts an enum catalog entry into a validated non-zero LLVM kind code.
func enum_attribute_code(kind: EnumAttribute) -> Result<u32, Error> {
  if !kind.is_known() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "unknown enum attribute kind",
    ));
  }
  Result::Ok(kind.code())
}

/// Validates that an enum attribute applies to a location.
func validate_enum_attribute_location(
  kind: EnumAttribute,
  location: AttributeLocation,
) -> Result<(), Error> {
  let allowed = match location {
    AttributeLocation::Return => kind.allows_return(),
    AttributeLocation::Function => kind.allows_function(),
    AttributeLocation::Parameter(_) => kind.allows_parameter(),
  };
  if !allowed {
    let message = format!(
      "attribute '{}' does not apply at this location",
      kind.name(),
    );
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  Result::Ok(())
}
