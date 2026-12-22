// Integration tests for constant expressions: arithmetic, casts, GEP,
// vector operations, and typed validation errors.

use sllvm::ConstantValue;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::GEPNoWrapFlags;
use sllvm::Opcode;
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

@test
func integer_arithmetic_expressions_fold_and_validate_operands() {
  let ctx = context();
  let i8 = expect_type(ctx.int8_type());
  let i32_type = expect_type(ctx.int32_type());
  let i64_type = expect_type(ctx.int64_type());
  let float_type = expect_type(ctx.float_type());
  let byte_type = expect_type(ctx.byte_type(8u32));
  let five = expect_const(ctx.const_int(i32_type, 5u64, false));
  let three = expect_const(ctx.const_int(i32_type, 3u64, false));

  let sum = expect_const(five.add(three));
  assert(sum.kind() == ValueKind::ConstantInt);
  assert_eq!(sum.int_zext().unwrap(), 8u64);
  assert_eq!(expect_const(five.nsw_add(three)).int_zext().unwrap(), 8u64);
  assert_eq!(expect_const(five.nuw_add(three)).int_zext().unwrap(), 8u64);
  assert_eq!(expect_const(five.sub(three)).int_zext().unwrap(), 2u64);
  assert_eq!(expect_const(five.nsw_sub(three)).int_zext().unwrap(), 2u64);
  assert_eq!(expect_const(five.nuw_sub(three)).int_zext().unwrap(), 2u64);
  assert_eq!(expect_const(five.xor(three)).int_zext().unwrap(), 6u64);
  assert_eq!(expect_const(five.neg()).int_sext().unwrap(), -5i64);
  assert_eq!(expect_const(five.nsw_neg()).int_sext().unwrap(), -5i64);
  assert_eq!(expect_const(five.not()).int_sext().unwrap(), -6i64);

  let wrapped = expect_const(ctx.const_int(i8, 200u64, false));
  let hundred = expect_const(ctx.const_int(i8, 100u64, false));
  assert_eq!(expect_const(wrapped.add(hundred)).int_zext().unwrap(), 44u64);
  let no_overflow = expect_const(wrapped.add(hundred));
  assert(no_overflow.kind() == ValueKind::ConstantInt);

  let wrong_type = expect_error(five.add(expect_const(ctx.const_int(i64_type, 3u64, false))));
  assert_invalid_argument(wrong_type, "integer constant expression operands must have the same type");
  let float_one = expect_const(ctx.const_real(float_type, 1.0));
  let float_sum = expect_error(five.add(float_one));
  assert_invalid_argument(
    float_sum,
    "integer constant expression requires an integer or integer-vector type",
  );
  let byte_one = expect_const(ctx.const_byte(byte_type, 1u64));
  let byte_sum = expect_error(byte_one.add(byte_one));
  assert_invalid_argument(
    byte_sum,
    "integer constant expression requires an integer or integer-vector type",
  );
  let negate_float = expect_error(float_one.neg());
  assert_invalid_argument(
    negate_float,
    "integer constant expression requires an integer or integer-vector type",
  );
  let undef = expect_const(ctx.const_undef(i32_type));
  let undef_sum = expect_const(undef.add(five));
  assert(undef_sum.kind() == ValueKind::Undef || undef_sum.kind() == ValueKind::Poison);

  let elements = [five, three];
  let vector_type = expect_type(ctx.vector_type(i32_type, 2u32));
  let vector_a = expect_const(ctx.const_vector(&elements[..]));
  let vector_sum = expect_const(vector_a.add(vector_a));
  assert(expect_string(vector_sum.print_to_string()).contains("<2 x i32> <i32 10, i32 6>"));
  let different_shape = expect_type(ctx.vector_type(i32_type, 3u32));
  let elements_three = [five, three, five];
  let vector_b = expect_const(ctx.const_vector(&elements_three[..]));
  let shape_error = expect_error(vector_a.add(vector_b));
  assert_invalid_argument(
    shape_error,
    "integer constant expression operands must have the same type",
  );
  let scalar_vector_error = expect_error(vector_a.add(five));
  assert_invalid_argument(
    scalar_vector_error,
    "integer constant expression operands must have the same type",
  );
  assert(different_shape.is_vector());
}

