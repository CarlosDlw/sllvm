// Integration tests for extended scalar types, TypeKind, and type queries.
// They use only the public sllvm API.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Type;
use sllvm::TypeKind;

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

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func printed(value: *Type) -> String {
  match value.print_to_string() {
    Result::Ok(text) => text,
    Result::Err(_) => panic("type printing must succeed"),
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
func extended_scalar_and_special_types_print_expected_spellings() {
  let ctx = context();
  let half = expect_type(ctx.half_type());
  assert_eq!(printed(&half).as_str(), "half");
  let bfloat = expect_type(ctx.bfloat_type());
  assert_eq!(printed(&bfloat).as_str(), "bfloat");
  let x86_fp80 = expect_type(ctx.x86_fp80_type());
  assert_eq!(printed(&x86_fp80).as_str(), "x86_fp80");
  let fp128 = expect_type(ctx.fp128_type());
  assert_eq!(printed(&fp128).as_str(), "fp128");
  let ppc_fp128 = expect_type(ctx.ppc_fp128_type());
  assert_eq!(printed(&ppc_fp128).as_str(), "ppc_fp128");
  let byte8 = expect_type(ctx.byte_type(8u32));
  assert_eq!(printed(&byte8).as_str(), "b8");
  let byte16 = expect_type(ctx.byte_type(16u32));
  assert_eq!(printed(&byte16).as_str(), "b16");
  let byte_max = expect_type(ctx.byte_type(8_388_608u32));
  assert_eq!(printed(&byte_max).as_str(), "b8388608");
  let label = expect_type(ctx.label_type());
  assert_eq!(printed(&label).as_str(), "label");
  let metadata = expect_type(ctx.metadata_type());
  assert_eq!(printed(&metadata).as_str(), "metadata");
  let token = expect_type(ctx.token_type());
  assert_eq!(printed(&token).as_str(), "token");
  let x86_amx = expect_type(ctx.x86_amx_type());
  assert_eq!(printed(&x86_amx).as_str(), "x86_amx");
}

@test
func byte_type_widths_are_checked_before_llvm() {
  let ctx = context();
  let zero = expect_error(ctx.byte_type(0u32));
  assert_invalid_argument(
    zero,
    "byte bit width must be between 1 and 8388608",
  );
  let too_wide = expect_error(ctx.byte_type(8_388_609u32));
  assert_invalid_argument(
    too_wide,
    "byte bit width must be between 1 and 8388608",
  );
  let byte64 = expect_type(ctx.byte_type(64u32));
  assert_eq!(printed(&byte64).as_str(), "b64");
}

@test
func type_kind_matches_constructors_and_formats_stably() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  assert(i32_type.kind() == TypeKind::Integer);
  let void_type = expect_type(ctx.void_type());
  assert(void_type.kind() == TypeKind::Void);
  let half = expect_type(ctx.half_type());
  assert(half.kind() == TypeKind::Half);
  let bfloat = expect_type(ctx.bfloat_type());
  assert(bfloat.kind() == TypeKind::BFloat);
  let float_type = expect_type(ctx.float_type());
  assert(float_type.kind() == TypeKind::Float);
  let double_type = expect_type(ctx.double_type());
  assert(double_type.kind() == TypeKind::Double);
  let x86_fp80 = expect_type(ctx.x86_fp80_type());
  assert(x86_fp80.kind() == TypeKind::X86FP80);
  let fp128 = expect_type(ctx.fp128_type());
  assert(fp128.kind() == TypeKind::FP128);
  let ppc_fp128 = expect_type(ctx.ppc_fp128_type());
  assert(ppc_fp128.kind() == TypeKind::PPCFP128);
  let label = expect_type(ctx.label_type());
  assert(label.kind() == TypeKind::Label);
  let empty: [Type; 0] = [];
  let function = expect_type(ctx.function_type(
    i32_type,
    &empty[..],
    false,
  ));
  assert(function.kind() == TypeKind::Function);
  let fields = [i32_type];
  let struct_type = expect_type(ctx.struct_type(&fields[..], false));
  assert(struct_type.kind() == TypeKind::Struct);
  let array = expect_type(ctx.array_type(i32_type, 2u64));
  assert(array.kind() == TypeKind::Array);
  let pointer = expect_type(ctx.pointer_type());
  assert(pointer.kind() == TypeKind::Pointer);
  let vector = expect_type(ctx.vector_type(i32_type, 2u32));
  assert(vector.kind() == TypeKind::Vector);
  let metadata = expect_type(ctx.metadata_type());
  assert(metadata.kind() == TypeKind::Metadata);
  let token = expect_type(ctx.token_type());
  assert(token.kind() == TypeKind::Token);
  let x86_amx = expect_type(ctx.x86_amx_type());
  assert(x86_amx.kind() == TypeKind::X86AMX);
  let byte16 = expect_type(ctx.byte_type(16u32));
  assert(byte16.kind() == TypeKind::Byte);
  assert_eq!(format!("{}", TypeKind::Integer).as_str(), "integer");
  assert_eq!(format!("{:?}", TypeKind::Integer).as_str(), "TypeKind::Integer");
  assert_eq!(format!("{}", TypeKind::X86FP80).as_str(), "x86_fp80");
  assert_eq!(format!("{}", TypeKind::Unknown(15u32)).as_str(), "unknown(15)");
  assert_eq!(
    format!("{:?}", TypeKind::Unknown(15u32)).as_str(),
    "TypeKind::Unknown(15)",
  );
  let copied = TypeKind::Vector;
  let cloned = copied.clone();
  assert(copied == cloned);
  assert(copied != TypeKind::ScalableVector);
  assert_eq!(TypeKind::ScalableVector.name(), "ScalableVector");
  assert_eq!(TypeKind::ScalableVector.label(), "scalable vector");
}

@test
func type_predicates_classify_every_constructed_kind() {
  let ctx = context();
  let void_type = expect_type(ctx.void_type());
  assert(void_type.is_void());
  assert(!void_type.is_sized());
  assert(!void_type.is_integer());
  assert(!void_type.is_floating_point());
  let i7 = expect_type(ctx.int_type(7u32));
  assert(i7.is_integer());
  assert(i7.is_sized());
  assert(!i7.is_byte());
  assert(!i7.is_floating_point());
  let half = expect_type(ctx.half_type());
  assert(half.is_half() && half.is_floating_point() && half.is_sized());
  let bfloat = expect_type(ctx.bfloat_type());
  assert(bfloat.is_bfloat() && bfloat.is_floating_point());
  let float_type = expect_type(ctx.float_type());
  assert(float_type.is_float() && float_type.is_floating_point());
  let double_type = expect_type(ctx.double_type());
  assert(double_type.is_double() && double_type.is_floating_point());
  let x86_fp80 = expect_type(ctx.x86_fp80_type());
  assert(x86_fp80.is_x86_fp80() && x86_fp80.is_floating_point());
  let fp128 = expect_type(ctx.fp128_type());
  assert(fp128.is_fp128() && fp128.is_floating_point());
  let ppc_fp128 = expect_type(ctx.ppc_fp128_type());
  assert(ppc_fp128.is_ppc_fp128() && ppc_fp128.is_floating_point());
  let byte16 = expect_type(ctx.byte_type(16u32));
  assert(byte16.is_byte());
  assert(byte16.is_sized());
  assert(!byte16.is_integer());
  let pointer = expect_type(ctx.pointer_type_with_address_space(3u32));
  assert(pointer.is_pointer() && pointer.is_sized());
  let array = expect_type(ctx.array_type(byte16, 4u64));
  assert(array.is_array());
  assert(array.is_sized());
  assert(!array.is_vector());
  let vector = expect_type(ctx.vector_type(byte16, 4u32));
  assert(vector.is_vector());
  assert(!vector.is_scalable_vector());
  assert(vector.is_sized());
  let fields = [byte16, i7];
  let struct_type = expect_type(ctx.struct_type(&fields[..], false));
  assert(struct_type.is_struct() && struct_type.is_sized());
  let opaque = expect_type(ctx.opaque_struct_type("Node"));
  assert(opaque.is_struct());
  assert(!opaque.is_sized());
  let empty: [Type; 0] = [];
  let function = expect_type(ctx.function_type(void_type, &empty[..], true));
  assert(function.is_function());
  assert(!function.is_sized());
  let label = expect_type(ctx.label_type());
  assert(label.is_label());
  assert(!label.is_sized());
  let metadata = expect_type(ctx.metadata_type());
  assert(metadata.is_metadata());
  assert(!metadata.is_sized());
  let token = expect_type(ctx.token_type());
  assert(token.is_token());
  assert(!token.is_sized());
  let x86_amx = expect_type(ctx.x86_amx_type());
  assert(x86_amx.is_x86_amx());
  assert(x86_amx.is_sized());
  assert(!x86_amx.is_vector());
  assert(!x86_amx.is_target_ext());
}

@test
func scalar_and_pointer_queries_return_exact_values() {
  let ctx = context();
  let i1 = expect_type(ctx.int1_type());
  assert_eq!(i1.integer_bit_width().unwrap(), 1u32);
  let i7 = expect_type(ctx.int_type(7u32));
  assert_eq!(i7.integer_bit_width().unwrap(), 7u32);
  let widest = expect_type(ctx.int_type(8_388_608u32));
  assert_eq!(widest.integer_bit_width().unwrap(), 8_388_608u32);
  let byte16 = expect_type(ctx.byte_type(16u32));
  assert_eq!(byte16.byte_bit_width().unwrap(), 16u32);
  let widest_byte = expect_type(ctx.byte_type(8_388_608u32));
  assert_eq!(widest_byte.byte_bit_width().unwrap(), 8_388_608u32);
  let pointer0 = expect_type(ctx.pointer_type());
  assert_eq!(pointer0.pointer_address_space().unwrap(), 0u32);
  let pointer5 = expect_type(ctx.pointer_type_with_address_space(5u32));
  assert_eq!(pointer5.pointer_address_space().unwrap(), 5u32);
}

@test
func array_vector_and_function_queries_preserve_elements_and_signature() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let float_type = expect_type(ctx.float_type());
  let i64_type = expect_type(ctx.int64_type());
  let pointer_type = expect_type(ctx.pointer_type());
  let array = expect_type(ctx.array_type(i32_type, 4_294_967_296u64));
  assert_eq!(array.array_length().unwrap(), 4_294_967_296u64);
  let element = array.element_type().unwrap();
  assert(element.is_same(i32_type));
  assert(!element.is_same(float_type));
  let empty_array = expect_type(ctx.array_type(i32_type, 0u64));
  assert_eq!(empty_array.array_length().unwrap(), 0u64);
  let nested_array = expect_type(ctx.array_type(array, 2u64));
  assert_eq!(nested_array.array_length().unwrap(), 2u64);
  let nested_element = nested_array.element_type().unwrap();
  assert(nested_element.is_same(array));
  let vector = expect_type(ctx.vector_type(float_type, 8u32));
  assert_eq!(vector.vector_length().unwrap(), 8u32);
  let vector_element = vector.element_type().unwrap();
  assert(vector_element.is_same(float_type));
  let params = [i64_type, pointer_type, i32_type];
  let function = expect_type(ctx.function_type(i64_type, &params[..], true));
  let return_type = function.function_return_type().unwrap();
  assert(return_type.is_same(i64_type));
  assert_eq!(function.function_param_count().unwrap(), 3usize);
  assert(function.function_is_vararg().unwrap());
  let param_types = function.function_param_types().unwrap();
  assert_eq!(param_types.len(), 3usize);
  assert(param_types[0].is_same(i64_type));
  assert(param_types[1].is_same(pointer_type));
  assert(param_types[2].is_same(i32_type));
  let empty: [Type; 0] = [];
  let fixed = expect_type(ctx.function_type(i32_type, &empty[..], false));
  assert_eq!(fixed.function_param_count().unwrap(), 0usize);
  assert_eq!(fixed.function_param_types().unwrap().len(), 0usize);
  assert(!fixed.function_is_vararg().unwrap());
  let void_type = expect_type(ctx.void_type());
  let void_function = expect_type(ctx.function_type(
    void_type,
    &empty[..],
    false,
  ));
  let void_return = void_function.function_return_type().unwrap();
  assert(void_return.is_void());
}

