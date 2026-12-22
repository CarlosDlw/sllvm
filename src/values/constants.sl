//! Constant constructors on [`Context`].
//!
//! Every constructor validates context ownership, type category, and operand
//! types in the FFI layer before LLVM is called. Invalid inputs return typed
//! `Error` values instead of LLVM assertions or corrupt IR.

module values;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;
use types::Type;

func constant_from_raw<'ctx>(
  raw: ffi::LLVMValueRef,
  context: *'ctx Context,
) -> Result<ConstantValue<'ctx>, Error> {
  ConstantValue::from_raw(raw, context)
}

func raw_constant_handles<'ctx>(
  values: *[ConstantValue<'ctx>],
) -> Result<Vec<ffi::LLVMValueRef>, Error> {
  let count = values.len();
  let mut output = match Vec::<ffi::LLVMValueRef>::try_with_capacity(count) {
    Result::Ok(raw) => raw,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    output.push(values[index].raw);
    index += 1usize;
  }
  Result::Ok(output)
}

impl Context {
  /// Returns a null constant of a sized type in this context.
  ///
  /// A non-sized type returns `ErrorKind::InvalidArgument` with
  /// `type must be sized to form a constant`. A type from another context
  /// returns `ErrorKind::WrongOwner`.
  public func const_null<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_null(self.raw_handle(), ty.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an all-ones constant for an integer or byte type.
  ///
  /// Other type categories return `ErrorKind::InvalidArgument` with
  /// `type is not an integer or byte type`.
  public func const_all_ones<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_all_ones(self.raw_handle(), ty.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an undef constant of a sized type in this context.
  public func const_undef<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_undef(self.raw_handle(), ty.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a poison constant of a sized type in this context.
  public func const_poison<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_poison(self.raw_handle(), ty.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a pointer-null constant for a pointer type.
  ///
  /// Other type categories return `ErrorKind::InvalidArgument` with
  /// `type is not a pointer type`.
  public func const_pointer_null<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_pointer_null(self.raw_handle(), ty.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an integer constant built from the low bits of `value`.
  ///
  /// When `sign_extend` is true, LLVM sign-extends `value`; otherwise it
  /// zero-extends. The type must be an integer type in this context.
  public func const_int<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    value: u64,
    sign_extend: bool,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_int(
      self.raw_handle(),
      ty.raw_handle(),
      value,
      sign_extend,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an integer constant from 64-bit little-endian words.
  ///
  /// An empty word slice produces zero. Bits above the target width are
  /// truncated by LLVM.
  public func const_int_words<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    words: *[u64],
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_int_words(
      self.raw_handle(),
      ty.raw_handle(),
      words,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an integer constant parsed from `text` in `radix`.
  ///
  /// `radix` must be in `2..=36`; the literal may have an optional `+` or `-`
  /// sign and must contain only digits valid for the radix. Invalid input
  /// returns `ErrorKind::InvalidArgument` with `invalid integer literal`
  /// before LLVM is called.
  public func const_int_of_string<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    text: *str,
    radix: u32,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_int_from_string(
      self.raw_handle(),
      ty.raw_handle(),
      text,
      radix,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a byte constant built from the low bits of `value`.
  public func const_byte<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    value: u64,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_byte(
      self.raw_handle(),
      ty.raw_handle(),
      value,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a byte constant from 64-bit little-endian words.
  public func const_byte_words<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    words: *[u64],
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_byte_words(
      self.raw_handle(),
      ty.raw_handle(),
      words,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a byte constant parsed from `text` in `radix`.
  public func const_byte_of_string<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    text: *str,
    radix: u32,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_byte_from_string(
      self.raw_handle(),
      ty.raw_handle(),
      text,
      radix,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a floating-point constant from an `f64` value.
  public func const_real<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    value: f64,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_real(
      self.raw_handle(),
      ty.raw_handle(),
      value,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a floating-point constant from exact bit-pattern words.
  ///
  /// Half, bfloat, float, and double require one 64-bit word; x86_fp80, fp128,
  /// and ppc_fp128 require two words. A different count returns
  /// `ErrorKind::InvalidArgument`.
  public func const_real_from_bits<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    words: *[u64],
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_real_from_bits(
      self.raw_handle(),
      ty.raw_handle(),
      words,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a floating-point constant parsed from `text`.
  ///
  /// The literal grammar accepts a sign, decimal or hexadecimal float syntax,
  /// `inf` (with an optional sign), and lowercase `nan` or `snan` (with an
  /// optional minus sign). Invalid text returns `ErrorKind::InvalidArgument`
  /// with `invalid floating-point literal` before LLVM is called.
  public func const_real_of_string<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
    text: *str,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_real_from_string(
      self.raw_handle(),
      ty.raw_handle(),
      text,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a string constant from raw bytes.
  ///
  /// When `null_terminate` is true, LLVM includes a terminating zero byte in
  /// the string data. Embedded NUL bytes in `bytes` are preserved.
  public func const_string<'ctx>(
    self: *'ctx Context,
    bytes: *[u8],
    null_terminate: bool,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_string(
      self.raw_handle(),
      bytes,
      null_terminate,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an anonymous literal struct constant from `fields`.
  public func const_struct<'ctx>(
    self: *'ctx Context,
    fields: *[ConstantValue<'ctx>],
    packed: bool,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let mut raw_fields = match raw_constant_handles(fields) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_const_struct_literal(
      self.raw_handle(),
      raw_fields.as_mut_ptr(),
      fields.len(),
      packed,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a constant of an existing non-opaque struct type.
  ///
  /// The number and types of `fields` must match the struct body. A mismatch
  /// returns `ErrorKind::InvalidArgument` with a message naming the required
  /// count or the mismatching field index.
  public func const_named_struct<'ctx>(
    self: *'ctx Context,
    struct_type: Type<'ctx>,
    fields: *[ConstantValue<'ctx>],
  ) -> Result<ConstantValue<'ctx>, Error> {
    let mut raw_fields = match raw_constant_handles(fields) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_const_named_struct(
      self.raw_handle(),
      struct_type.raw_handle(),
      raw_fields.as_mut_ptr(),
      fields.len(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an array constant of `element_type` from `elements`.
  public func const_array<'ctx>(
    self: *'ctx Context,
    element_type: Type<'ctx>,
    elements: *[ConstantValue<'ctx>],
  ) -> Result<ConstantValue<'ctx>, Error> {
    let mut raw_elements = match raw_constant_handles(elements) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_const_array(
      self.raw_handle(),
      element_type.raw_handle(),
      raw_elements.as_mut_ptr(),
      elements.len(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a data-array constant from host-endian raw bytes.
  ///
  /// The element type must be i8, i16, i32, i64, half, bfloat, float, or
  /// double, and the byte length must be a multiple of the element byte size.
  public func const_data_array<'ctx>(
    self: *'ctx Context,
    element_type: Type<'ctx>,
    bytes: *[u8],
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_data_array(
      self.raw_handle(),
      element_type.raw_handle(),
      bytes,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a fixed vector constant from scalar `elements`.
  ///
  /// At least one element is required; all elements must have one common valid
  /// vector element type.
  public func const_vector<'ctx>(
    self: *'ctx Context,
    elements: *[ConstantValue<'ctx>],
  ) -> Result<ConstantValue<'ctx>, Error> {
    let mut raw_elements = match raw_constant_handles(elements) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_const_vector(
      self.raw_handle(),
      raw_elements.as_mut_ptr(),
      elements.len(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an authenticated pointer constant.
  ///
  /// The pointer and address discriminator must be pointer constants, the key
  /// must be an i32 integer constant, and the discriminator must be an i64
  /// integer constant.
  public func const_pointer_auth<'ctx>(
    self: *'ctx Context,
    pointer: ConstantValue<'ctx>,
    key: ConstantValue<'ctx>,
    discriminator: ConstantValue<'ctx>,
    address_discriminator: ConstantValue<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_pointer_auth(
      self.raw_handle(),
      pointer.raw,
      key.raw,
      discriminator.raw,
      address_discriminator.raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns an `alignof` constant expression for a sized type.
  public func const_align_of<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_align_of(self.raw_handle(), ty.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }

  /// Returns a `sizeof` constant expression for a sized type.
  public func const_size_of<'ctx>(
    self: *'ctx Context,
    ty: Type<'ctx>,
  ) -> Result<ConstantValue<'ctx>, Error> {
    let raw = match ffi::raw_const_size_of(self.raw_handle(), ty.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    constant_from_raw(raw, self)
  }
}
