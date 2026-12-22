//! Internal scalar and string constant constructors and constant queries.
//!
//! Every constructor checks the type category and context before calling
//! LLVM. Numeric string constructors also validate the literal grammar, so an
//! invalid string returns a typed error instead of silently producing zero or
//! a truncated value.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func constant_result(raw: LLVMValueRef) -> Result<LLVMValueRef, Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

func ensure_type_context_and_kind(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  integer_allowed: bool,
  byte_allowed: bool,
  floating_allowed: bool,
  pointer_allowed: bool,
) -> Result<(), Error> {
  match require_type_context(ty, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_sized(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type must be sized to form a constant",
    ));
  }
  let valid = (integer_allowed && type_is_integer(ty))
    || (byte_allowed && type_is_byte(ty))
    || (floating_allowed && type_is_floating(ty))
    || (pointer_allowed && type_is_pointer(ty));
  if !valid {
    if byte_allowed && !integer_allowed && !floating_allowed && !pointer_allowed {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "type is not a byte type",
      ));
    }
    if integer_allowed && !byte_allowed && !floating_allowed && !pointer_allowed {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "type is not an integer type",
      ));
    }
    if floating_allowed && !integer_allowed && !byte_allowed && !pointer_allowed {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "type is not a floating-point type",
      ));
    }
    if pointer_allowed && !integer_allowed && !byte_allowed && !floating_allowed {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "type is not a pointer type",
      ));
    }
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type does not support this constant",
    ));
  }
  Result::Ok(())
}

/// Creates a null constant of a sized type in `context`.
internal func raw_const_null(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  match require_constant_type(context, ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is sized and context-owned, so LLVM can build its null value.
  constant_result(unsafe { LLVMConstNull(ty) })
}

/// Creates an undef constant of a sized type in `context`.
internal func raw_const_undef(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  match require_constant_type(context, ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is sized and context-owned, so LLVM can build its undef value.
  constant_result(unsafe { LLVMGetUndef(ty) })
}

/// Creates a poison constant of a sized type in `context`.
internal func raw_const_poison(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  match require_constant_type(context, ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is sized and context-owned, so LLVM can build its poison value.
  constant_result(unsafe { LLVMGetPoison(ty) })
}

/// Creates an all-ones constant for an integer or byte type.
internal func raw_const_all_ones(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  match require_type_context(ty, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_integer(ty) && !type_is_byte(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not an integer or byte type",
    ));
  }
  // LLVM supports all-ones for integer and byte types; other categories can
  // crash inside LLVM.
  constant_result(unsafe { LLVMConstAllOnes(ty) })
}

/// Creates a pointer null constant for a pointer type.
internal func raw_const_pointer_null(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  match require_type_context(ty, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_pointer(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a pointer type",
    ));
  }
  // LLVM requires a pointer type for a pointer-null constant.
  constant_result(unsafe { LLVMConstPointerNull(ty) })
}

/// Creates an integer constant from the low bits of `value`.
internal func raw_const_int(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  value: u64,
  sign_extend: bool,
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, true, false, false, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let flag: LLVMBool = if sign_extend { 1 } else { 0 };
  // The type is a live integer type and `value` is the exact C payload.
  constant_result(unsafe { LLVMConstInt(ty, value, flag) })
}

/// Creates an arbitrary-precision integer constant from 64-bit words.
internal func raw_const_int_words(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  words: *[u64],
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, true, false, false, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let count = words.len();
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many integer constant words",
    ));
  }
  let mut copy = match Vec::<u64>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    copy.push(words[index]);
    index += 1usize;
  }
  let mut dummy = 0u64;
  let pointer: *raw u64 = if count == 0usize {
    (&mut dummy as *raw mut u64) as *raw u64
  } else {
    copy.as_mut_ptr() as *raw u64
  };
  // The integer type is live and the copied word buffer holds `count` words.
  constant_result(unsafe {
    LLVMConstIntOfArbitraryPrecision(ty, count as c_uint, pointer)
  })
}