@test
func detailed_queries_reject_wrong_kinds_with_documented_errors() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let float_type = expect_type(ctx.float_type());
  let vector = expect_type(ctx.vector_type(i32_type, 2u32));
  let array = expect_type(ctx.array_type(i32_type, 2u64));
  let pointer = expect_type(ctx.pointer_type());
  assert_invalid_argument(
    expect_error(float_type.integer_bit_width()),
    "type is not an integer type",
  );
  assert_invalid_argument(
    expect_error(i32_type.byte_bit_width()),
    "type is not a byte type",
  );
  assert_invalid_argument(
    expect_error(i32_type.pointer_address_space()),
    "type is not a pointer type",
  );
  assert_invalid_argument(
    expect_error(pointer.element_type()),
    "type is not an array or vector type",
  );
  assert_invalid_argument(
    expect_error(i32_type.element_type()),
    "type is not an array or vector type",
  );
  assert_invalid_argument(
    expect_error(vector.array_length()),
    "type is not an array type",
  );
  assert_invalid_argument(
    expect_error(array.vector_length()),
    "type is not a vector type",
  );
  assert_invalid_argument(
    expect_error(i32_type.function_return_type()),
    "type is not a function type",
  );
  assert_invalid_argument(
    expect_error(i32_type.function_param_count()),
    "type is not a function type",
  );
  assert_invalid_argument(
    expect_error(i32_type.function_param_types()),
    "type is not a function type",
  );
  assert_invalid_argument(
    expect_error(i32_type.function_is_vararg()),
    "type is not a function type",
  );
  assert_eq!(printed(&i32_type).as_str(), "i32");
}

