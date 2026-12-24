//! Cast and freeze builders for [`Builder`].
//!
//! Source and destination categories and widths are validated before LLVM is
//! called. Every destination type must belong to the builder's context, and
//! every source value must belong to the builder's module.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use types::Type;
use values::FloatValue;
use values::IntValue;
use values::Value;

const KIND_HALF: u32 = 1u32;
const KIND_FLOAT: u32 = 2u32;
const KIND_DOUBLE: u32 = 3u32;
const KIND_X86_FP80: u32 = 4u32;
const KIND_FP128: u32 = 5u32;
const KIND_PPC_FP128: u32 = 6u32;
const KIND_INTEGER: u32 = 8u32;
const KIND_VECTOR: u32 = 13u32;
const KIND_BFLOAT: u32 = 18u32;
const KIND_BYTE: u32 = 21u32;

func validate_cast_destination<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  destination_type: Type<'ctx>,
) -> Result<(), Error> {
  match builder.ensure_insertable() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match ffi::require_type_context(
    destination_type.raw_handle(),
    builder.raw_context_handle(),
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(())
}

func integer_source_type<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: IntValue<'m, 'ctx>,
) -> Result<ffi::LLVMTypeRef, Error> {
  match builder.ensure_insertable() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    value.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  match value.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_value_type(value.raw_handle())
}

func float_source_type<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: FloatValue<'m, 'ctx>,
) -> Result<ffi::LLVMTypeRef, Error> {
  match builder.ensure_insertable() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    value.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  match value.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_value_type(value.raw_handle())
}

func generic_source_type<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: Value<'m, 'ctx>,
) -> Result<ffi::LLVMTypeRef, Error> {
  match builder.ensure_insertable() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    value.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  let handle = match value.raw_handle() {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  ffi::raw_value_type(handle)
}

/// Returns the bit width of a raw scalar or fixed-vector type.
func cast_type_bit_width(ty: ffi::LLVMTypeRef) -> Result<u64, Error> {
  let kind = ffi::type_kind(ty);
  if kind == KIND_INTEGER {
    let width = match ffi::raw_integer_bit_width(ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    return Result::Ok(width as u64);
  }
  if kind == KIND_BYTE {
    let width = match ffi::raw_byte_bit_width(ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    return Result::Ok(width as u64);
  }
  if kind == KIND_HALF || kind == KIND_BFLOAT {
    return Result::Ok(16u64);
  }
  if kind == KIND_FLOAT {
    return Result::Ok(32u64);
  }
  if kind == KIND_DOUBLE {
    return Result::Ok(64u64);
  }
  if kind == KIND_X86_FP80 {
    return Result::Ok(80u64);
  }
  if kind == KIND_FP128 || kind == KIND_PPC_FP128 {
    return Result::Ok(128u64);
  }
  if kind == KIND_VECTOR {
    let element = match ffi::raw_element_type(ty) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let element_width = match cast_type_bit_width(element) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = match ffi::raw_vector_length(ty) {
      Result::Ok(value) => value as u64,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    return Result::Ok(element_width * count);
  }
  if ffi::type_is_pointer(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "bitcast pointer width is not known without a data layout",
    ));
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "bitcast requires scalar or fixed-vector types",
  ))
}

/// Returns the bit width of a raw LLVM floating-point type.
func cast_float_bits(ty: ffi::LLVMTypeRef) -> Result<u32, Error> {
  let kind = ffi::type_kind(ty);
  if kind == KIND_HALF || kind == KIND_BFLOAT {
    return Result::Ok(16u32);
  }
  if kind == KIND_FLOAT {
    return Result::Ok(32u32);
  }
  if kind == KIND_DOUBLE {
    return Result::Ok(64u32);
  }
  if kind == KIND_X86_FP80 {
    return Result::Ok(80u32);
  }
  if kind == KIND_FP128 || kind == KIND_PPC_FP128 {
    return Result::Ok(128u32);
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "type is not a floating-point type",
  ))
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds an integer truncation to `destination_type`.
  ///
  /// The destination must be an integer type narrower than the source.
  public func build_trunc<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let source_type = match integer_source_type(self, value) {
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
    if !destination_type.is_integer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "trunc destination must be an integer type",
      ));
    }
    let source_width = match ffi::raw_integer_bit_width(source_type) {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_width = match destination_type.integer_bit_width() {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_width <= destination_width {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "trunc requires source width greater than destination width",
      ));
    }
    let raw = match ffi::raw_build_trunc(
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
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a zero extension to `destination_type`.
  ///
  /// The destination must be an integer type wider than the source.
  public func build_zext<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let source_type = match integer_source_type(self, value) {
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
    if !destination_type.is_integer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "zext destination must be an integer type",
      ));
    }
    let source_width = match ffi::raw_integer_bit_width(source_type) {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_width = match destination_type.integer_bit_width() {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_width >= destination_width {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "zext requires destination width greater than source width",
      ));
    }
    let raw = match ffi::raw_build_zext(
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
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a sign extension to `destination_type`.
  ///
  /// The destination must be an integer type wider than the source.
  public func build_sext<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    let source_type = match integer_source_type(self, value) {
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
    if !destination_type.is_integer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "sext destination must be an integer type",
      ));
    }
    let source_width = match ffi::raw_integer_bit_width(source_type) {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_width = match destination_type.integer_bit_width() {
      Result::Ok(width) => width,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_width >= destination_width {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "sext requires destination width greater than source width",
      ));
    }
    let raw = match ffi::raw_build_sext(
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
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point truncation to `destination_type`.
  public func build_fptrunc<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: FloatValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let source_type = match float_source_type(self, value) {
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
    if !destination_type.is_floating_point() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "fptrunc destination must be a floating-point type",
      ));
    }
    let source_bits = match cast_float_bits(source_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_bits = match cast_float_bits(destination_type.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_bits <= destination_bits {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "fptrunc requires source width greater than destination width",
      ));
    }
    let raw = match ffi::raw_build_fptrunc(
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
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a floating-point extension to `destination_type`.
  public func build_fpext<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: FloatValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    let source_type = match float_source_type(self, value) {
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
    if !destination_type.is_floating_point() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "fpext destination must be a floating-point type",
      ));
    }
    let source_bits = match cast_float_bits(source_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let destination_bits = match cast_float_bits(destination_type.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if source_bits >= destination_bits {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "fpext requires destination width greater than source width",
      ));
    }
    let raw = match ffi::raw_build_fpext(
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
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a float-to-unsigned-integer conversion.
  public func build_fptoui<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: FloatValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match float_source_type(self, value) {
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
    if !destination_type.is_integer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "fptoui destination must be an integer type",
      ));
    }
    let raw = match ffi::raw_build_fptoui(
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
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a float-to-signed-integer conversion.
  public func build_fptosi<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: FloatValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match float_source_type(self, value) {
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
    if !destination_type.is_integer() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "fptosi destination must be an integer type",
      ));
    }
    let raw = match ffi::raw_build_fptosi(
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
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an unsigned-integer-to-float conversion.
  public func build_uitofp<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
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
    if !destination_type.is_floating_point() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "uitofp destination must be a floating-point type",
      ));
    }
    let raw = match ffi::raw_build_uitofp(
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
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a signed-integer-to-float conversion.
  public func build_sitofp<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
    destination_type: Type<'ctx>,
    name: *str,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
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
    if !destination_type.is_floating_point() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "sitofp destination must be a floating-point type",
      ));
    }
    let raw = match ffi::raw_build_sitofp(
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
    FloatValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