func digit_value(byte: u8) -> u32 {
  if byte >= 48u8 && byte <= 57u8 {
    return byte as u32 - 48u32;
  }
  if byte >= 65u8 && byte <= 90u8 {
    return byte as u32 - 65u32 + 10u32;
  }
  if byte >= 97u8 && byte <= 122u8 {
    return byte as u32 - 97u32 + 10u32;
  }
  100u32
}

func validate_integer_literal(text: *str, radix: u32) -> Result<(), Error> {
  let bytes = text.as_bytes();
  let length = bytes.len();
  if length == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid integer literal",
    ));
  }
  let mut index = 0usize;
  let first = bytes[0];
  if first == 43u8 || first == 45u8 {
    index = 1usize;
  }
  if index >= length {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid integer literal",
    ));
  }
  while index < length {
    let value = digit_value(bytes[index]);
    if value >= radix {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "invalid integer literal",
      ));
    }
    index += 1usize;
  }
  Result::Ok(())
}

/// Creates an integer constant parsed from a validated literal string.
internal func raw_const_int_from_string(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  text: *str,
  radix: u32,
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, true, false, false, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if radix < 2u32 || radix > 36u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "radix must be between 2 and 36",
    ));
  }
  match validate_integer_literal(text, radix) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if text.as_bytes().len() > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer literal is too long",
    ));
  }
  let c_text = match to_c_string(text) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The type and C string stay live for the call; length fits C unsigned.
  constant_result(unsafe {
    LLVMConstIntOfStringAndSize(
      ty,
      c_text.as_c_char_ptr(),
      c_text.len() as c_uint,
      radix as u8,
    )
  })
}

/// Creates a byte constant from the low bits of `value`.
internal func raw_const_byte(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  value: u64,
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, false, true, false, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is a live byte type and `value` is the exact C payload.
  constant_result(unsafe { LLVMConstByte(ty, value) })
}

/// Creates an arbitrary-precision byte constant from 64-bit words.
internal func raw_const_byte_words(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  words: *[u64],
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, false, true, false, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let count = words.len();
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many byte constant words",
    ));
  }
  let mut copy = match Vec::<u64>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    copy.push(words[index]);
    index += 1usize;
  }
  let mut dummy = 0u64;
  let pointer: *raw u64 = if count == 0usize {
    (&mut dummy as *raw mut u64) as *raw u64
  } else {
    copy.as_mut_ptr() as *raw u64
  };
  // The byte type is live and the copied word buffer holds `count` words.
  constant_result(unsafe {
    LLVMConstByteOfArbitraryPrecision(ty, count as c_uint, pointer)
  })
}

/// Creates a byte constant parsed from a validated literal string.
internal func raw_const_byte_from_string(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  text: *str,
  radix: u32,
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, false, true, false, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if radix < 2u32 || radix > 36u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "radix must be between 2 and 36",
    ));
  }
  match validate_integer_literal(text, radix) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_text = match to_c_string(text) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The byte type and C string stay live for the call.
  constant_result(unsafe {
    LLVMConstByteOfStringAndSize(
      ty,
      c_text.as_c_char_ptr(),
      c_text.len() as size_t,
      radix as u8,
    )
  })
}

func remaining_matches_keyword(
  bytes: *[u8],
  start: usize,
  keyword: *str,
) -> bool {
  let keyword_bytes = keyword.as_bytes();
  let keyword_length = keyword_bytes.len();
  if bytes.len() - start != keyword_length {
    return false;
  }
  let mut index = 0usize;
  while index < keyword_length {
    if bytes[start + index] != keyword_bytes[index] {
      return false;
    }
    index += 1usize;
  }
  true
}

func validate_decimal_digits(
  bytes: *[u8],
  start: usize,
  end: usize,
) -> (usize, bool) {
  let mut index = start;
  let mut found = false;
  while index < end {
    let byte = bytes[index];
    if byte < 48u8 || byte > 57u8 {
      break;
    }
    found = true;
    index += 1usize;
  }
  (index, found)
}

