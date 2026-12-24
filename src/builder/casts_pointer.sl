//! Pointer, bit, address-space, and freeze builders for [`Builder`].

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use types::Type;
use values::IntValue;
use values::Value;

const KIND_VOID: u32 = 0u32;
const KIND_LABEL: u32 = 7u32;
const KIND_FUNCTION: u32 = 9u32;
const KIND_STRUCT: u32 = 10u32;
const KIND_ARRAY: u32 = 11u32;
const KIND_POINTER: u32 = 12u32;
const KIND_METADATA: u32 = 14u32;
const KIND_TOKEN: u32 = 16u32;
const KIND_SCALABLE_VECTOR: u32 = 17u32;

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds a pointer-to-integer conversion.
  ///
  /// The source must be a pointer value and the destination an integer type.
  public func build_ptrtoint<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let source_type = match generic_source_type(self, value) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_cast_destination(self, destination_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::type_is_pointer(source_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "ptrtoint source must be a pointer value",
      ));
    }
    if !destination_type.is_integer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "ptrtoint destination must be an integer type",
      ));
    }
    let value_handle = match value.raw_handle() {
      Result::Ok(handle) => handle,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_ptrtoint(
      self.raw_handle(),
      value_handle,
      destination_type.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an integer-to-pointer conversion.
  ///
  /// The destination must be a pointer type.
  public func build_inttoptr<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match integer_source_type(self, value) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_cast_destination(self, destination_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !destination_type.is_pointer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "inttoptr destination must be a pointer type",
      ));
    }
    let raw = match ffi::raw_build_inttoptr(
      self.raw_handle(),
      value.raw_handle(),
      destination_type.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a bitcast to `destination_type`.
  ///
  /// Pointer-to-pointer bitcasts must keep the same address space. Scalar and
  /// fixed-vector bitcasts require equal bit widths. Aggregates, scalable
  /// vectors, and pointer-to-non-pointer bitcasts are rejected with
  /// `ErrorKind::InvalidArgument` before LLVM is called.
  public func build_bitcast<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    let source_type = match generic_source_type(self, value) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_cast_destination(self, destination_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if ffi::type_is_pointer(source_type) && destination_type.is_pointer() {
      let source_space = match ffi::raw_pointer_address_space(source_type) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let destination_space = match destination_type.pointer_address_space() {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if source_space != destination_space {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "bitcast cannot change address space; use build_addrspacecast",
        ));
      }
      let value_handle = match value.raw_handle() {
        Result::Ok(handle) => handle,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let raw = match ffi::raw_build_bitcast(
        self.raw_handle(),
        value_handle,
        destination_type.raw_handle(),
        name,
      ) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      return Value::from_raw(raw, (*self).owner, (*self).context);
    }
    if ffi::type_is_pointer(source_type) || destination_type.is_pointer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bitcast cannot convert between pointer and non-pointer types",
      ));
    }
    let source_kind = ffi::type_kind(source_type);
    let destination_kind = ffi::type_kind(destination_type.raw_handle());
    if source_kind == KIND_SCALABLE_VECTOR
      || destination_kind == KIND_SCALABLE_VECTOR
      || source_kind == KIND_STRUCT
      || destination_kind == KIND_STRUCT
      || source_kind == KIND_ARRAY
      || destination_kind == KIND_ARRAY
      || source_kind == KIND_VOID
      || destination_kind == KIND_VOID
      || source_kind == KIND_LABEL
      || destination_kind == KIND_LABEL
      || source_kind == KIND_FUNCTION
      || destination_kind == KIND_FUNCTION
      || source_kind == KIND_METADATA
      || destination_kind == KIND_METADATA
      || source_kind == KIND_TOKEN
      || destination_kind == KIND_TOKEN
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bitcast requires scalar or fixed-vector types",
      ));
    }
    let source_bits = match cast_type_bit_width(source_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_bits = match cast_type_bit_width(destination_type.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_bits != destination_bits {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "bitcast requires source and destination types of the same bit width",
      ));
    }
    let value_handle = match value.raw_handle() {
      Result::Ok(handle) => handle,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_bitcast(
      self.raw_handle(),
      value_handle,
      destination_type.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an address-space cast between pointer types.
  ///
  /// Both types must be pointer types with different address spaces.
  public func build_addrspacecast<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    let source_type = match generic_source_type(self, value) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_cast_destination(self, destination_type) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::type_is_pointer(source_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "addrspacecast source must be a pointer value",
      ));
    }
    if !destination_type.is_pointer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "addrspacecast destination must be a pointer type",
      ));
    }
    let source_space = match ffi::raw_pointer_address_space(source_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_space = match destination_type.pointer_address_space() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_space == destination_space {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "addrspacecast requires different source and destination address spaces",
      ));
    }
    let value_handle = match value.raw_handle() {
      Result::Ok(handle) => handle,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_addrspacecast(
      self.raw_handle(),
      value_handle,
      destination_type.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `freeze` instruction for any first-class value.
  ///
  /// Void, label, function, metadata, and token values are rejected with
  /// `ErrorKind::InvalidArgument` and `freeze requires a first-class value`.
  public func build_freeze<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    let source_type = match generic_source_type(self, value) {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let kind = ffi::type_kind(source_type);
    if kind == KIND_VOID
      || kind == KIND_LABEL
      || kind == KIND_FUNCTION
      || kind == KIND_METADATA
      || kind == KIND_TOKEN
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "freeze requires a first-class value",
      ));
    }
    let value_handle = match value.raw_handle() {
      Result::Ok(handle) => handle,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_freeze(self.raw_handle(), value_handle, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).context)
  }
}