@test
func casts_cover_trunc_ptrttoint_inttoptr_bitcast_and_pointer_cast() {
  let ctx = context();
  let i1 = expect_type(ctx.int1_type());
  let i16 = expect_type(ctx.int16_type());
  let i32_type = expect_type(ctx.int32_type());
  let i64_type = expect_type(ctx.int64_type());
  let float_type = expect_type(ctx.float_type());
  let double_type = expect_type(ctx.double_type());
  let pointer = expect_type(ctx.pointer_type());
  let pointer_alt = expect_type(ctx.pointer_type_with_address_space(1u32));
  let byte_type = expect_type(ctx.byte_type(8u32));
  let struct_type = expect_type(ctx.struct_type(&[i32_type][..], false));

  let value = expect_const(ctx.const_int(i32_type, 0x12345678u64, false));
  let truncated = expect_const(value.trunc(i16));
  assert_eq!(truncated.int_zext().unwrap(), 0x5678u64);
  assert(truncated.kind() == ValueKind::ConstantInt);
  let too_wide = expect_error(value.trunc(i64_type));
  assert_invalid_argument(too_wide, "trunc destination width must be smaller than source width");
  let same_width = expect_error(value.trunc(i32_type));
  assert_invalid_argument(same_width, "trunc destination width must be smaller than source width");
  let float_target = expect_error(value.trunc(float_type));
  assert_invalid_argument(float_target, "trunc destination must be an integer or integer-vector type");
  let byte_source = expect_const(ctx.const_byte(byte_type, 1u64));
  let byte_error = expect_error(byte_source.trunc(i1));
  assert_invalid_argument(byte_error, "trunc source must be an integer or integer-vector type");

  let vector_type = expect_type(ctx.vector_type(i32_type, 2u32));
  let vector16 = expect_type(ctx.vector_type(i16, 2u32));
  let vector16_three = expect_type(ctx.vector_type(i16, 3u32));
  let vector = expect_const(ctx.const_vector(&[value, value][..]));
  let vector_trunc = expect_const(vector.trunc(vector16));
  assert_eq!(vector_trunc.aggregate_element(0usize).unwrap().unwrap().int_zext().unwrap(), 0x5678u64);
  let vector_shape_error = expect_error(vector.trunc(vector16_three));
  assert_invalid_argument(vector_shape_error, "trunc types must have the same vector shape");
  let scalar_vector_error = expect_error(value.trunc(vector16));
  assert_invalid_argument(scalar_vector_error, "trunc types must have the same vector shape");

  let null_pointer = expect_const(ctx.const_pointer_null(pointer));
  let as_int = expect_const(null_pointer.ptr_to_int(i64_type));
  assert(as_int.kind() == ValueKind::ConstantInt || as_int.kind() == ValueKind::ConstantExpr);
  if as_int.kind() == ValueKind::ConstantInt {
    assert_eq!(as_int.int_zext().unwrap(), 0u64);
  }
  let as_narrow = expect_const(null_pointer.ptr_to_int(i1));
  if as_narrow.kind() == ValueKind::ConstantInt {
    assert_eq!(as_narrow.int_zext().unwrap(), 0u64);
  } else {
    assert(as_narrow.kind() == ValueKind::ConstantExpr);
  }
  let bad_ptrttoint_target = expect_error(null_pointer.ptr_to_int(float_type));
  assert_invalid_argument(bad_ptrttoint_target, "ptrtoint destination must be an integer or integer-vector type");
  let bad_ptrttoint_source = expect_error(value.ptr_to_int(i64_type));
  assert_invalid_argument(bad_ptrttoint_source, "ptrtoint source must be a pointer or pointer vector");

  let as_pointer = expect_const(value.int_to_ptr(pointer));
  assert(as_pointer.kind() == ValueKind::ConstantExpr || as_pointer.kind() == ValueKind::PointerNull);
  assert(expect_string(expect_type(as_pointer.value_type()).print_to_string()).as_str() == "ptr");
  let bad_inttoptr_target = expect_error(value.int_to_ptr(i64_type));
  assert_invalid_argument(bad_inttoptr_target, "inttoptr destination must be a pointer or pointer vector");
  let bad_inttoptr_source = expect_error(null_pointer.int_to_ptr(pointer));
  assert_invalid_argument(bad_inttoptr_source, "inttoptr source must be an integer or integer-vector type");

  let bit_pattern = expect_const(ctx.const_int(i32_type, 0x3f800000u64, false));
  let as_float = expect_const(bit_pattern.bit_cast(float_type));
  let as_float_real = as_float.real_value().unwrap();
  assert(as_float_real.value == 1.0);
  let back_to_int = expect_const(as_float.bit_cast(i32_type));
  assert_eq!(back_to_int.int_zext().unwrap(), 0x3f800000u64);
  let double_bits = expect_const(ctx.const_int(i64_type, 0x3ff0000000000000u64, false));
  let as_double = expect_const(double_bits.bit_cast(double_type));
  let as_double_real = as_double.real_value().unwrap();
  assert(as_double_real.value == 1.0);
  let vector_bits = expect_const(vector.bit_cast(expect_type(ctx.vector_type(float_type, 2u32))));
  assert(expect_string(vector_bits.print_to_string()).contains("<2 x float>"));
  let bit_width_error = expect_error(value.bit_cast(i64_type));
  assert_invalid_argument(bit_width_error, "bitcast requires source and destination types of the same bit width");
  let aggregate_bitcast = expect_error(value.bit_cast(struct_type));
  assert_invalid_argument(aggregate_bitcast, "bitcast requires non-aggregate first-class types");
  let pointer_bitcast = expect_error(null_pointer.bit_cast(i64_type));
  assert_invalid_argument(pointer_bitcast, "bitcast cannot mix pointer and non-pointer types");
  let address_space_bitcast = expect_error(null_pointer.bit_cast(pointer_alt));
  assert_invalid_argument(address_space_bitcast, "bitcast requires pointer types in the same address space");
  let pointer_bitcast_same = expect_const(null_pointer.bit_cast(pointer));
  assert(pointer_bitcast_same.kind() == ValueKind::PointerNull || pointer_bitcast_same.kind() == ValueKind::ConstantExpr);

  let cast_trunc = expect_const(value.trunc_or_bit_cast(i16));
  assert_eq!(cast_trunc.int_zext().unwrap(), 0x5678u64);
  let cast_bit = expect_const(bit_pattern.trunc_or_bit_cast(float_type));
  let cast_bit_real = cast_bit.real_value().unwrap();
  assert(cast_bit_real.value == 1.0);
  let cast_invalid = expect_error(value.trunc_or_bit_cast(i64_type));
  assert_invalid_argument(cast_invalid, "bitcast requires source and destination types of the same bit width");
  let cast_invalid_pointer = expect_error(value.trunc_or_bit_cast(pointer));
  assert_invalid_argument(cast_invalid_pointer, "bitcast cannot mix pointer and non-pointer types");

  let addr_cast = expect_const(null_pointer.addr_space_cast(pointer_alt));
  let addr_text = expect_string(addr_cast.print_to_string());
  assert(addr_text.contains("addrspacecast") || addr_cast.kind() == ValueKind::PointerNull);
  let same_space = expect_error(null_pointer.addr_space_cast(pointer));
  assert_invalid_argument(same_space, "addrspacecast requires different address spaces");
  let non_pointer_cast = expect_error(value.addr_space_cast(pointer_alt));
  assert_invalid_argument(non_pointer_cast, "addrspacecast source must be a pointer or pointer vector");
  let bad_dest = expect_error(null_pointer.addr_space_cast(i64_type));
  assert_invalid_argument(bad_dest, "addrspacecast destination must be a pointer or pointer vector");

  let pointer_cast_int = expect_const(null_pointer.pointer_cast(i64_type));
  assert(pointer_cast_int.kind() == ValueKind::ConstantInt || pointer_cast_int.kind() == ValueKind::ConstantExpr);
  let pointer_cast_ptr = expect_const(null_pointer.pointer_cast(pointer_alt));
  assert(pointer_cast_ptr.kind() == ValueKind::PointerNull || pointer_cast_ptr.kind() == ValueKind::ConstantExpr);
  let pointer_cast_bad = expect_error(null_pointer.pointer_cast(float_type));
  assert_invalid_argument(
    pointer_cast_bad,
    "pointer cast destination must be a pointer, pointer vector, integer, or integer vector",
  );
  let pointer_cast_source = expect_error(value.pointer_cast(pointer));
  assert_invalid_argument(pointer_cast_source, "pointer cast source must be a pointer or pointer vector");
}

