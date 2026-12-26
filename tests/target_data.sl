// Integration tests for owned TargetData layouts, queries, validation,
// module snapshots, and byte ordering.

use sllvm::ByteOrder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Module;
use sllvm::TargetData;
use sllvm::Type;

func little_layout() -> *str {
  "e-p:64:64-i64:64-n8:16:32:64-S128"
}

func big_layout() -> *str {
  "E-p:32:32-i64:64-n8:16:32"
}

func address_space_layout() -> *str {
  "e-p:64:64-p270:32:32-p271:32:32-p272:64:64-i64:64-n8:16:32:64-S128"
}

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the operation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the operation must succeed"),
  }
}

func assert_error_message(error: Error, kind: ErrorKind, expected: *str) {
  let actual = error.kind();
  assert(actual == kind);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_non_empty_message(error: Error, kind: ErrorKind) {
  let actual = error.kind();
  assert(actual == kind);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_not_fixed_size<'ctx>(data: *TargetData, ty: Type<'ctx>) {
  let expected_message = "type is not a fixed-size type";
  assert_error_message(
    expect_error(data.size_in_bits(ty)),
    ErrorKind::InvalidArgument,
    expected_message,
  );
  assert_error_message(
    expect_error(data.store_size(ty)),
    ErrorKind::InvalidArgument,
    expected_message,
  );
  assert_error_message(
    expect_error(data.abi_size(ty)),
    ErrorKind::InvalidArgument,
    expected_message,
  );
  assert_error_message(
    expect_error(data.abi_alignment(ty)),
    ErrorKind::InvalidArgument,
    expected_message,
  );
  assert_error_message(
    expect_error(data.call_frame_alignment(ty)),
    ErrorKind::InvalidArgument,
    expected_message,
  );
  assert_error_message(
    expect_error(data.preferred_alignment(ty)),
    ErrorKind::InvalidArgument,
    expected_message,
  );
}

func snapshot_from_dropped_module() -> Result<TargetData, Error> {
  let context = Context::new()?;
  let mut module = Module::new(&context, "snapshot")?;
  module.set_data_layout(big_layout())?;
  TargetData::from_module(&module)
}

@test
func byte_order_enum_matches_llvm_codes() {
  assert_eq!(ByteOrder::BigEndian.code(), 0u32);
  assert_eq!(ByteOrder::LittleEndian.code(), 1u32);
  assert_eq!(ByteOrder::Unknown(5u32).code(), 5u32);
  assert_eq!(ByteOrder::BigEndian.name(), "BigEndian");
  assert_eq!(ByteOrder::LittleEndian.name(), "LittleEndian");
  assert_eq!(ByteOrder::Unknown(5u32).name(), "Unknown");
  assert(ByteOrder::BigEndian == ByteOrder::BigEndian);
  assert(ByteOrder::BigEndian != ByteOrder::LittleEndian);
  assert(ByteOrder::BigEndian != ByteOrder::Unknown(0u32));
  assert(ByteOrder::Unknown(5u32) == ByteOrder::Unknown(5u32));
  assert(ByteOrder::Unknown(5u32) != ByteOrder::Unknown(6u32));
}

@test
func empty_layout_creates_a_usable_default_layout() {
  let data = expect_value(TargetData::from_layout(""));
  let text = expect_value(data.layout_string());
  let again = expect_value(TargetData::from_layout(text.as_str()));
  let again_text = expect_value(again.layout_string());
  assert_eq!(again_text.as_str(), text.as_str());
  assert_eq!(expect_value(data.pointer_size()), 8u32);
  let context = expect_value(Context::new());
  let i32_type = expect_value(context.int32_type());
  assert_eq!(expect_value(data.size_in_bits(i32_type)), 32u64);
  assert_eq!(expect_value(data.abi_size(i32_type)), 4u64);
}

@test
func scalar_and_aggregate_queries_match_the_layout() {
  let context = expect_value(Context::new());
  let data = expect_value(TargetData::from_layout(little_layout()));
  let i8_type = expect_value(context.int8_type());
  let i32_type = expect_value(context.int32_type());
  let i64_type = expect_value(context.int64_type());
  let i24_type = expect_value(context.int_type(24u32));
  let float_type = expect_value(context.float_type());
  let double_type = expect_value(context.double_type());
  let pointer_type = expect_value(context.pointer_type());

  assert_eq!(expect_value(data.size_in_bits(i8_type)), 8u64);
  assert_eq!(expect_value(data.store_size(i8_type)), 1u64);
  assert_eq!(expect_value(data.abi_size(i8_type)), 1u64);
  assert_eq!(expect_value(data.abi_alignment(i8_type)), 1u32);
  assert_eq!(expect_value(data.call_frame_alignment(i8_type)), 1u32);
  assert_eq!(expect_value(data.preferred_alignment(i8_type)), 1u32);

  assert_eq!(expect_value(data.size_in_bits(i32_type)), 32u64);
  assert_eq!(expect_value(data.store_size(i32_type)), 4u64);
  assert_eq!(expect_value(data.abi_size(i32_type)), 4u64);
  assert_eq!(expect_value(data.abi_alignment(i32_type)), 4u32);
  assert_eq!(expect_value(data.call_frame_alignment(i32_type)), 4u32);
  assert_eq!(expect_value(data.preferred_alignment(i32_type)), 4u32);

  assert_eq!(expect_value(data.size_in_bits(i64_type)), 64u64);
  assert_eq!(expect_value(data.store_size(i64_type)), 8u64);
  assert_eq!(expect_value(data.abi_size(i64_type)), 8u64);
  assert_eq!(expect_value(data.abi_alignment(i64_type)), 8u32);

  assert_eq!(expect_value(data.size_in_bits(i24_type)), 24u64);
  assert_eq!(expect_value(data.store_size(i24_type)), 3u64);
  assert_eq!(expect_value(data.abi_size(i24_type)), 4u64);
  assert_eq!(expect_value(data.abi_alignment(i24_type)), 4u32);

  assert_eq!(expect_value(data.size_in_bits(float_type)), 32u64);
  assert_eq!(expect_value(data.store_size(float_type)), 4u64);
  assert_eq!(expect_value(data.abi_size(float_type)), 4u64);
  assert_eq!(expect_value(data.abi_alignment(float_type)), 4u32);
  assert_eq!(expect_value(data.size_in_bits(double_type)), 64u64);
  assert_eq!(expect_value(data.abi_alignment(double_type)), 8u32);

  assert_eq!(expect_value(data.size_in_bits(pointer_type)), 64u64);
  assert_eq!(expect_value(data.abi_size(pointer_type)), 8u64);
  assert_eq!(expect_value(data.abi_alignment(pointer_type)), 8u32);

  let array_type = expect_value(context.array_type(i32_type, 4u64));
  assert_eq!(expect_value(data.size_in_bits(array_type)), 128u64);
  assert_eq!(expect_value(data.store_size(array_type)), 16u64);
  assert_eq!(expect_value(data.abi_size(array_type)), 16u64);
  assert_eq!(expect_value(data.abi_alignment(array_type)), 4u32);

  let vector_type = expect_value(context.vector_type(i32_type, 4u32));
  assert_eq!(expect_value(data.size_in_bits(vector_type)), 128u64);
  assert_eq!(expect_value(data.store_size(vector_type)), 16u64);
  assert_eq!(expect_value(data.abi_size(vector_type)), 16u64);
  assert_eq!(expect_value(data.abi_alignment(vector_type)), 16u32);
}

@test
func struct_offsets_and_bounds_are_enforced() {
  let context = expect_value(Context::new());
  let data = expect_value(TargetData::from_layout(little_layout()));
  let i8_type = expect_value(context.int8_type());
  let i32_type = expect_value(context.int32_type());
  let fields = [i8_type, i32_type];
  let struct_type = expect_value(context.struct_type(&fields[..], false));
  assert_eq!(expect_value(data.abi_size(struct_type)), 8u64);
  assert_eq!(expect_value(data.store_size(struct_type)), 8u64);
  assert_eq!(expect_value(data.abi_alignment(struct_type)), 4u32);
  assert_eq!(expect_value(data.offset_of_element(struct_type, 0u32)), 0u64);
  assert_eq!(expect_value(data.offset_of_element(struct_type, 1u32)), 4u64);
  assert_error_message(
    expect_error(data.offset_of_element(struct_type, 2u32)),
    ErrorKind::InvalidArgument,
    "struct element index is out of range",
  );
  assert_eq!(expect_value(data.element_at_offset(struct_type, 0u64)), 0u32);
  assert_eq!(expect_value(data.element_at_offset(struct_type, 4u64)), 1u32);
  assert_error_message(
    expect_error(data.element_at_offset(struct_type, 8u64)),
    ErrorKind::InvalidArgument,
    "offset is outside the struct size",
  );
  assert_error_message(
    expect_error(data.element_at_offset(struct_type, 18_446_744_073_709_551_615u64)),
    ErrorKind::InvalidArgument,
    "offset is outside the struct size",
  );
  assert_error_message(
    expect_error(data.offset_of_element(i32_type, 0u32)),
    ErrorKind::InvalidArgument,
    "type is not a struct type",
  );
  assert_error_message(
    expect_error(data.element_at_offset(i32_type, 0u64)),
    ErrorKind::InvalidArgument,
    "type is not a struct type",
  );

  let packed = expect_value(context.struct_type(&fields[..], true));
  assert_eq!(expect_value(data.abi_size(packed)), 5u64);
  assert_eq!(expect_value(data.abi_alignment(packed)), 1u32);
  assert_eq!(expect_value(data.offset_of_element(packed, 0u32)), 0u64);
  assert_eq!(expect_value(data.offset_of_element(packed, 1u32)), 1u64);
  assert_eq!(expect_value(data.element_at_offset(packed, 1u64)), 1u32);
  assert_eq!(expect_value(data.element_at_offset(packed, 4u64)), 1u32);
  assert_error_message(
    expect_error(data.element_at_offset(packed, 5u64)),
    ErrorKind::InvalidArgument,
    "offset is outside the struct size",
  );

  let empty_fields: [Type; 0] = [];
  let empty = expect_value(context.struct_type(&empty_fields[..], false));
  assert_eq!(expect_value(data.abi_size(empty)), 0u64);
  assert_error_message(
    expect_error(data.offset_of_element(empty, 0u32)),
    ErrorKind::InvalidArgument,
    "struct element index is out of range",
  );
  assert_error_message(
    expect_error(data.element_at_offset(empty, 0u64)),
    ErrorKind::InvalidArgument,
    "offset is outside the struct size",
  );
}

@test
func address_spaces_and_intptr_types_follow_the_layout() {
  let context = expect_value(Context::new());
  let data = expect_value(
    TargetData::from_layout(address_space_layout()),
  );
  assert_eq!(expect_value(data.pointer_size()), 8u32);
  assert_eq!(expect_value(data.pointer_size_for_address_space(0u32)), 8u32);
  assert_eq!(expect_value(data.pointer_size_for_address_space(270u32)), 4u32);
  assert_eq!(expect_value(data.pointer_size_for_address_space(271u32)), 4u32);
  assert_eq!(expect_value(data.pointer_size_for_address_space(272u32)), 8u32);
  assert_eq!(expect_value(data.pointer_size_for_address_space(99u32)), 8u32);
  let i32_type = expect_value(context.int32_type());
  let i64_type = expect_value(context.int64_type());
  let default_intptr = expect_value(data.intptr_type(&context));
  assert(default_intptr.is_same(i64_type));
  let as270_intptr = expect_value(
    data.intptr_type_for_address_space(&context, 270u32),
  );
  assert(as270_intptr.is_same(i32_type));
  let as272_intptr = expect_value(
    data.intptr_type_for_address_space(&context, 272u32),
  );
  assert(as272_intptr.is_same(i64_type));
}

@test
func big_endian_layout_queries_work() {
  let context = expect_value(Context::new());
  let data = expect_value(TargetData::from_layout(big_layout()));
  assert(expect_value(data.byte_order()) == ByteOrder::BigEndian);
  assert_eq!(expect_value(data.pointer_size()), 4u32);
  let i32_type = expect_value(context.int32_type());
  assert_eq!(expect_value(data.size_in_bits(i32_type)), 32u64);
  assert_eq!(expect_value(data.abi_alignment(i32_type)), 4u32);
  let intptr = expect_value(data.intptr_type(&context));
  assert(intptr.is_same(i32_type));
}

@test
func module_snapshots_are_independent_and_round_trip() {
  let context = expect_value(Context::new());
  let mut module = expect_value(Module::new(&context, "layout"));
  let empty_snapshot = expect_value(TargetData::from_module(&module));
  let empty_text = expect_value(empty_snapshot.layout_string());
  let empty_again = expect_value(TargetData::from_layout(empty_text.as_str()));
  let empty_again_text = expect_value(empty_again.layout_string());
  assert_eq!(empty_again_text.as_str(), empty_text.as_str());
  expect_ok(module.set_data_layout(little_layout()));
  let snapshot = expect_value(TargetData::from_module(&module));
  let snapshot_text = expect_value(snapshot.layout_string());
  let standalone = expect_value(TargetData::from_layout(little_layout()));
  let standalone_text = expect_value(standalone.layout_string());
  assert_eq!(snapshot_text.as_str(), standalone_text.as_str());
  let standalone_again = expect_value(
    TargetData::from_layout(standalone_text.as_str()),
  );
  let standalone_again_text = expect_value(
    standalone_again.layout_string(),
  );
  assert_eq!(standalone_again_text.as_str(), standalone_text.as_str());
  assert(expect_value(snapshot.byte_order()) == ByteOrder::LittleEndian);
  assert_eq!(expect_value(snapshot.pointer_size()), 8u32);
  expect_ok(module.set_data_layout(big_layout()));
  let unchanged_text = expect_value(snapshot.layout_string());
  assert_eq!(unchanged_text.as_str(), snapshot_text.as_str());
  assert(expect_value(snapshot.byte_order()) == ByteOrder::LittleEndian);
  let changed = expect_value(TargetData::from_module(&module));
  assert(expect_value(changed.byte_order()) == ByteOrder::BigEndian);
  assert_eq!(expect_value(changed.pointer_size()), 4u32);
  let dropped = expect_value(snapshot_from_dropped_module());
  assert(expect_value(dropped.byte_order()) == ByteOrder::BigEndian);
  assert_eq!(expect_value(dropped.pointer_size()), 4u32);
}

@test
func layout_validation_rejects_nul_and_malformed_strings() {
  let nul = expect_error(TargetData::from_layout("e\u{0}-p:64:64"));
  assert_error_message(
    nul,
    ErrorKind::NulInString,
    "interior zero byte at position 1",
  );
  let quote = expect_error(TargetData::from_layout("e-p:64:64\""));
  assert_error_message(
    quote,
    ErrorKind::InvalidArgument,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  let backslash = expect_error(TargetData::from_layout("e-p:64:64\\"));
  assert_error_message(
    backslash,
    ErrorKind::InvalidArgument,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  let newline = expect_error(TargetData::from_layout("e-p:64:64\n"));
  assert_error_message(
    newline,
    ErrorKind::InvalidArgument,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  let malformed = expect_error(TargetData::from_layout("e-p:64"));
  assert_non_empty_message(malformed, ErrorKind::InvalidArgument);
}

@test
func fixed_size_type_validation_rejects_unsized_and_special_types() {
  let context = expect_value(Context::new());
  let data = expect_value(TargetData::from_layout(little_layout()));
  let i32_type = expect_value(context.int32_type());
  let void_type = expect_value(context.void_type());
  let label_type = expect_value(context.label_type());
  let metadata_type = expect_value(context.metadata_type());
  let token_type = expect_value(context.token_type());
  let x86_amx_type = expect_value(context.x86_amx_type());
  let empty_params: [Type; 0] = [];
  let function_type = expect_value(
    context.function_type(void_type, &empty_params[..], false),
  );
  let opaque_type = expect_value(context.opaque_struct_type("opaque"));
  let scalable_type = expect_value(
    context.scalable_vector_type(i32_type, 4u32),
  );
  assert_not_fixed_size(&data, void_type);
  assert_not_fixed_size(&data, label_type);
  assert_not_fixed_size(&data, metadata_type);
  assert_not_fixed_size(&data, token_type);
  assert_not_fixed_size(&data, x86_amx_type);
  assert_not_fixed_size(&data, function_type);
  assert_not_fixed_size(&data, opaque_type);
  assert_not_fixed_size(&data, scalable_type);
  assert_error_message(
    expect_error(data.offset_of_element(opaque_type, 0u32)),
    ErrorKind::InvalidArgument,
    "type is not a fixed-size type",
  );
  assert_error_message(
    expect_error(data.element_at_offset(opaque_type, 0u64)),
    ErrorKind::InvalidArgument,
    "type is not a fixed-size type",
  );
  assert_eq!(expect_value(data.size_in_bits(i32_type)), 32u64);
}

@test
func preferred_global_alignment_uses_live_globals_only() {
  let context = expect_value(Context::new());
  let module = expect_value(Module::new(&context, "globals"));
  let data = expect_value(TargetData::from_layout(little_layout()));
  let i32_type = expect_value(context.int32_type());
  let global = expect_value(module.add_global("g", i32_type));
  let alignment = expect_value(data.preferred_global_alignment(global));
  assert_eq!(alignment, 4u32);
  expect_ok(global.delete());
  assert_error_message(
    expect_error(data.preferred_global_alignment(global)),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
}

@test
func repeated_layout_creation_and_drop_are_clean() {
  let mut count = 0u32;
  while count < 64u32 {
    let data = expect_value(TargetData::from_layout(little_layout()));
    let text = expect_value(data.layout_string());
    assert(!text.is_empty());
    assert_eq!(expect_value(data.pointer_size()), 8u32);
    count += 1u32;
  }
}