func validate_hex_digits(
  bytes: *[u8],
  start: usize,
  end: usize,
) -> (usize, bool) {
  let mut index = start;
  let mut found = false;
  while index < end {
    let digit = digit_value(bytes[index]);
    if digit >= 16u32 {
      break;
    }
    found = true;
    index += 1usize;
  }
  (index, found)
}

func validate_real_literal(text: *str) -> Result<(), Error> {
  let bytes = text.as_bytes();
  let length = bytes.len();
  if length == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid floating-point literal",
    ));
  }
  let mut index = 0usize;
  let first = bytes[0];
  let has_plus = first == 43u8;
  if first == 43u8 || first == 45u8 {
    index = 1usize;
  }
  if index >= length {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid floating-point literal",
    ));
  }
  // Only spellings that LLVM parses as infinity or NaN are accepted here.
  // Other longer or differently cased words make LLVM return zero silently.
  if remaining_matches_keyword(bytes, index, "inf") {
    return Result::Ok(());
  }
  if !has_plus
    && (remaining_matches_keyword(bytes, index, "nan")
      || remaining_matches_keyword(bytes, index, "snan"))
  {
    return Result::Ok(());
  }
  if length - index >= 2usize
    && bytes[index] == 48u8
    && (bytes[index + 1usize] == 120u8 || bytes[index + 1usize] == 88u8)
  {
    index += 2usize;
    let int_scan = validate_hex_digits(bytes, index, length);
    index = int_scan.0;
    let int_found = int_scan.1;
    let mut frac_found = false;
    if index < length && bytes[index] == 46u8 {
      index += 1usize;
      let frac_scan = validate_hex_digits(bytes, index, length);
      index = frac_scan.0;
      frac_found = frac_scan.1;
    }
    if !int_found && !frac_found {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "invalid floating-point literal",
      ));
    }
    if index < length && (bytes[index] == 112u8 || bytes[index] == 80u8) {
      index += 1usize;
      if index < length && (bytes[index] == 43u8 || bytes[index] == 45u8) {
        index += 1usize;
      }
      let exp_scan = validate_decimal_digits(bytes, index, length);
      index = exp_scan.0;
      if !exp_scan.1 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "invalid floating-point literal",
        ));
      }
    }
    if index != length {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "invalid floating-point literal",
      ));
    }
    return Result::Ok(());
  }
  let int_scan = validate_decimal_digits(bytes, index, length);
  index = int_scan.0;
  let int_found = int_scan.1;
  let mut frac_found = false;
  if index < length && bytes[index] == 46u8 {
    index += 1usize;
    let frac_scan = validate_decimal_digits(bytes, index, length);
    index = frac_scan.0;
    frac_found = frac_scan.1;
  }
  if !int_found && !frac_found {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid floating-point literal",
    ));
  }
  if index < length && (bytes[index] == 101u8 || bytes[index] == 69u8) {
    index += 1usize;
    if index < length && (bytes[index] == 43u8 || bytes[index] == 45u8) {
      index += 1usize;
    }
    let exp_scan = validate_decimal_digits(bytes, index, length);
    index = exp_scan.0;
    if !exp_scan.1 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "invalid floating-point literal",
      ));
    }
  }
  if index != length {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid floating-point literal",
    ));
  }
  Result::Ok(())
}

/// Creates a floating-point constant from an `f64` value.
internal func raw_const_real(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  value: f64,
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, false, false, true, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The type is a live floating-point type; LLVM rounds the `f64` payload.
  constant_result(unsafe { LLVMConstReal(ty, value) })
}

func floating_word_count(ty: LLVMTypeRef) -> Result<u32, Error> {
  let kind = type_kind(ty);
  if kind == KIND_HALF || kind == KIND_BFLOAT || kind == KIND_FLOAT || kind == KIND_DOUBLE {
    return Result::Ok(1u32);
  }
  if kind == KIND_X86_FP80 || kind == KIND_FP128 || kind == KIND_PPC_FP128 {
    return Result::Ok(2u32);
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "type is not a floating-point type",
  ))
}