@test
func gep_validates_types_struct_ranges_flags_and_vectors() {
  let ctx = context();
  let i8 = expect_type(ctx.int8_type());
  let i32_type = expect_type(ctx.int32_type());
  let i64_type = expect_type(ctx.int64_type());
  let float_type = expect_type(ctx.float_type());
  let void_type = expect_type(ctx.void_type());
  let pointer = expect_type(ctx.pointer_type());
  let array_type = expect_type(ctx.array_type(i32_type, 4u64));
  let struct_type = expect_type(ctx.struct_type(&[i32_type, i64_type][..], false));
  let nested_type = expect_type(ctx.array_type(array_type, 2u64));

  let zero_i64 = expect_const(ctx.const_int(i64_type, 0u64, false));
  let one_i64 = expect_const(ctx.const_int(i64_type, 1u64, false));
  let one_i32 = expect_const(ctx.const_int(i32_type, 1u64, false));
  let two_i32 = expect_const(ctx.const_int(i32_type, 2u64, false));
  let null_pointer = expect_const(ctx.const_pointer_null(pointer));

  let array_gep = expect_const(null_pointer.gep(array_type, &[zero_i64, one_i32][..]));
  assert(array_gep.kind() == ValueKind::ConstantExpr);
  assert(array_gep.const_expr_opcode().unwrap() == Opcode::GetElementPtr);
  let text = expect_string(array_gep.print_to_string());
  assert(text.contains("getelementptr"));
  assert(text.contains("[4 x i32]"));
  let in_bounds = expect_const(null_pointer.in_bounds_gep(array_type, &[zero_i64, one_i32][..]));
  assert(expect_string(in_bounds.print_to_string()).contains("inbounds"));
  let no_flags = GEPNoWrapFlags::none();
  assert(no_flags.is_empty());
  assert(!no_flags.contains(GEPNoWrapFlags::in_bounds()));
  let invalid_flags = expect_error(GEPNoWrapFlags::from_bits(8u32));
  assert_invalid_argument(invalid_flags, "unknown GEP no-wrap flag");
  let flags = GEPNoWrapFlags::in_bounds().union(GEPNoWrapFlags::nuw());
  assert(flags.bits() == 5u32);
  assert(flags.contains(GEPNoWrapFlags::nuw()));
  assert(!flags.contains(GEPNoWrapFlags::nusw()));
  let flagged = expect_const(null_pointer.gep_with_flags(array_type, &[zero_i64, one_i32][..], flags));
  let flagged_text = expect_string(flagged.print_to_string());
  assert(flagged_text.contains("inbounds"));
  assert(flagged_text.contains("nuw"));
  let zero_indices: [ConstantValue; 0] = [];
  let unchanged = expect_const(null_pointer.gep(i32_type, &zero_indices[..]));
  assert(unchanged.is_same(null_pointer));

  let struct_gep = expect_const(null_pointer.gep(struct_type, &[one_i32, one_i32][..]));
  assert(struct_gep.kind() == ValueKind::ConstantExpr);
  let struct_out_of_range = expect_error(null_pointer.gep(struct_type, &[one_i32, two_i32][..]));
  assert_invalid_argument(struct_out_of_range, "GEP struct index is out of range");
  let struct_wrong_width = expect_error(null_pointer.gep(struct_type, &[zero_i64, zero_i64][..]));
  assert_invalid_argument(struct_wrong_width, "GEP struct index must be an i32 integer constant");
  let undef_i32 = expect_const(ctx.const_undef(i32_type));
  let struct_undef = expect_error(null_pointer.gep(struct_type, &[one_i32, undef_i32][..]));
  assert_invalid_argument(struct_undef, "GEP struct index must be an i32 integer constant");
  let vector_i32 = expect_type(ctx.vector_type(i32_type, 2u32));
  let vector_index = expect_const(ctx.const_vector(&[one_i32, one_i32][..]));
  let struct_vector = expect_error(null_pointer.gep(struct_type, &[one_i32, vector_index][..]));
  assert_invalid_argument(struct_vector, "GEP struct index must be an i32 integer constant");
  let non_aggregate = expect_error(null_pointer.gep(i32_type, &[one_i32, one_i32][..]));
  assert_invalid_argument(non_aggregate, "GEP cannot index into a non-aggregate type");
  let nested = expect_const(null_pointer.gep(nested_type, &[one_i64, one_i32, one_i32][..]));
  assert(nested.kind() == ValueKind::ConstantExpr);
  let unsized = expect_error(null_pointer.gep(void_type, &zero_indices[..]));
  assert_invalid_argument(unsized, "type must be sized to form a constant");
  let float_index = expect_error(null_pointer.gep(array_type, &[expect_const(ctx.const_real(float_type, 0.0))][..]));
  assert_invalid_argument(float_index, "GEP indices must be integers or integer vectors");
  let wrong_base = expect_error(one_i32.gep(array_type, &zero_indices[..]));
  assert_invalid_argument(wrong_base, "GEP base must be a pointer or pointer vector");
  let byte_index = expect_error(
    null_pointer.gep(array_type, &[expect_const(ctx.const_byte(expect_type(ctx.byte_type(8u32)), 0u64))][..]),
  );
  assert_invalid_argument(byte_index, "GEP indices must be integers or integer vectors");

  let vector_index_type = expect_type(ctx.vector_type(i32_type, 2u32));
  let vector_indices = [one_i32, one_i32];
  let vector_index_const = expect_const(ctx.const_vector(&vector_indices[..]));
  let vector_gep = expect_const(null_pointer.gep(array_type, &[zero_i64, vector_index_const][..]));
  assert(expect_string(expect_type(vector_gep.value_type()).print_to_string()).contains("<2 x ptr>"));
  let pointer_vector_type = expect_type(ctx.vector_type(pointer, 2u32));
  let pointer_vector = expect_const(ctx.const_vector(&[null_pointer, null_pointer][..]));
  let vector_base_gep = expect_const(pointer_vector.gep(array_type, &[zero_i64, vector_index_const][..]));
  assert(expect_string(expect_type(vector_base_gep.value_type()).print_to_string()).contains("<2 x ptr>"));
  let three_i32 = expect_type(ctx.vector_type(i32_type, 3u32));
  let three_indices = [one_i32, one_i32, one_i32];
  let mismatched_index = expect_const(ctx.const_vector(&three_indices[..]));
  let vector_mismatch = expect_error(null_pointer.gep(array_type, &[zero_i64, vector_index_const, mismatched_index][..]));
  assert_invalid_argument(vector_mismatch, "GEP vector indices must have matching shapes");
  let pointer_base_mismatch = expect_error(pointer_vector.gep(array_type, &[zero_i64, mismatched_index][..]));
  assert_invalid_argument(pointer_base_mismatch, "GEP vector indices must have matching shapes");
  assert(vector_i32.is_vector());
  assert(vector_index_type.is_vector());
  assert(i8.is_integer());
}

