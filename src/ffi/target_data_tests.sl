// Unit tests for TargetData creation, disposal, layout queries, validation
// guards, and module-layout snapshots.

@cfg(feature("llvm_23_1"))
module ffi;

use enums::ByteOrder;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func td_context() -> LLVMContextRef {
  match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func td_create(layout: *str) -> LLVMTargetDataRef {
  match raw_create_target_data(layout) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target data creation must succeed"),
  }
}

func td_integer_type(context: LLVMContextRef, bits: u32) -> LLVMTypeRef {
  match raw_integer_type(context, bits) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  }
}

func td_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw operation must fail"),
    Result::Err(error) => error,
  }
}

func td_assert_kind(error: Error, kind: ErrorKind) {
  let actual = error.kind();
  if actual != kind {
    panic("the error kind must match");
  }
}

func td_assert_invalid(error: Error, expected: *str) {
  let actual_kind = error.kind();
  if actual_kind != ErrorKind::InvalidArgument {
    panic("the error kind must be InvalidArgument");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the error message must match");
      }
    }
    Option::None => panic("the invalid-argument error must carry its message"),
  }
}

func td_assert_message_non_empty(error: Error, kind: ErrorKind) {
  let actual_kind = error.kind();
  if actual_kind != kind {
    panic("the error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message.is_empty() {
        panic("the error message must not be empty");
      }
    }
    Option::None => panic("the error must carry a message"),
  }
}

func td_assert_not_fixed_size(td: LLVMTargetDataRef, ty: LLVMTypeRef) {
  let expected_message = "type is not a fixed-size type";
  td_assert_invalid(
    td_expect_error(raw_target_data_size_in_bits(td, ty)),
    expected_message,
  );
  td_assert_invalid(
    td_expect_error(raw_target_data_store_size(td, ty)),
    expected_message,
  );
  td_assert_invalid(
    td_expect_error(raw_target_data_abi_size(td, ty)),
    expected_message,
  );
  td_assert_invalid(
    td_expect_error(raw_target_data_abi_alignment(td, ty)),
    expected_message,
  );
  td_assert_invalid(
    td_expect_error(raw_target_data_call_frame_alignment(td, ty)),
    expected_message,
  );
  td_assert_invalid(
    td_expect_error(raw_target_data_preferred_alignment(td, ty)),
    expected_message,
  );
}