/// Creates a floating-point constant from its exact bit patterns.
internal func raw_const_real_from_bits(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  words: *[u64],
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, false, false, true, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let required = match floating_word_count(ty) {
    Result::Ok(value) => value as usize,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if words.len() != required {
    let message = format!(
      "floating-point bit pattern requires {} 64-bit words",
      required,
    );
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  let mut copy = match Vec::<u64>::try_with_capacity(required) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < required {
    copy.push(words[index]);
    index += 1usize;
  }
  // The floating type is live and the copied buffer holds the exact words.
  constant_result(unsafe {
    LLVMConstFPFromBits(ty, copy.as_mut_ptr() as *raw u64)
  })
}

/// Creates a floating-point constant from a validated literal string.
internal func raw_const_real_from_string(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  text: *str,
) -> Result<LLVMValueRef, Error> {
  match ensure_type_context_and_kind(context, ty, false, false, true, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_real_literal(text) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if text.as_bytes().len() > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "floating-point literal is too long",
    ));
  }
  let c_text = match to_c_string(text) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The floating type and C string stay live for the call.
  constant_result(unsafe {
    LLVMConstRealOfStringAndSize(
      ty,
      c_text.as_c_char_ptr(),
      c_text.len() as c_uint,
    )
  })
}

/// Creates a string constant from raw bytes, optionally null-terminated.
internal func raw_const_string(
  context: LLVMContextRef,
  bytes: *[u8],
  null_terminate: bool,
) -> Result<LLVMValueRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let data = (bytes as *raw [u8]).data() as *raw c_char;
  let length = bytes.len() as size_t;
  let dont_null_terminate: LLVMBool = if null_terminate { 0 } else { 1 };
  // The context is live and `bytes` covers exactly `length` readable bytes.
  constant_result(unsafe {
    LLVMConstStringInContext2(
      context,
      data,
      length,
      dont_null_terminate,
    )
  })
}

func data_array_element_size(ty: LLVMTypeRef) -> Result<usize, Error> {
  let kind = type_kind(ty);
  if kind == KIND_INTEGER {
    // Only i8, i16, i32, and i64 are accepted data-array element types.
    let width = unsafe { LLVMGetIntTypeWidth(ty) as u32 };
    if width == 8u32 {
      return Result::Ok(1usize);
    }
    if width == 16u32 {
      return Result::Ok(2usize);
    }
    if width == 32u32 {
      return Result::Ok(4usize);
    }
    if width == 64u32 {
      return Result::Ok(8usize);
    }
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "data array element type must be i8, i16, i32, i64, half, bfloat, float, or double",
    ));
  }
  if kind == KIND_HALF || kind == KIND_BFLOAT {
    return Result::Ok(2usize);
  }
  if kind == KIND_FLOAT {
    return Result::Ok(4usize);
  }
  if kind == KIND_DOUBLE {
    return Result::Ok(8usize);
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "data array element type must be i8, i16, i32, i64, half, bfloat, float, or double",
  ))
}

/// Creates a data-array constant from host-endian raw bytes.
internal func raw_const_data_array(
  context: LLVMContextRef,
  ty: LLVMTypeRef,
  bytes: *[u8],
) -> Result<LLVMValueRef, Error> {
  match require_type_context(ty, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let element_size = match data_array_element_size(ty) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if bytes.len() % element_size != 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "data length must be a multiple of the element byte size",
    ));
  }
  let data = (bytes as *raw [u8]).data() as *raw c_char;
  // The element type is supported; `data` covers exactly `bytes.len()` bytes.
  constant_result(unsafe {
    LLVMConstDataArray(ty, data, bytes.len() as size_t)
  })
}

