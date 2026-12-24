// Unit tests for the private debug type, debug module state, and replacement
// FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func raw_debug_types_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw debug type operation must fail"),
    Result::Err(error) => error,
  }
}

func raw_debug_types_expect<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => match error.message() {
      Option::Some(message) => panic(message),
      Option::None => panic("the raw debug type operation must succeed"),
    },
  }
}

@test
func raw_debug_types_validate_and_construct() {
  let context = dbg_ffi_context();
  let module = dbg_ffi_module(context, "raw-di-types");
  let builder = dbg_ffi_builder(module);
  let file = dbg_ffi_file(builder);
  let compile_unit = dbg_ffi_compile_unit(builder, file);
  let i32_type = dbg_ffi_basic_type(builder, "int");
  let namespace = raw_debug_types_expect(
    raw_di_builder_create_namespace(builder, compile_unit, "types", false),
  );
  let null_builder = 0usize as LLVMDIBuilderRef;
  let null_metadata = 0usize as LLVMMetadataRef;
  let null_metadata_ptr = 0usize as *raw mut LLVMMetadataRef;

  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_unspecified_type(null_builder, "x"),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_pointer_type(null_builder, i32_type, 64u64, 64u32, 0u32, ""),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_qualified_type(null_builder, 38u32, i32_type),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_reference_type(null_builder, 16u32, i32_type),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_typedef(null_builder, i32_type, "T", file, 1u32, namespace, 0u32),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_member_type(
        null_builder,
        namespace,
        "x",
        file,
        1u32,
        32u64,
        32u32,
        0u64,
        0u32,
        i32_type,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_member_pointer_type(null_builder, i32_type, i32_type, 64u64, 64u32, 0u32),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_inheritance(null_builder, i32_type, i32_type, 0u64, 0u32, 0u32),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_struct_type(
        null_builder,
        namespace,
        "S",
        file,
        1u32,
        32u64,
        32u32,
        0u32,
        null_metadata,
        null_metadata_ptr,
        0usize,
        0u32,
        null_metadata,
        "",
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_enumeration_type(
        null_builder,
        namespace,
        "E",
        file,
        1u32,
        32u64,
        32u32,
        null_metadata_ptr,
        0usize,
        i32_type,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_subrange_type(
        null_builder,
        namespace,
        "R",
        1u32,
        file,
        32u64,
        32u32,
        0u32,
        i32_type,
        null_metadata,
        null_metadata,
        null_metadata,
        null_metadata,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_enumerator(null_builder, "A", 0i64, false),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_subrange(null_builder, 0i64, 4i64),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_forward_decl(
        null_builder,
        19u32,
        "S",
        namespace,
        file,
        1u32,
        0u32,
        32u64,
        32u32,
        "",
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_replaceable_composite_type(
        null_builder,
        19u32,
        "S",
        namespace,
        file,
        1u32,
        0u32,
        32u64,
        32u32,
        0u32,
        "",
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_type_array(null_builder, null_metadata_ptr, 0usize),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_replace_all_uses_with(null_metadata, i32_type),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_replace_all_uses_with(i32_type, null_metadata),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_replace_all_uses_with(i32_type, i32_type),
    ).kind() == ErrorKind::InvalidArgument,
  );

  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_pointer_type(builder, compile_unit, 64u64, 64u32, 0u32, ""),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_qualified_type(builder, 99u32, i32_type),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_reference_type(builder, 99u32, i32_type),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_typedef(builder, i32_type, "T", null_metadata, 1u32, namespace, 0u32),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_create_pointer_type(builder, i32_type, 64u64, 64u32, 0u32, "bad\u{0}name"),
    ).kind() == ErrorKind::NulInString,
  );
  assert(
    raw_debug_types_expect_error(
      raw_di_builder_type_array(builder, null_metadata_ptr, 1usize),
    ).kind() == ErrorKind::InvalidArgument,
  );

  let pointer = raw_debug_types_expect(
    raw_di_builder_create_pointer_type(builder, i32_type, 64u64, 64u32, 0u32, "int *"),
  );
  let const_type = raw_debug_types_expect(
    raw_di_builder_create_qualified_type(builder, 38u32, i32_type),
  );
  let reference = raw_debug_types_expect(
    raw_di_builder_create_reference_type(builder, 16u32, i32_type),
  );
  let typedef = raw_debug_types_expect(
    raw_di_builder_create_typedef(builder, i32_type, "alias", file, 2u32, namespace, 0u32),
  );
  assert(!pointer.is_null());
  assert(!const_type.is_null());
  assert(!reference.is_null());
  assert(!typedef.is_null());

  let temporary = raw_debug_types_expect(
    raw_di_builder_create_replaceable_composite_type(
      builder,
      19u32,
      "Pair",
      namespace,
      file,
      3u32,
      0u32,
      64u64,
      32u32,
      0u32,
      "pair.id",
    ),
  );
  let member = raw_debug_types_expect(
    raw_di_builder_create_member_type(
      builder,
      temporary,
      "x",
      file,
      4u32,
      32u64,
      32u32,
      0u64,
      0u32,
      i32_type,
    ),
  );
  let mut members = Vec::<LLVMMetadataRef>::new();
  members.push(member);
  let structure = raw_debug_types_expect(
    raw_di_builder_create_struct_type(
      builder,
      namespace,
      "Pair",
      file,
      3u32,
      64u64,
      32u32,
      0u32,
      null_metadata,
      members.as_mut_ptr(),
      members.len(),
      0u32,
      null_metadata,
      "pair.id",
    ),
  );
  raw_debug_types_expect(raw_di_replace_all_uses_with(temporary, structure));

  let zero = raw_debug_types_expect(raw_di_builder_create_enumerator(builder, "Zero", 0i64, false));
  let unsigned = raw_debug_types_expect(
    raw_di_builder_create_enumerator(builder, "High", 4294967295i64, true),
  );
  let mut enum_elements = Vec::<LLVMMetadataRef>::new();
  enum_elements.push(zero);
  enum_elements.push(unsigned);
  let enumeration = raw_debug_types_expect(
    raw_di_builder_create_enumeration_type(
      builder,
      namespace,
      "Mode",
      file,
      5u32,
      32u64,
      32u32,
      enum_elements.as_mut_ptr(),
      enum_elements.len(),
      i32_type,
    ),
  );
  let subrange = raw_debug_types_expect(raw_di_builder_create_subrange(builder, 0i64, 4i64));
  let mut subscripts = Vec::<LLVMMetadataRef>::new();
  subscripts.push(subrange);
  let array = raw_debug_types_expect(
    raw_di_builder_create_array_type(
      builder,
      128u64,
      32u32,
      i32_type,
      subscripts.as_mut_ptr(),
      subscripts.len(),
    ),
  );
  let vector = raw_debug_types_expect(
    raw_di_builder_create_vector_type(
      builder,
      128u64,
      32u32,
      i32_type,
      subscripts.as_mut_ptr(),
      subscripts.len(),
    ),
  );
  let member_pointer = raw_debug_types_expect(
    raw_di_builder_create_member_pointer_type(
      builder,
      i32_type,
      structure,
      64u64,
      64u32,
      0u32,
    ),
  );
  let mut class_members = Vec::<LLVMMetadataRef>::new();
  class_members.push(raw_debug_types_expect(
    raw_di_builder_create_inheritance(builder, i32_type, structure, 0u64, 0u32, 0u32),
  ));
  let class_type = raw_debug_types_expect(
    raw_di_builder_create_class_type(
      builder,
      namespace,
      "Derived",
      file,
      6u32,
      64u64,
      32u32,
      0u64,
      0u32,
      structure,
      class_members.as_mut_ptr(),
      class_members.len(),
      null_metadata,
      null_metadata,
      "",
    ),
  );
  let subrange_type = raw_debug_types_expect(
    raw_di_builder_create_subrange_type(
      builder,
      namespace,
      "range",
      7u32,
      file,
      32u64,
      32u32,
      0u32,
      i32_type,
      null_metadata,
      null_metadata,
      null_metadata,
      null_metadata,
    ),
  );
  let mut type_entries = Vec::<LLVMMetadataRef>::new();
  type_entries.push(pointer);
  type_entries.push(structure);
  let type_array = raw_debug_types_expect(
    raw_di_builder_type_array(builder, type_entries.as_mut_ptr(), type_entries.len()),
  );
  let forward = raw_debug_types_expect(
    raw_di_builder_create_forward_decl(
      builder,
      19u32,
      "Forward",
      namespace,
      file,
      8u32,
      0u32,
      32u64,
      32u32,
      "forward.id",
    ),
  );
  assert(!enumeration.is_null());
  assert(!array.is_null());
  assert(!vector.is_null());
  assert(!member_pointer.is_null());
  assert(!class_type.is_null());
  assert(!subrange_type.is_null());
  assert(!type_array.is_null());
  assert(!forward.is_null());

  let _ = raw_debug_types_expect(raw_finalize_di_builder(builder));
  raw_dispose_di_builder(builder);
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_debug_module_state_validates() {
  assert_eq!(raw_debug_metadata_version(), 3u32);
  let context = dbg_ffi_context();
  let module = dbg_ffi_module(context, "raw-di-module-state");
  let null_module = 0usize as LLVMModuleRef;
  let null_context = 0usize as LLVMContextRef;
  let null_value = 0usize as LLVMValueRef;

  assert(
    raw_debug_types_expect_error(raw_module_debug_metadata_version(null_module)).kind()
      == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(raw_strip_module_debug_info(null_module)).kind()
      == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(raw_constant_as_metadata(null_context, null_value)).kind()
      == ErrorKind::NullHandle,
  );
  assert(
    raw_debug_types_expect_error(raw_constant_as_metadata(context, null_value)).kind()
      == ErrorKind::NullHandle,
  );
  assert_eq!(raw_debug_types_expect(raw_module_debug_metadata_version(module)), 0u32);
  assert_eq!(raw_debug_types_expect(raw_strip_module_debug_info(module)), false);

  let i32_llvm_type = dbg_ffi_i32(context);
  let constant = raw_debug_types_expect(raw_const_int(context, i32_llvm_type, 3u64, false));
  let metadata = raw_debug_types_expect(raw_constant_as_metadata(context, constant));
  raw_debug_types_expect(
    raw_add_module_flag(module, 1u32, "Debug Info Version", metadata),
  );
  assert_eq!(
    raw_debug_types_expect(raw_module_debug_metadata_version(module)),
    3u32,
  );
  let builder = dbg_ffi_builder(module);
  let file = dbg_ffi_file(builder);
  let _compile_unit = dbg_ffi_compile_unit(builder, file);
  raw_debug_types_expect(raw_finalize_di_builder(builder));
  raw_dispose_di_builder(builder);
  assert_eq!(raw_debug_types_expect(raw_strip_module_debug_info(module)), true);
  assert_eq!(raw_debug_types_expect(raw_module_debug_metadata_version(module)), 3u32);
  raw_dispose_module(module);
  raw_dispose_context(context);
}