@test
func raw_target_data_rejects_null_handles() {
  let null_td = 0usize as LLVMTargetDataRef;
  let null_type = 0usize as LLVMTypeRef;
  let null_context = 0usize as LLVMContextRef;
  let null_module = 0usize as LLVMModuleRef;
  let null_value = 0usize as LLVMValueRef;
  raw_dispose_target_data(null_td);
  td_assert_kind(
    td_expect_error(raw_copy_target_data_layout_string(null_td)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_from_module(null_module)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_byte_order(null_td)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_pointer_size(null_td)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_pointer_size_for_address_space(null_td, 0u32)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_size_in_bits(null_td, null_type)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_store_size(null_td, null_type)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_abi_size(null_td, null_type)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_abi_alignment(null_td, null_type)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_call_frame_alignment(null_td, null_type)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_preferred_alignment(null_td, null_type)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_preferred_global_alignment(null_td, null_value)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_element_at_offset(null_td, null_type, 0u64)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_offset_of_element(null_td, null_type, 0u32)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_intptr_type_in_context(null_context, null_td)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(
      raw_target_data_intptr_type_for_as_in_context(null_context, null_td, 0u32),
    ),
    ErrorKind::NullHandle,
  );

  let td = td_create("");
  td_assert_kind(
    td_expect_error(raw_target_data_size_in_bits(td, null_type)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_preferred_global_alignment(td, null_value)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(raw_target_data_intptr_type_in_context(null_context, td)),
    ErrorKind::NullHandle,
  );
  td_assert_kind(
    td_expect_error(
      raw_target_data_intptr_type_for_as_in_context(null_context, td, 0u32),
    ),
    ErrorKind::NullHandle,
  );
  raw_dispose_target_data(td);
}

@test
func raw_target_data_creation_validates_layouts_and_disposes() {
  let empty = td_create("");
  match raw_copy_target_data_layout_string(empty) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the empty layout string must copy"),
  }
  raw_dispose_target_data(empty);

  let layout = "e-p:64:64-i64:64-n8:16:32:64-S128";
  let td = td_create(layout);
  match raw_copy_target_data_layout_string(td) {
    Result::Ok(text) => assert(!text.is_empty()),
    Result::Err(_) => panic("the layout string must copy"),
  }
  raw_dispose_target_data(td);

  let nul = td_expect_error(raw_create_target_data("e\u{0}-p:64:64"));
  let nul_kind = nul.kind();
  assert(nul_kind == ErrorKind::NulInString);
  match nul.message() {
    Option::Some(message) => {
      assert_eq!(message, "interior zero byte at position 1");
    }
    Option::None => panic("the NUL error must carry its offset"),
  }
  let quote = td_expect_error(raw_create_target_data("e-p:64:64\""));
  td_assert_invalid(
    quote,
    "data layout must contain printable ASCII characters without quotes or backslashes",
  );
  let malformed = td_expect_error(raw_create_target_data("e-p:64"));
  td_assert_message_non_empty(malformed, ErrorKind::InvalidArgument);
}

@test
func raw_module_layout_snapshots_are_independent() {
  let context = td_context();
  let module = match raw_create_module(context, "raw-td-module") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let borrowed = unsafe { LLVMGetModuleDataLayout(module) };
  assert(!borrowed.is_null());
  match raw_copy_target_data_layout_string(borrowed) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the borrowed module layout must copy its string"),
  }
  let empty_snapshot = match raw_target_data_from_module(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the module layout snapshot must succeed"),
  };

  match raw_set_data_layout(
    module,
    "e-p:64:64-i64:64-n8:16:32:64-S128",
  ) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the little-endian module layout must be accepted"),
  }
  let little_snapshot = match raw_target_data_from_module(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the little-endian snapshot must succeed"),
  };
  let little_text = match raw_copy_target_data_layout_string(little_snapshot) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the little-endian layout string must copy"),
  };
  assert(!little_text.is_empty());
  match raw_target_data_byte_order(little_snapshot) {
    Result::Ok(value) => assert(value == ByteOrder::LittleEndian),
    Result::Err(_) => panic("the little-endian byte order must be reported"),
  }
  match raw_target_data_pointer_size(little_snapshot) {
    Result::Ok(value) => assert_eq!(value, 8u32),
    Result::Err(_) => panic("the pointer size must be reported"),
  }

  match raw_set_data_layout(module, "E-p:32:32-i64:64-n8:16:32") {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the big-endian module layout must be accepted"),
  }
  match raw_target_data_byte_order(little_snapshot) {
    Result::Ok(value) => assert(value == ByteOrder::LittleEndian),
    Result::Err(_) => panic("the snapshot must keep its byte order"),
  }
  let big_snapshot = match raw_target_data_from_module(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the big-endian snapshot must succeed"),
  };
  match raw_target_data_byte_order(big_snapshot) {
    Result::Ok(value) => assert(value == ByteOrder::BigEndian),
    Result::Err(_) => panic("the big-endian byte order must be reported"),
  }
  match raw_target_data_pointer_size(big_snapshot) {
    Result::Ok(value) => assert_eq!(value, 4u32),
    Result::Err(_) => panic("the 32-bit pointer size must be reported"),
  }

  raw_dispose_target_data(empty_snapshot);
  raw_dispose_target_data(little_snapshot);
  raw_dispose_target_data(big_snapshot);
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_layout_queries_return_expected_values() {
  let context = td_context();
  let td = td_create("e-p:64:64-i64:64-n8:16:32:64-S128");
  let i32_type = td_integer_type(context, 32u32);
  let i64_type = td_integer_type(context, 64u32);
  match raw_target_data_size_in_bits(td, i32_type) {
    Result::Ok(value) => assert_eq!(value, 32u64),
    Result::Err(_) => panic("i32 size in bits must succeed"),
  }
  match raw_target_data_store_size(td, i32_type) {
    Result::Ok(value) => assert_eq!(value, 4u64),
    Result::Err(_) => panic("i32 store size must succeed"),
  }
  match raw_target_data_abi_size(td, i32_type) {
    Result::Ok(value) => assert_eq!(value, 4u64),
    Result::Err(_) => panic("i32 ABI size must succeed"),
  }
  match raw_target_data_abi_alignment(td, i32_type) {
    Result::Ok(value) => assert_eq!(value, 4u32),
    Result::Err(_) => panic("i32 ABI alignment must succeed"),
  }
  match raw_target_data_call_frame_alignment(td, i32_type) {
    Result::Ok(value) => assert_eq!(value, 4u32),
    Result::Err(_) => panic("i32 call-frame alignment must succeed"),
  }
  match raw_target_data_preferred_alignment(td, i32_type) {
    Result::Ok(value) => assert_eq!(value, 4u32),
    Result::Err(_) => panic("i32 preferred alignment must succeed"),
  }
  match raw_target_data_pointer_size(td) {
    Result::Ok(value) => assert_eq!(value, 8u32),
    Result::Err(_) => panic("pointer size must succeed"),
  }
  match raw_target_data_pointer_size_for_address_space(td, 0u32) {
    Result::Ok(value) => assert_eq!(value, 8u32),
    Result::Err(_) => panic("pointer size for AS must succeed"),
  }
  match raw_target_data_byte_order(td) {
    Result::Ok(value) => assert(value == ByteOrder::LittleEndian),
    Result::Err(_) => panic("byte order must succeed"),
  }
  let intptr = match raw_target_data_intptr_type_in_context(context, td) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the intptr type must be created"),
  };
  assert(intptr as usize == i64_type as usize);
  let intptr_as = match raw_target_data_intptr_type_for_as_in_context(
    context,
    td,
    0u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the intptr type for AS must be created"),
  };
  assert(intptr_as as usize == i64_type as usize);
  let mut round = 0u32;
  while round < 8u32 {
    match raw_copy_target_data_layout_string(td) {
      Result::Ok(text) => assert(!text.is_empty()),
      Result::Err(_) => panic("the layout string copy must succeed"),
    }
    round += 1u32;
  }
  raw_dispose_target_data(td);
  raw_dispose_context(context);
}