/// Returns whether a constant is an LLVM null value.
internal func raw_const_is_null(value: LLVMValueRef) -> Result<bool, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The constant is live; LLVM reports whether it is null.
  let flag = unsafe { LLVMIsNull(value) };
  Result::Ok(flag != 0)
}

/// Returns whether a constant is an undef value.
internal func raw_const_is_undef(value: LLVMValueRef) -> Result<bool, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // PoisonValue derives from UndefValue, so `LLVMIsUndef` reports true for
  // poison as well. Check the exact value kind to distinguish them.
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(kind == VALUE_KIND_UNDEF)
}

/// Returns whether a constant is a poison value.
internal func raw_const_is_poison(value: LLVMValueRef) -> Result<bool, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(kind == VALUE_KIND_POISON)
}

/// Returns the zero-extended value of an integer constant up to 64 bits.
internal func raw_const_int_zext(value: LLVMValueRef) -> Result<u64, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_INT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant is not an integer constant",
    ));
  }
  let ty = match constant_value_type(value) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let width = match raw_integer_bit_width(ty) {
    Result::Ok(bits) => bits,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if width > 64u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer constant is wider than 64 bits",
    ));
  }
  // The constant is a ConstantInt whose width fits the 64-bit accessor.
  Result::Ok(unsafe { LLVMConstIntGetZExtValue(value) })
}

/// Returns the sign-extended value of an integer constant up to 64 bits.
internal func raw_const_int_sext(value: LLVMValueRef) -> Result<i64, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_INT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant is not an integer constant",
    ));
  }
  let ty = match constant_value_type(value) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let width = match raw_integer_bit_width(ty) {
    Result::Ok(bits) => bits,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if width > 64u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer constant is wider than 64 bits",
    ));
  }
  // The constant is a ConstantInt whose width fits the 64-bit accessor.
  Result::Ok(unsafe { LLVMConstIntGetSExtValue(value) })
}

/// Returns the zero-extended value of a byte constant up to 64 bits.
internal func raw_const_byte_zext(value: LLVMValueRef) -> Result<u64, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_BYTE {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant is not a byte constant",
    ));
  }
  let ty = match constant_value_type(value) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let width = match raw_byte_bit_width(ty) {
    Result::Ok(bits) => bits,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if width > 64u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "byte constant is wider than 64 bits",
    ));
  }
  Result::Ok(unsafe { LLVMConstByteGetZExtValue(value) })
}

/// Returns the sign-extended value of a byte constant up to 64 bits.
internal func raw_const_byte_sext(value: LLVMValueRef) -> Result<i64, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_BYTE {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant is not a byte constant",
    ));
  }
  let ty = match constant_value_type(value) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let width = match raw_byte_bit_width(ty) {
    Result::Ok(bits) => bits,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if width > 64u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "byte constant is wider than 64 bits",
    ));
  }
  Result::Ok(unsafe { LLVMConstByteGetSExtValue(value) })
}

/// Returns the double value and precision-loss flag of an FP constant.
internal func raw_const_real_value(
  value: LLVMValueRef,
) -> Result<(f64, bool), Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_FP {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant is not a floating-point constant",
    ));
  }
  let mut loses_info: LLVMBool = 0;
  // The constant is a ConstantFP and the out-parameter is a live stack slot.
  let double = unsafe {
    LLVMConstRealGetDouble(value, &mut loses_info as *raw mut LLVMBool)
  };
  Result::Ok((double, loses_info != 0))
}