@test
func label_metadata_token_and_byte_are_rejected_where_llvm_disallows_them() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let byte16 = expect_type(ctx.byte_type(16u32));
  let label = expect_type(ctx.label_type());
  let metadata = expect_type(ctx.metadata_type());
  let token = expect_type(ctx.token_type());
  let empty: [Type; 0] = [];
  let label_return = expect_error(ctx.function_type(label, &empty[..], false));
  assert_invalid_argument(label_return, "function return type is invalid");
  let metadata_return = expect_error(ctx.function_type(metadata, &empty[..], false));
  assert_invalid_argument(metadata_return, "function return type is invalid");
  let token_return = expect_error(ctx.function_type(token, &empty[..], false));
  assert_invalid_argument(token_return, "function return type is invalid");
  let label_params = [label];
  let label_param = expect_error(ctx.function_type(
    i32_type,
    &label_params[..],
    false,
  ));
  assert_invalid_argument(
    label_param,
    "function parameter type at index 0 is invalid",
  );
  let metadata_params = [metadata];
  let metadata_param = expect_error(ctx.function_type(
    i32_type,
    &metadata_params[..],
    false,
  ));
  assert_invalid_argument(
    metadata_param,
    "function parameter type at index 0 is invalid",
  );
  let token_params = [token];
  let token_param = expect_error(ctx.function_type(
    i32_type,
    &token_params[..],
    false,
  ));
  assert_invalid_argument(
    token_param,
    "function parameter type at index 0 is invalid",
  );
  let label_fields = [label];
  let label_struct = expect_error(ctx.struct_type(&label_fields[..], false));
  assert_invalid_argument(
    label_struct,
    "struct element type at index 0 is invalid",
  );
  let metadata_fields = [metadata];
  let metadata_struct = expect_error(ctx.struct_type(&metadata_fields[..], false));
  assert_invalid_argument(
    metadata_struct,
    "struct element type at index 0 is invalid",
  );
  let token_fields = [token];
  let token_struct = expect_error(ctx.struct_type(&token_fields[..], false));
  assert_invalid_argument(
    token_struct,
    "struct element type at index 0 is invalid",
  );
  let label_array = expect_error(ctx.array_type(label, 1u64));
  assert_invalid_argument(label_array, "array element type must be sized");
  let byte_vector = expect_type(ctx.vector_type(byte16, 4u32));
  assert_eq!(printed(&byte_vector).as_str(), "<4 x b16>");
  let byte_fields = [byte16];
  let byte_struct = expect_type(ctx.struct_type(&byte_fields[..], false));
  assert_eq!(printed(&byte_struct).as_str(), "{ b16 }");
  let byte_array = expect_type(ctx.array_type(byte16, 3u64));
  assert_eq!(printed(&byte_array).as_str(), "[3 x b16]");
}
