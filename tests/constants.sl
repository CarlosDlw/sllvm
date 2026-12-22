// Integration tests for scalar, string, composite, pointer-auth, and size
// constants, plus constant queries and error paths.

use sllvm::ConstantValue;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Type;
use sllvm::ValueKind;

func context() -> Context {
  match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type construction must succeed"),
  }
}

func expect_const<'ctx>(
  result: Result<ConstantValue<'ctx>, Error>,
) -> ConstantValue<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant construction must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("string query must succeed"),
  }
}

func assert_invalid_argument(error: Error, expected: *str) {
  let kind = error.kind();
  assert(kind == ErrorKind::InvalidArgument);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_wrong_owner(error: Error, expected: *str) {
  let kind = error.kind();
  assert(kind == ErrorKind::WrongOwner);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func scalar_constants_have_valid_kinds_values_and_null_flags() {
  let ctx = context();
  let i1 = expect_type(ctx.int1_type());
  let i8 = expect_type(ctx.int8_type());
  let i32_type = expect_type(ctx.int32_type());
  let i128 = expect_type(ctx.int128_type());
  let pointer = expect_type(ctx.pointer_type());

  let zero_i32 = expect_const(ctx.const_null(i32_type));
  assert(zero_i32.kind() == ValueKind::ConstantInt);
  assert(zero_i32.is_null());
  assert(!zero_i32.is_undef());
  assert(!zero_i32.is_poison());
  assert_eq!(zero_i32.int_zext().unwrap(), 0u64);
  assert_eq!(zero_i32.int_sext().unwrap(), 0i64);

  let ones_i8 = expect_const(ctx.const_all_ones(i8));
  assert_eq!(ones_i8.int_zext().unwrap(), 255u64);
  assert_eq!(ones_i8.int_sext().unwrap(), -1i64);
  let ones_i1 = expect_const(ctx.const_all_ones(i1));
  assert_eq!(ones_i1.int_zext().unwrap(), 1u64);
  let ones_i128 = expect_const(ctx.const_all_ones(i128));
  let wide_error = expect_error(ones_i128.int_zext());
  assert_invalid_argument(wide_error, "integer constant is wider than 64 bits");

  let undef = expect_const(ctx.const_undef(i32_type));
  assert(undef.kind() == ValueKind::Undef);
  assert(undef.is_undef());
  assert(!undef.is_null());
  assert(!undef.is_poison());
  let undef_zext = expect_error(undef.int_zext());
  assert_invalid_argument(undef_zext, "constant is not an integer constant");

  let poison = expect_const(ctx.const_poison(i32_type));
  assert(poison.kind() == ValueKind::Poison);
  assert(poison.is_poison());
  assert(!poison.is_undef());

  let null_pointer = expect_const(ctx.const_pointer_null(pointer));
  assert(null_pointer.kind() == ValueKind::PointerNull);
  assert(null_pointer.is_null());

  let forty_two = expect_const(ctx.const_int(i32_type, 42u64, false));
  assert(forty_two.kind() == ValueKind::ConstantInt);
  assert_eq!(forty_two.int_zext().unwrap(), 42u64);
  assert_eq!(forty_two.int_sext().unwrap(), 42i64);
  let negative_byte_bits = expect_const(ctx.const_int(i8, 200u64, false));
  assert_eq!(negative_byte_bits.int_zext().unwrap(), 200u64);
  assert_eq!(negative_byte_bits.int_sext().unwrap(), -56i64);
  let same = expect_const(ctx.const_int(i32_type, 42u64, false));
  assert(forty_two.is_same(same));
  assert_eq!(expect_string(forty_two.print_to_string()).as_str(), "i32 42");
  let other = expect_const(ctx.const_int(i32_type, 43u64, false));
  assert(!forty_two.is_same(other));

  let words = expect_const(ctx.const_int_words(i32_type, &[42u64][..]));
  assert_eq!(words.int_zext().unwrap(), 42u64);
  let no_words: [u64; 0] = [];
  let empty_words = expect_const(ctx.const_int_words(i32_type, &no_words[..]));
  assert_eq!(empty_words.int_zext().unwrap(), 0u64);

  let parsed = expect_const(ctx.const_int_of_string(i32_type, "123", 10u32));
  assert_eq!(parsed.int_zext().unwrap(), 123u64);
  let hexadecimal = expect_const(ctx.const_int_of_string(i8, "ff", 16u32));
  assert_eq!(hexadecimal.int_zext().unwrap(), 255u64);
  let negative = expect_const(ctx.const_int_of_string(i32_type, "-7", 10u32));
  assert_eq!(negative.int_sext().unwrap(), -7i64);
  let signed_plus = expect_const(ctx.const_int_of_string(i32_type, "+101", 2u32));
  assert_eq!(signed_plus.int_zext().unwrap(), 5u64);

  let bad_radix = expect_error(ctx.const_int_of_string(i32_type, "10", 1u32));
  assert_invalid_argument(bad_radix, "radix must be between 2 and 36");
  let high_radix = expect_error(ctx.const_int_of_string(i32_type, "10", 37u32));
  assert_invalid_argument(high_radix, "radix must be between 2 and 36");
  let empty_literal = expect_error(ctx.const_int_of_string(i32_type, "", 10u32));
  assert_invalid_argument(empty_literal, "invalid integer literal");
  let sign_only = expect_error(ctx.const_int_of_string(i32_type, "-", 10u32));
  assert_invalid_argument(sign_only, "invalid integer literal");
  let bad_digit = expect_error(ctx.const_int_of_string(i32_type, "12z", 10u32));
  assert_invalid_argument(bad_digit, "invalid integer literal");
  let bad_hex_digit = expect_error(ctx.const_int_of_string(i32_type, "g", 16u32));
  assert_invalid_argument(bad_hex_digit, "invalid integer literal");

  let ones_float = expect_error(ctx.const_all_ones(expect_type(ctx.float_type())));
  assert_invalid_argument(ones_float, "type is not an integer or byte type");
  let ones_pointer = expect_error(ctx.const_all_ones(pointer));
  assert_invalid_argument(ones_pointer, "type is not an integer or byte type");
  let null_int = expect_error(ctx.const_pointer_null(i32_type));
  assert_invalid_argument(null_int, "type is not a pointer type");
  let int_float = expect_error(ctx.const_int(expect_type(ctx.float_type()), 1u64, false));
  assert_invalid_argument(int_float, "type is not an integer type");
  let int_byte = expect_error(
    ctx.const_int(expect_type(ctx.byte_type(8u32)), 1u64, false),
  );
  assert_invalid_argument(int_byte, "type is not an integer type");
  let null_void = expect_error(ctx.const_null(expect_type(ctx.void_type())));
  assert_invalid_argument(null_void, "type must be sized to form a constant");
  let opaque = expect_type(ctx.opaque_struct_type("Opaque"));
  let null_opaque = expect_error(ctx.const_null(opaque));
  assert_invalid_argument(null_opaque, "type must be sized to form a constant");
}

@test
func byte_constants_cover_values_words_strings_and_width_limits() {
  let ctx = context();
  let b8 = expect_type(ctx.byte_type(8u32));
  let b128 = expect_type(ctx.byte_type(128u32));
  let i32_type = expect_type(ctx.int32_type());
  let value = expect_const(ctx.const_byte(b8, 200u64));
  assert(value.kind() == ValueKind::ConstantByte);
  assert_eq!(value.byte_zext().unwrap(), 200u64);
  assert_eq!(value.byte_sext().unwrap(), -56i64);
  let bad_int_query = expect_error(value.int_zext());
  assert_invalid_argument(bad_int_query, "constant is not an integer constant");
  let words = expect_const(ctx.const_byte_words(b8, &[255u64][..]));
  assert_eq!(words.byte_zext().unwrap(), 255u64);
  let parsed = expect_const(ctx.const_byte_of_string(b8, "ff", 16u32));
  assert_eq!(parsed.byte_sext().unwrap(), -1i64);
  let wide = expect_const(ctx.const_byte_words(b128, &[1u64, 1u64][..]));
  let wide_error = expect_error(wide.byte_zext());
  assert_invalid_argument(wide_error, "byte constant is wider than 64 bits");
  let wrong_type = expect_error(ctx.const_byte(i32_type, 1u64));
  assert_invalid_argument(wrong_type, "type is not a byte type");
  let wrong_parse = expect_error(ctx.const_byte_of_string(b8, "12", 1u32));
  assert_invalid_argument(wrong_parse, "radix must be between 2 and 36");
  let bad_byte_parse = expect_error(ctx.const_byte_of_string(b8, "zz", 10u32));
  assert_invalid_argument(bad_byte_parse, "invalid integer literal");
  let int_value = expect_const(ctx.const_int(i32_type, 1u64, false));
  let byte_query_on_int = expect_error(int_value.byte_zext());
  assert_invalid_argument(byte_query_on_int, "constant is not a byte constant");
}

@test
func real_constants_cover_formats_bits_parsing_and_errors() {
  let ctx = context();
  let half = expect_type(ctx.half_type());
  let bfloat = expect_type(ctx.bfloat_type());
  let float_type = expect_type(ctx.float_type());
  let double_type = expect_type(ctx.double_type());
  let x86_fp80 = expect_type(ctx.x86_fp80_type());
  let fp128 = expect_type(ctx.fp128_type());
  let ppc_fp128 = expect_type(ctx.ppc_fp128_type());
  let i32_type = expect_type(ctx.int32_type());

  let double_value = expect_const(ctx.const_real(double_type, 3.5));
  assert(double_value.kind() == ValueKind::ConstantFP);
  let real = double_value.real_value().unwrap();
  assert(real.value == 3.5);
  assert(!real.loses_info);
  let float_value = expect_const(ctx.const_real(float_type, 1.5));
  let parsed_float = float_value.real_value().unwrap();
  assert(parsed_float.value == 1.5);
  assert(!parsed_float.loses_info);

  let one_bits = expect_const(ctx.const_real_from_bits(double_type, &[0x3ff0000000000000u64][..]));
  let one_real = one_bits.real_value().unwrap();
  assert(one_real.value == 1.0);
  let float_bits = expect_const(ctx.const_real_from_bits(float_type, &[0x3f800000u64][..]));
  let float_real = float_bits.real_value().unwrap();
  assert(float_real.value == 1.0);
  let half_bits = expect_const(ctx.const_real_from_bits(half, &[0x3c00u64][..]));
  let half_real = half_bits.real_value().unwrap();
  assert(half_real.value == 1.0);
  let x86_bits = expect_const(
    ctx.const_real_from_bits(x86_fp80, &[0x8000000000000000u64, 0x3fffu64][..]),
  );
  let x86_real = x86_bits.real_value().unwrap();
  assert(x86_real.value == 1.0);
  let fp128_bits = expect_const(
    ctx.const_real_from_bits(fp128, &[0u64, 0x3fff000000000000u64][..]),
  );
  let fp128_real = fp128_bits.real_value().unwrap();
  assert(fp128_real.value == 1.0);
  let ppc_bits = expect_const(
    ctx.const_real_from_bits(ppc_fp128, &[0x3ff0000000000000u64, 0u64][..]),
  );
  let ppc_real = ppc_bits.real_value().unwrap();
  assert(ppc_real.value == 1.0);
  let bfloat_bits = expect_const(ctx.const_real_from_bits(bfloat, &[0x3f80u64][..]));
  let bfloat_real = bfloat_bits.real_value().unwrap();
  assert(bfloat_real.value == 1.0);

  let wrong_double_count = expect_error(
    ctx.const_real_from_bits(double_type, &[1u64, 2u64][..]),
  );
  assert_invalid_argument(wrong_double_count, "floating-point bit pattern requires 1 64-bit words");
  let wrong_x86_count = expect_error(ctx.const_real_from_bits(x86_fp80, &[1u64][..]));
  assert_invalid_argument(wrong_x86_count, "floating-point bit pattern requires 2 64-bit words");

  let parsed = expect_const(ctx.const_real_of_string(double_type, "1.5"));
  let parsed_real = parsed.real_value().unwrap();
  assert(parsed_real.value == 1.5);
  let exponent = expect_const(ctx.const_real_of_string(double_type, "-2e3"));
  let exponent_real = exponent.real_value().unwrap();
  assert(exponent_real.value == -2000.0);
  let hex_float = expect_const(ctx.const_real_of_string(double_type, "0x1.8p1"));
  let hex_real = hex_float.real_value().unwrap();
  assert(hex_real.value == 3.0);
  let inf_value = expect_const(ctx.const_real_of_string(double_type, "-inf"));
  let inf_real = inf_value.real_value().unwrap();
  assert(inf_real.value < -1.0e300);
  let nan_value = expect_const(ctx.const_real_of_string(double_type, "nan"));
  let nan_real = nan_value.real_value().unwrap();
  assert(nan_real.value != nan_real.value);
  let snan_value = expect_const(ctx.const_real_of_string(double_type, "-snan"));
  let snan_real = snan_value.real_value().unwrap();
  assert(snan_real.value != snan_real.value);
  let bad_qnan = expect_error(ctx.const_real_of_string(double_type, "qnan"));
  assert_invalid_argument(bad_qnan, "invalid floating-point literal");
  let bad_infinity = expect_error(ctx.const_real_of_string(double_type, "infinity"));
  assert_invalid_argument(bad_infinity, "invalid floating-point literal");
  let bad_upper = expect_error(ctx.const_real_of_string(double_type, "NAN"));
  assert_invalid_argument(bad_upper, "invalid floating-point literal");
  let bad_plus_nan = expect_error(ctx.const_real_of_string(double_type, "+nan"));
  assert_invalid_argument(bad_plus_nan, "invalid floating-point literal");

  let empty_real = expect_error(ctx.const_real_of_string(double_type, ""));
  assert_invalid_argument(empty_real, "invalid floating-point literal");
  let text_real = expect_error(ctx.const_real_of_string(double_type, "abc"));
  assert_invalid_argument(text_real, "invalid floating-point literal");
  let double_dot = expect_error(ctx.const_real_of_string(double_type, "1.2.3"));
  assert_invalid_argument(double_dot, "invalid floating-point literal");
  let bad_exponent = expect_error(ctx.const_real_of_string(double_type, "1e"));
  assert_invalid_argument(bad_exponent, "invalid floating-point literal");
  let bad_hex = expect_error(ctx.const_real_of_string(double_type, "0x"));
  assert_invalid_argument(bad_hex, "invalid floating-point literal");
  let wrong_type = expect_error(ctx.const_real(i32_type, 1.0));
  assert_invalid_argument(wrong_type, "type is not a floating-point type");
  let wrong_bits_type = expect_error(ctx.const_real_from_bits(i32_type, &[1u64][..]));
  assert_invalid_argument(wrong_bits_type, "type is not a floating-point type");
  let wrong_query = expect_error(expect_const(ctx.const_int(i32_type, 1u64, false)).real_value());
  assert_invalid_argument(wrong_query, "constant is not a floating-point constant");
}

@test
func string_and_data_constants_preserve_exact_bytes() {
  let ctx = context();
  let i8 = expect_type(ctx.int8_type());
  let i32_type = expect_type(ctx.int32_type());
  let float_type = expect_type(ctx.float_type());
  let i1 = expect_type(ctx.int1_type());
  let void_type = expect_type(ctx.void_type());

  let bytes = [97u8, 0u8, 98u8];
  let text = expect_const(ctx.const_string(&bytes[..], false));
  assert(text.kind() == ValueKind::DataArray);
  let copied = text.string_bytes().unwrap().unwrap();
  assert_eq!(copied.len(), 3usize);
  assert_eq!(copied[0], 97u8);
  assert_eq!(copied[1], 0u8);
  assert_eq!(copied[2], 98u8);
  let raw = text.raw_data_bytes().unwrap();
  assert_eq!(raw.len(), 3usize);
  assert_eq!(raw[1], 0u8);
  assert_eq!(expect_string(text.print_to_string()).as_str(), "[3 x i8] c\"a\\00b\"");

  let terminated = expect_const(ctx.const_string(&bytes[..], true));
  let with_nul = terminated.string_bytes().unwrap().unwrap();
  assert_eq!(with_nul.len(), 4usize);
  assert_eq!(with_nul[3], 0u8);

  let empty: [u8; 0] = [];
  let empty_text = expect_const(ctx.const_string(&empty[..], false));
  assert(empty_text.kind() == ValueKind::AggregateZero);
  let empty_copied = empty_text.string_bytes().unwrap().unwrap();
  assert_eq!(empty_copied.len(), 0usize);
  let empty_data_error = expect_error(empty_text.raw_data_bytes());
  assert_invalid_argument(empty_data_error, "constant is not a data array or data vector");

  let i8_array = expect_type(ctx.array_type(i8, 4u64));
  let zero_text = expect_const(ctx.const_null(i8_array));
  assert(zero_text.kind() == ValueKind::AggregateZero);
  let zero_bytes = zero_text.string_bytes().unwrap().unwrap();
  assert_eq!(zero_bytes.len(), 4usize);
  assert_eq!(zero_bytes[0], 0u8);
  assert_eq!(zero_bytes[3], 0u8);
  let undef_text = expect_const(ctx.const_undef(i8_array));
  assert(undef_text.string_bytes().unwrap().is_none());
  let poison_text = expect_const(ctx.const_poison(i8_array));
  assert(poison_text.string_bytes().unwrap().is_none());
  let letters = [
    expect_const(ctx.const_int(i8, 65u64, false)),
    expect_const(ctx.const_int(i8, 66u64, false)),
  ];
  let array_text = expect_const(ctx.const_array(i8, &letters[..]));
  let array_bytes = array_text.string_bytes().unwrap().unwrap();
  assert_eq!(array_bytes.len(), 2usize);
  assert_eq!(array_bytes[0], 65u8);
  assert_eq!(array_bytes[1], 66u8);

  let data = expect_const(ctx.const_data_array(i8, &[1u8, 2u8, 3u8][..]));
  assert(data.kind() == ValueKind::DataArray);
  let data_bytes = data.raw_data_bytes().unwrap();
  assert_eq!(data_bytes.len(), 3usize);
  assert_eq!(data_bytes[2], 3u8);
  let wrong_length = expect_error(ctx.const_data_array(i32_type, &[1u8, 2u8, 3u8][..]));
  assert_invalid_argument(wrong_length, "data length must be a multiple of the element byte size");
  let wrong_element = expect_error(ctx.const_data_array(i1, &[1u8][..]));
  assert_invalid_argument(
    wrong_element,
    "data array element type must be i8, i16, i32, i64, half, bfloat, float, or double",
  );
  let no_bytes: [u8; 0] = [];
  let wrong_void = expect_error(ctx.const_data_array(void_type, &no_bytes[..]));
  assert_invalid_argument(
    wrong_void,
    "data array element type must be i8, i16, i32, i64, half, bfloat, float, or double",
  );
  let float_bytes = expect_const(ctx.const_data_array(float_type, &[0u8, 0u8, 128u8, 63u8][..]));
  let raw_float = float_bytes.raw_data_bytes().unwrap();
  assert_eq!(raw_float.len(), 4usize);
  assert_eq!(raw_float[3], 63u8);
  let empty_data = expect_const(ctx.const_data_array(i8, &no_bytes[..]));
  assert(empty_data.kind() == ValueKind::AggregateZero);
}

@test
func composite_constants_cover_structs_arrays_vectors_and_validation() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let i64_type = expect_type(ctx.int64_type());
  let void_type = expect_type(ctx.void_type());
  let one = expect_const(ctx.const_int(i32_type, 1u64, false));
  let two = expect_const(ctx.const_int(i32_type, 2u64, false));
  let big = expect_const(ctx.const_int(i64_type, 3u64, false));

  let fields = [one, big];
  let literal = expect_const(ctx.const_struct(&fields[..], false));
  assert(literal.kind() == ValueKind::ConstantStruct);
  assert_eq!(expect_string(expect_type(literal.value_type()).print_to_string()).as_str(), "{ i32, i64 }");
  let first_element = literal.aggregate_element(0usize).unwrap().unwrap();
  assert_eq!(first_element.int_zext().unwrap(), 1u64);
  let second_element = literal.aggregate_element(1usize).unwrap().unwrap();
  assert_eq!(second_element.int_zext().unwrap(), 3u64);
  match literal.aggregate_element(2usize).unwrap() {
    Option::None => {}
    Option::Some(_) => panic("out-of-range aggregate element must be absent"),
  }
  let huge_index = expect_error(literal.aggregate_element(4_294_967_296usize));
  assert_invalid_argument(huge_index, "aggregate element index exceeds the supported range");
  let empty_fields: [ConstantValue; 0] = [];
  let empty_struct = expect_const(ctx.const_struct(&empty_fields[..], true));
  assert(empty_struct.kind() == ValueKind::AggregateZero);
  assert_eq!(expect_string(expect_type(empty_struct.value_type()).print_to_string()).as_str(), "<{}>");

  let pair = expect_type(ctx.opaque_struct_type("Pair"));
  let pair_fields = [i32_type, i64_type];
  pair.set_struct_body(&pair_fields[..], false).unwrap();
  let named = expect_const(ctx.const_named_struct(pair, &fields[..]));
  assert(named.kind() == ValueKind::ConstantStruct);
  assert_eq!(expect_string(named.print_to_string()).as_str(), "%Pair { i32 1, i64 3 }");
  let wrong_count = expect_error(ctx.const_named_struct(pair, &[one, two, big][..]));
  assert_invalid_argument(wrong_count, "struct constant requires 2 elements");
  let wrong_field = expect_error(ctx.const_named_struct(pair, &[big, one][..]));
  assert_invalid_argument(wrong_field, "struct constant element type at index 0 does not match");
  let opaque = expect_type(ctx.opaque_struct_type("StillOpaque"));
  let empty_values: [ConstantValue; 0] = [];
  let opaque_error = expect_error(ctx.const_named_struct(opaque, &empty_values[..]));
  assert_invalid_argument(opaque_error, "struct type is opaque");
  let not_struct = expect_error(ctx.const_named_struct(i32_type, &empty_values[..]));
  assert_invalid_argument(not_struct, "type is not a struct type");

  let items = [one, two, one];
  let array = expect_const(ctx.const_array(i32_type, &items[..]));
  assert(array.kind() == ValueKind::ConstantArray || array.kind() == ValueKind::DataArray);
  assert_eq!(expect_string(expect_type(array.value_type()).print_to_string()).as_str(), "[3 x i32]");
  assert_eq!(array.aggregate_element(1usize).unwrap().unwrap().int_zext().unwrap(), 2u64);
  let empty_array = expect_const(ctx.const_array(i32_type, &empty_values[..]));
  assert(empty_array.kind() == ValueKind::AggregateZero);
  assert_eq!(expect_string(expect_type(empty_array.value_type()).print_to_string()).as_str(), "[0 x i32]");
  let wrong_array_field = expect_error(ctx.const_array(i32_type, &[one, big][..]));
  assert_invalid_argument(wrong_array_field, "array constant element type at index 1 does not match");
  let void_array = expect_error(ctx.const_array(void_type, &empty_values[..]));
  assert_invalid_argument(void_array, "array element type must be sized");

  let vector = expect_const(ctx.const_vector(&[one, two, one][..]));
  let vector_type = expect_type(vector.value_type());
  assert_eq!(expect_string(vector_type.print_to_string()).as_str(), "<3 x i32>");
  assert(vector.kind() == ValueKind::DataVector || vector.kind() == ValueKind::ConstantVector);
  assert_eq!(vector.aggregate_element(2usize).unwrap().unwrap().int_zext().unwrap(), 1u64);
  let empty_vector = expect_error(ctx.const_vector(&empty_values[..]));
  assert_invalid_argument(empty_vector, "vector constant requires at least one element");
  let mixed_vector = expect_error(ctx.const_vector(&[one, big][..]));
  assert_invalid_argument(mixed_vector, "vector constant element type at index 1 does not match");
}

@test
func pointer_auth_size_align_and_context_errors_are_explicit() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let i64_type = expect_type(ctx.int64_type());
  let pointer = expect_type(ctx.pointer_type());
  let null_pointer = expect_const(ctx.const_pointer_null(pointer));
  let key = expect_const(ctx.const_int(i32_type, 1u64, false));
  let disc = expect_const(ctx.const_int(i64_type, 2u64, false));
  let auth = expect_const(ctx.const_pointer_auth(null_pointer, key, disc, null_pointer));
  assert(auth.kind() == ValueKind::PtrAuth);
  let auth_text = expect_string(auth.print_to_string()).as_str();
  assert(auth_text.contains("ptrauth"));

  let wrong_key = expect_error(ctx.const_pointer_auth(null_pointer, disc, disc, null_pointer));
  assert_invalid_argument(wrong_key, "ptrauth key must be an i32 integer constant");
  let wrong_disc = expect_error(ctx.const_pointer_auth(null_pointer, key, key, null_pointer));
  assert_invalid_argument(wrong_disc, "ptrauth discriminator must be an i64 integer constant");
  let wrong_pointer = expect_error(ctx.const_pointer_auth(key, key, disc, null_pointer));
  assert_invalid_argument(wrong_pointer, "ptrauth pointer must have pointer type");
  let wrong_address = expect_error(ctx.const_pointer_auth(null_pointer, key, disc, key));
  assert_invalid_argument(wrong_address, "ptrauth address discriminator must have pointer type");

  let size = expect_const(ctx.const_size_of(i32_type));
  assert(size.kind() == ValueKind::ConstantExpr);
  assert(size.const_expr_opcode().unwrap() == sllvm::Opcode::PtrToInt);
  assert(expect_string(size.print_to_string()).as_str().contains("ptrtoint"));
  let align = expect_const(ctx.const_align_of(i64_type));
  assert(expect_string(align.print_to_string()).as_str().contains("ptrtoint"));
  let void_size = expect_error(ctx.const_size_of(expect_type(ctx.void_type())));
  assert_invalid_argument(void_size, "type must be sized to form a constant");
  let non_expr_opcode = expect_error(expect_const(ctx.const_int(i32_type, 1u64, false)).const_expr_opcode());
  assert_invalid_argument(non_expr_opcode, "value is not a constant expression");

  let other_ctx = context();
  let foreign_i32 = expect_type(other_ctx.int32_type());
  let foreign_error = expect_error(ctx.const_null(foreign_i32));
  assert_wrong_owner(foreign_error, "type belongs to a different LLVM context");
  let local = expect_const(ctx.const_int(i32_type, 1u64, false));
  let foreign = expect_const(other_ctx.const_int(foreign_i32, 2u64, false));
  let add_error = expect_error(local.add(foreign));
  assert_wrong_owner(add_error, "value belongs to a different LLVM context");
}