/// Copies the string bytes of a constant string when it is one.
internal func raw_const_string_bytes(
  value: LLVMValueRef,
) -> Result<Option<Vec<u8>>, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // LLVMIsConstantString tests the type only: it is true for undef, poison,
  // zeroinitializer, and ConstantArray values of `[N x i8]` as well as for
  // ConstantDataArray. Calling LLVMGetAsString on any of those other kinds is
  // undefined behavior, so dispatch on the exact value kind first.
  let is_string = unsafe { LLVMIsConstantString(value) };
  if is_string == 0 {
    return Result::Ok(Option::None);
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind == VALUE_KIND_UNDEF || kind == VALUE_KIND_POISON {
    return Result::Ok(Option::None);
  }
  if kind == VALUE_KIND_CONSTANT_DATA_ARRAY {
    let mut length: size_t = 0usize;
    // The constant is a ConstantDataSequential string; LLVM returns its bytes.
    let pointer = unsafe {
      LLVMGetAsString(value, &mut length as *raw mut size_t)
    };
    let bytes = match copy_constant_bytes(pointer, length) {
      Result::Ok(bytes) => bytes,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    return Result::Ok(Option::Some(bytes));
  }
  if kind == VALUE_KIND_AGGREGATE_ZERO {
    let ty = match constant_value_type(value) {
      Result::Ok(raw) => raw,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let length = match raw_array_length(ty) {
      Result::Ok(count) => count,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = length as usize;
    let mut bytes = match Vec::<u8>::try_with_capacity(count) {
      Result::Ok(bytes) => bytes,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      bytes.push(0u8);
      index += 1usize;
    }
    return Result::Ok(Option::Some(bytes));
  }
  if kind == VALUE_KIND_CONSTANT_ARRAY {
    let ty = match constant_value_type(value) {
      Result::Ok(raw) => raw,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let length = match raw_array_length(ty) {
      Result::Ok(count) => count,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if length > MAX_CONSTANT_COUNT as u64 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "string constant is too long",
      ));
    }
    let count = length as usize;
    let mut bytes = match Vec::<u8>::try_with_capacity(count) {
      Result::Ok(bytes) => bytes,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let element = match raw_const_aggregate_element(value, index) {
        Result::Ok(Option::Some(element)) => element,
        Result::Ok(Option::None) => {
          return Result::Ok(Option::None);
        },
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let element_kind = match raw_value_kind(element) {
        Result::Ok(code) => code,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let value = if element_kind == VALUE_KIND_CONSTANT_INT {
        match raw_const_int_zext(element) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
      } else if element_kind == VALUE_KIND_CONSTANT_BYTE {
        match raw_const_byte_zext(element) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
      } else {
        return Result::Ok(Option::None);
      };
      if value > 255u64 {
        return Result::Ok(Option::None);
      }
      bytes.push(value as u8);
      index += 1usize;
    }
    return Result::Ok(Option::Some(bytes));
  }
  Result::Ok(Option::None)
}

/// Copies the raw data bytes of a data-array or data-vector constant.
internal func raw_const_data_bytes(value: LLVMValueRef) -> Result<Vec<u8>, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_DATA_ARRAY
    && kind != VALUE_KIND_CONSTANT_DATA_VECTOR
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "constant is not a data array or data vector",
    ));
  }
  let mut length: size_t = 0usize;
  // The constant is a ConstantDataSequential; LLVM returns its raw bytes.
  let pointer = unsafe {
    LLVMGetRawDataValues(value, &mut length as *raw mut size_t)
  };
  copy_constant_bytes(pointer, length)
}

/// Returns one aggregate element or `None` when LLVM cannot determine it.
internal func raw_const_aggregate_element(
  value: LLVMValueRef,
  index: usize,
) -> Result<Option<LLVMValueRef>, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if index > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "aggregate element index exceeds the supported range",
    ));
  }
  // The constant is live and the index fits C unsigned; null means no element.
  let element = unsafe {
    LLVMGetAggregateElement(value, index as c_uint)
  };
  if element.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(element))
}

/// Returns the opcode of a constant expression.
internal func raw_const_expression_opcode(
  value: LLVMValueRef,
) -> Result<u32, Error> {
  match require_constant_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != VALUE_KIND_CONSTANT_EXPR {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a constant expression",
    ));
  }
  // The value is a live ConstantExpr; LLVM returns its opcode.
  Result::Ok(unsafe { LLVMGetConstOpcode(value) as u32 })
}