@test
func raw_struct_and_global_query_guards_hold() {
  let context = td_context();
  let td = td_create("e-p:64:64-i64:64-n8:16:32:64-S128");
  let i8_type = td_integer_type(context, 8u32);
  let i32_type = td_integer_type(context, 32u32);
  let mut fields = match Vec::<LLVMTypeRef>::try_with_capacity(2usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("field vector allocation must succeed"),
  };
  fields.push(i8_type);
  fields.push(i32_type);
  let struct_type = match raw_struct_type(
    context,
    fields.as_mut_ptr(),
    2u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("literal struct creation must succeed"),
  };
  match raw_target_data_offset_of_element(td, struct_type, 0u32) {
    Result::Ok(value) => assert_eq!(value, 0u64),
    Result::Err(_) => panic("element 0 offset must succeed"),
  }
  match raw_target_data_offset_of_element(td, struct_type, 1u32) {
    Result::Ok(value) => assert_eq!(value, 4u64),
    Result::Err(_) => panic("element 1 offset must succeed"),
  }
  td_assert_invalid(
    td_expect_error(raw_target_data_offset_of_element(td, struct_type, 2u32)),
    "struct element index is out of range",
  );
  match raw_target_data_element_at_offset(td, struct_type, 0u64) {
    Result::Ok(value) => assert_eq!(value, 0u32),
    Result::Err(_) => panic("offset 0 must succeed"),
  }
  match raw_target_data_element_at_offset(td, struct_type, 4u64) {
    Result::Ok(value) => assert_eq!(value, 1u32),
    Result::Err(_) => panic("offset 4 must succeed"),
  }
  td_assert_invalid(
    td_expect_error(raw_target_data_element_at_offset(td, struct_type, 8u64)),
    "offset is outside the struct size",
  );
  td_assert_invalid(
    td_expect_error(raw_target_data_offset_of_element(td, i32_type, 0u32)),
    "type is not a struct type",
  );
  td_assert_invalid(
    td_expect_error(raw_target_data_element_at_offset(td, i32_type, 0u64)),
    "type is not a struct type",
  );

  let void_type = match raw_void_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void type creation must succeed"),
  };
  let label_type = match raw_label_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("label type creation must succeed"),
  };
  let metadata_type = match raw_metadata_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata type creation must succeed"),
  };
  let token_type = match raw_token_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("token type creation must succeed"),
  };
  let x86_amx_type = match raw_x86_amx_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("x86_amx type creation must succeed"),
  };
  let function_type = match raw_function_type(
    void_type,
    0usize as *raw mut LLVMTypeRef,
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let opaque_type = match raw_opaque_struct_type(context, "raw-opaque") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("opaque struct creation must succeed"),
  };
  let scalable_type = match raw_scalable_vector_type(i32_type, 4u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("scalable vector creation must succeed"),
  };
  td_assert_not_fixed_size(td, void_type);
  td_assert_not_fixed_size(td, label_type);
  td_assert_not_fixed_size(td, metadata_type);
  td_assert_not_fixed_size(td, token_type);
  td_assert_not_fixed_size(td, x86_amx_type);
  td_assert_not_fixed_size(td, function_type);
  td_assert_not_fixed_size(td, opaque_type);
  td_assert_not_fixed_size(td, scalable_type);

  let module = match raw_create_module(context, "raw-td-globals") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let global = match raw_add_global(module, i32_type, "g", 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  };
  match raw_target_data_preferred_global_alignment(td, global) {
    Result::Ok(value) => assert_eq!(value, 4u32),
    Result::Err(_) => panic("preferred global alignment must succeed"),
  }
  let function = match raw_add_function(module, context, "f", function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  };
  td_assert_invalid(
    td_expect_error(
      raw_target_data_preferred_global_alignment(td, function),
    ),
    "value is not a global variable",
  );

  let invalid = td_expect_error(byte_order_from_code(3u32));
  td_assert_invalid(invalid, "byte order code is not supported");

  raw_dispose_module(module);
  raw_dispose_target_data(td);
  raw_dispose_context(context);
}