@test
func vector_expressions_cover_extract_insert_shuffle_and_errors() {
  let ctx = context();
  let i16 = expect_type(ctx.int16_type());
  let i32_type = expect_type(ctx.int32_type());
  let i64_type = expect_type(ctx.int64_type());
  let vector_type = expect_type(ctx.vector_type(i32_type, 4u32));
  let vector_bad = expect_type(ctx.vector_type(i32_type, 3u32));
  let vector16_mask = expect_type(ctx.vector_type(i16, 4u32));
  let ones = [
    expect_const(ctx.const_int(i32_type, 1u64, false)),
    expect_const(ctx.const_int(i32_type, 2u64, false)),
    expect_const(ctx.const_int(i32_type, 3u64, false)),
    expect_const(ctx.const_int(i32_type, 4u64, false)),
  ];
  let twos = [
    expect_const(ctx.const_int(i32_type, 5u64, false)),
    expect_const(ctx.const_int(i32_type, 6u64, false)),
    expect_const(ctx.const_int(i32_type, 7u64, false)),
    expect_const(ctx.const_int(i32_type, 8u64, false)),
  ];
  let vector_a = expect_const(ctx.const_vector(&ones[..]));
  let vector_b = expect_const(ctx.const_vector(&twos[..]));

  let index_two = expect_const(ctx.const_int(i32_type, 2u64, false));
  let extracted = expect_const(vector_a.extract_element(index_two));
  assert_eq!(extracted.int_zext().unwrap(), 3u64);
  let index64 = expect_const(ctx.const_int(i64_type, 1u64, false));
  assert_eq!(expect_const(vector_a.extract_element(index64)).int_zext().unwrap(), 2u64);
  let out_of_range = expect_const(vector_a.extract_element(expect_const(ctx.const_int(i32_type, 10u64, false))));
  assert(out_of_range.is_poison() || out_of_range.is_undef());
  let index_error = expect_error(vector_a.extract_element(vector_a));
  assert_invalid_argument(index_error, "vector element index must be an integer scalar constant");
  let scalar_extract = expect_error(ones[0].extract_element(index_two));
  assert_invalid_argument(scalar_extract, "extractelement requires a vector constant");

  let nine = expect_const(ctx.const_int(i32_type, 9u64, false));
  let index_one = expect_const(ctx.const_int(i32_type, 1u64, false));
  let inserted = expect_const(vector_a.insert_element(nine, index_one));
  assert_eq!(expect_const(inserted.extract_element(index_one)).int_zext().unwrap(), 9u64);
  let wrong_element = expect_error(vector_a.insert_element(index64, index_one));
  assert_invalid_argument(wrong_element, "insertelement element type must match the vector element type");
  let wrong_index = expect_error(vector_a.insert_element(nine, vector_a));
  assert_invalid_argument(wrong_index, "vector element index must be an integer scalar constant");
  let scalar_insert = expect_error(ones[0].insert_element(nine, index_one));
  assert_invalid_argument(scalar_insert, "insertelement requires a vector constant");

  let mask_values = [
    expect_const(ctx.const_int(i32_type, 0u64, false)),
    expect_const(ctx.const_int(i32_type, 4u64, false)),
    expect_const(ctx.const_int(i32_type, 2u64, false)),
    expect_const(ctx.const_int(i32_type, 5u64, false)),
  ];
  let mask = expect_const(ctx.const_vector(&mask_values[..]));
  let shuffled = expect_const(vector_a.shuffle_vector(vector_b, mask));
  assert_eq!(shuffled.aggregate_element(0usize).unwrap().unwrap().int_zext().unwrap(), 1u64);
  assert_eq!(shuffled.aggregate_element(1usize).unwrap().unwrap().int_zext().unwrap(), 5u64);
  assert_eq!(shuffled.aggregate_element(2usize).unwrap().unwrap().int_zext().unwrap(), 3u64);
  assert_eq!(shuffled.aggregate_element(3usize).unwrap().unwrap().int_zext().unwrap(), 6u64);
  let mask_scalar = expect_error(vector_a.shuffle_vector(vector_b, index_one));
  assert_invalid_argument(mask_scalar, "shufflevector mask must be a vector of i32 constants");
  let wrong_mask_vector = expect_const(ctx.const_vector(&[
    expect_const(ctx.const_int(i16, 0u64, false)),
    expect_const(ctx.const_int(i16, 1u64, false)),
    expect_const(ctx.const_int(i16, 0u64, false)),
    expect_const(ctx.const_int(i16, 1u64, false)),
  ][..]));
  let mask_width = expect_error(vector_a.shuffle_vector(vector_b, wrong_mask_vector));
  assert_invalid_argument(mask_width, "shufflevector mask must be a vector of i32 constants");
  let other_type_vector = expect_const(ctx.const_vector(&[index64, index64, index64, index64][..]));
  let mismatch = expect_error(vector_a.shuffle_vector(other_type_vector, mask));
  assert_invalid_argument(mismatch, "shufflevector operands must have the same type");
  let scalar_shuffle = expect_error(ones[0].shuffle_vector(ones[0], mask));
  assert_invalid_argument(scalar_shuffle, "shufflevector operands must be vector constants");
  let scalable_type = expect_type(ctx.scalable_vector_type(i32_type, 2u32));
  let scalable = expect_const(ctx.const_undef(scalable_type));
  let scalable_mask_error = expect_error(scalable.shuffle_vector(scalable, mask));
  assert_invalid_argument(scalable_mask_error, "shufflevector mask scalability must match the operands");
  assert(vector_type.is_vector());
  assert(vector_bad.is_vector());
  assert(vector16_mask.is_vector());
}
