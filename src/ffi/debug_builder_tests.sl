// Unit tests for the private DIBuilder, debug metadata constructor, debug
// query, and debug record FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func dbg_ffi_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw debug operation must fail"),
    Result::Err(error) => error,
  }
}

func dbg_ffi_context() -> LLVMContextRef {
  match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func dbg_ffi_module(context: LLVMContextRef, name: *str) -> LLVMModuleRef {
  match raw_create_module(context, name) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  }
}

func dbg_ffi_builder(module: LLVMModuleRef) -> LLVMDIBuilderRef {
  match raw_create_di_builder(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DIBuilder creation must succeed"),
  }
}

func dbg_ffi_file(builder: LLVMDIBuilderRef) -> LLVMMetadataRef {
  match raw_di_builder_create_file(builder, "debug.c", "/src") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DIFile creation must succeed"),
  }
}

func dbg_ffi_compile_unit(
  builder: LLVMDIBuilderRef,
  file: LLVMMetadataRef,
) -> LLVMMetadataRef {
  match raw_di_builder_create_compile_unit(
    builder,
    1u32,
    file,
    "sllvm",
    false,
    "-g -O0",
    1u32,
    "",
    1u32,
    0u32,
    false,
    false,
    "/sysroot",
    "sdk-1",
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DICompileUnit creation must succeed"),
  }
}

func dbg_ffi_basic_type(
  builder: LLVMDIBuilderRef,
  name: *str,
) -> LLVMMetadataRef {
  match raw_di_builder_create_basic_type(builder, name, 32u64, 5u32, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DIBasicType creation must succeed"),
  }
}

func dbg_ffi_subroutine_type(
  builder: LLVMDIBuilderRef,
  file: LLVMMetadataRef,
  parameter_type: LLVMMetadataRef,
) -> LLVMMetadataRef {
  let mut parameters = Vec::<LLVMMetadataRef>::new();
  parameters.push(0usize as LLVMMetadataRef);
  parameters.push(parameter_type);
  match raw_di_builder_create_subroutine_type(
    builder,
    file,
    parameters.as_mut_ptr(),
    2usize,
    0u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DISubroutineType creation must succeed"),
  }
}

func dbg_ffi_subprogram(
  builder: LLVMDIBuilderRef,
  compile_unit: LLVMMetadataRef,
  file: LLVMMetadataRef,
  subroutine_type: LLVMMetadataRef,
) -> LLVMMetadataRef {
  match raw_di_builder_create_function(
    builder,
    compile_unit,
    "compute",
    "compute",
    file,
    12u32,
    subroutine_type,
    true,
    true,
    13u32,
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DISubprogram creation must succeed"),
  }
}

func dbg_ffi_i32(context: LLVMContextRef) -> LLVMTypeRef {
  match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  }
}

func dbg_ffi_function(
  module: LLVMModuleRef,
  context: LLVMContextRef,
  name: *str,
) -> LLVMValueRef {
  let i32_type = dbg_ffi_i32(context);
  let mut empty_params = Vec::<LLVMTypeRef>::new();
  let function_type = match raw_function_type(
    i32_type,
    empty_params.as_mut_ptr(),
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  match raw_add_function(module, context, name, function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

func dbg_ffi_expression(builder: LLVMDIBuilderRef) -> LLVMMetadataRef {
  match raw_di_builder_create_expression(
    builder,
    0usize as *raw mut u64,
    0usize,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DIExpression creation must succeed"),
  }
}

@test
func raw_di_builder_handles_and_files_validate() {
  let context = dbg_ffi_context();
  let module = dbg_ffi_module(context, "raw-di-files");
  let null_module = 0usize as LLVMModuleRef;
  let null_builder = 0usize as LLVMDIBuilderRef;
  let null_metadata = 0usize as LLVMMetadataRef;

  assert(dbg_ffi_expect_error(raw_create_di_builder(null_module)).kind() == ErrorKind::NullHandle);
  assert(
    dbg_ffi_expect_error(
      raw_create_di_builder_disallow_unresolved(null_module),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(dbg_ffi_expect_error(raw_finalize_di_builder(null_builder)).kind() == ErrorKind::NullHandle);
  raw_dispose_di_builder(null_builder);
  assert(raw_module_has_compile_unit(null_module).is_err());
  assert(raw_module_is_new_dbg_info_format(null_module).is_err());
  assert(raw_module_has_compile_unit(module).unwrap() == false);

  let builder = dbg_ffi_builder(module);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file(null_builder, "debug.c", "/src"),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file(builder, "bad\u{0}name", "/src"),
    ).kind() == ErrorKind::NulInString,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file(builder, "debug.c", "bad\u{0}dir"),
    ).kind() == ErrorKind::NulInString,
  );
  let file = dbg_ffi_file(builder);
  assert(raw_metadata_kind(file) == 15u32);

  assert(raw_di_file_directory(file).unwrap().as_str() == "/src");
  assert(raw_di_file_filename(file).unwrap().as_str() == "debug.c");
  assert(raw_di_file_source(file).unwrap().as_str() == "");
  assert(dbg_ffi_expect_error(raw_di_file_directory(null_metadata)).kind() == ErrorKind::NullHandle);
  let text = match raw_md_string(context, "not-a-file") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  assert(raw_di_file_directory(text).is_err());
  assert(raw_di_file_filename(text).is_err());
  assert(raw_di_file_source(text).is_err());

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file_with_checksum(
        null_builder,
        "debug.c",
        "/src",
        0u32,
        "d41d8cd98f00b204e9800998ecf8427e",
        "",
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file_with_checksum(
        builder,
        "debug.c",
        "/src",
        3u32,
        "abcd",
        "",
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file_with_checksum(
        builder,
        "bad\u{0}name",
        "/src",
        0u32,
        "abcd",
        "",
      ),
    ).kind() == ErrorKind::NulInString,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file_with_checksum(
        builder,
        "debug.c",
        "bad\u{0}dir",
        0u32,
        "abcd",
        "",
      ),
    ).kind() == ErrorKind::NulInString,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file_with_checksum(
        builder,
        "debug.c",
        "/src",
        0u32,
        "bad\u{0}checksum",
        "",
      ),
    ).kind() == ErrorKind::NulInString,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_file_with_checksum(
        builder,
        "debug.c",
        "/src",
        0u32,
        "abcd",
        "bad\u{0}source",
      ),
    ).kind() == ErrorKind::NulInString,
  );
  let checksum_file = match raw_di_builder_create_file_with_checksum(
    builder,
    "debug.c",
    "/src",
    0u32,
    "d41d8cd98f00b204e9800998ecf8427e",
    "int main(void) { return 0; }",
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DIFile with checksum creation must succeed"),
  };
  assert(raw_metadata_kind(checksum_file) == 15u32);
  assert(raw_di_file_directory(checksum_file).unwrap().as_str() == "/src");
  assert(raw_di_file_filename(checksum_file).unwrap().as_str() == "debug.c");
  assert(
    raw_di_file_source(checksum_file).unwrap().as_str()
      == "int main(void) { return 0; }",
  );

  assert(raw_finalize_di_builder(builder).is_ok());
  raw_dispose_di_builder(builder);

  let strict_module = dbg_ffi_module(context, "raw-di-strict");
  let strict_builder = match raw_create_di_builder_disallow_unresolved(strict_module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("strict DIBuilder creation must succeed"),
  };
  assert(raw_finalize_di_builder(strict_builder).is_ok());
  raw_dispose_di_builder(strict_builder);
  raw_dispose_module(strict_module);
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_di_builder_constructors_validate_kinds_and_strings() {
  let context = dbg_ffi_context();
  let module = dbg_ffi_module(context, "raw-di-constructors");
  let builder = dbg_ffi_builder(module);
  let file = dbg_ffi_file(builder);
  let compile_unit = dbg_ffi_compile_unit(builder, file);
  let basic_type = dbg_ffi_basic_type(builder, "int");
  let subroutine_type = dbg_ffi_subroutine_type(builder, file, basic_type);
  let subprogram = dbg_ffi_subprogram(
    builder,
    compile_unit,
    file,
    subroutine_type,
  );
  let text = match raw_md_string(context, "not-debug") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  let null_builder = 0usize as LLVMDIBuilderRef;
  let null_metadata = 0usize as LLVMMetadataRef;

  assert(raw_metadata_kind(compile_unit) == 16u32);
  assert(raw_metadata_kind(basic_type) == 11u32);
  assert(raw_metadata_kind(subroutine_type) == 14u32);
  assert(raw_metadata_kind(subprogram) == 17u32);
  assert(raw_module_has_compile_unit(module).unwrap() == true);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_compile_unit(
        null_builder,
        1u32,
        file,
        "sllvm",
        false,
        "",
        1u32,
        "",
        1u32,
        0u32,
        false,
        false,
        "",
        "",
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_compile_unit(
        builder,
        63u32,
        file,
        "sllvm",
        false,
        "",
        1u32,
        "",
        1u32,
        0u32,
        false,
        false,
        "",
        "",
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_compile_unit(
        builder,
        1u32,
        file,
        "sllvm",
        false,
        "",
        1u32,
        "",
        3u32,
        0u32,
        false,
        false,
        "",
        "",
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_compile_unit(
        builder,
        1u32,
        text,
        "sllvm",
        false,
        "",
        1u32,
        "",
        1u32,
        0u32,
        false,
        false,
        "",
        "",
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_compile_unit(
        builder,
        1u32,
        null_metadata,
        "sllvm",
        false,
        "",
        1u32,
        "",
        1u32,
        0u32,
        false,
        false,
        "",
        "",
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_compile_unit(
        builder,
        1u32,
        file,
        "bad\u{0}producer",
        false,
        "",
        1u32,
        "",
        1u32,
        0u32,
        false,
        false,
        "",
        "",
      ),
    ).kind() == ErrorKind::NulInString,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_compile_unit(
        builder,
        1u32,
        file,
        "sllvm",
        false,
        "",
        1u32,
        "",
        1u32,
        0u32,
        false,
        false,
        "bad\u{0}sysroot",
        "",
      ),
    ).kind() == ErrorKind::NulInString,
  );

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_module(builder, text, "m", "", "", ""),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_module(null_builder, compile_unit, "m", "", "", ""),
    ).kind() == ErrorKind::NullHandle,
  );
  let di_module = match raw_di_builder_create_module(
    builder,
    compile_unit,
    "demo",
    "",
    "/include",
    "",
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DIModule creation must succeed"),
  };
  assert(raw_metadata_kind(di_module) == 21u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_namespace(builder, text, "ns", false),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let namespace = match raw_di_builder_create_namespace(
    builder,
    compile_unit,
    "ns",
    true,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DINamespace creation must succeed"),
  };
  assert(raw_metadata_kind(namespace) == 20u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_basic_type(builder, "int", 32u64, 19u32, 0u32),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_basic_type(
        builder,
        "int",
        32u64,
        5u32,
        0x80000000u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_basic_type(
        builder,
        "bad\u{0}type",
        32u64,
        5u32,
        0u32,
      ),
    ).kind() == ErrorKind::NulInString,
  );

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_subroutine_type(
        builder,
        text,
        0usize as *raw mut LLVMMetadataRef,
        0usize,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_subroutine_type(
        builder,
        file,
        0usize as *raw mut LLVMMetadataRef,
        0usize,
        0x80000000u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_subroutine_type(
        builder,
        file,
        0usize as *raw mut LLVMMetadataRef,
        4_294_967_296usize,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_subroutine_type(
        builder,
        file,
        0usize as *raw mut LLVMMetadataRef,
        1usize,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let mut bad_return = Vec::<LLVMMetadataRef>::new();
  bad_return.push(text);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_subroutine_type(
        builder,
        file,
        bad_return.as_mut_ptr(),
        1usize,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let mut null_parameter = Vec::<LLVMMetadataRef>::new();
  null_parameter.push(0usize as LLVMMetadataRef);
  null_parameter.push(0usize as LLVMMetadataRef);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_subroutine_type(
        builder,
        file,
        null_parameter.as_mut_ptr(),
        2usize,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let mut bad_parameter = Vec::<LLVMMetadataRef>::new();
  bad_parameter.push(0usize as LLVMMetadataRef);
  bad_parameter.push(text);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_subroutine_type(
        builder,
        file,
        bad_parameter.as_mut_ptr(),
        2usize,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let void_type = match raw_di_builder_create_subroutine_type(
    builder,
    file,
    0usize as *raw mut LLVMMetadataRef,
    0usize,
    0u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void DISubroutineType creation must succeed"),
  };
  assert(raw_metadata_kind(void_type) == 14u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_function(
        builder,
        text,
        "f",
        "f",
        file,
        1u32,
        subroutine_type,
        false,
        true,
        1u32,
        0u32,
        false,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_function(
        builder,
        compile_unit,
        "f",
        "f",
        basic_type,
        1u32,
        subroutine_type,
        false,
        true,
        1u32,
        0u32,
        false,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_function(
        builder,
        compile_unit,
        "f",
        "f",
        file,
        1u32,
        basic_type,
        false,
        true,
        1u32,
        0u32,
        false,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_function(
        builder,
        compile_unit,
        "f",
        "f",
        file,
        1u32,
        subroutine_type,
        false,
        true,
        1u32,
        0x80000000u32,
        false,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_function(
        builder,
        compile_unit,
        "bad\u{0}f",
        "f",
        file,
        1u32,
        subroutine_type,
        false,
        true,
        1u32,
        0u32,
        false,
      ),
    ).kind() == ErrorKind::NulInString,
  );

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_lexical_block(builder, file, file, 1u32, 1u32),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_lexical_block(builder, subprogram, text, 1u32, 1u32),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let block = match raw_di_builder_create_lexical_block(
    builder,
    subprogram,
    file,
    8u32,
    3u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILexicalBlock creation must succeed"),
  };
  assert(raw_metadata_kind(block) == 18u32);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_lexical_block_file(
        builder,
        file,
        file,
        1u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_lexical_block_file(
        builder,
        subprogram,
        text,
        1u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let block_file = match raw_di_builder_create_lexical_block_file(
    builder,
    subprogram,
    file,
    7u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILexicalBlockFile creation must succeed"),
  };
  assert(raw_metadata_kind(block_file) == 19u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_imported_module_from_namespace(
        builder,
        compile_unit,
        basic_type,
        file,
        3u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let imported_module = match raw_di_builder_imported_module_from_namespace(
    builder,
    compile_unit,
    namespace,
    file,
    3u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("imported module creation must succeed"),
  };
  assert(raw_metadata_kind(imported_module) == 28u32);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_imported_module_from_alias(
        builder,
        compile_unit,
        basic_type,
        file,
        4u32,
        0usize as *raw mut LLVMMetadataRef,
        0usize,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_imported_module_from_alias(
        builder,
        compile_unit,
        imported_module,
        file,
        4u32,
        0usize as *raw mut LLVMMetadataRef,
        1usize,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let mut bad_elements = Vec::<LLVMMetadataRef>::new();
  bad_elements.push(text);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_imported_module_from_alias(
        builder,
        compile_unit,
        imported_module,
        file,
        4u32,
        bad_elements.as_mut_ptr(),
        1usize,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let imported_alias = match raw_di_builder_imported_module_from_alias(
    builder,
    compile_unit,
    imported_module,
    file,
    4u32,
    0usize as *raw mut LLVMMetadataRef,
    0usize,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("aliased imported module creation must succeed"),
  };
  assert(raw_metadata_kind(imported_alias) == 28u32);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_imported_module_from_module(
        builder,
        compile_unit,
        namespace,
        file,
        5u32,
        0usize as *raw mut LLVMMetadataRef,
        0usize,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let imported_from_module = match raw_di_builder_imported_module_from_module(
    builder,
    compile_unit,
    di_module,
    file,
    5u32,
    0usize as *raw mut LLVMMetadataRef,
    0usize,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("imported module from module creation must succeed"),
  };
  assert(raw_metadata_kind(imported_from_module) == 28u32);
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_imported_declaration(
        builder,
        compile_unit,
        namespace,
        file,
        6u32,
        "decl",
        0usize as *raw mut LLVMMetadataRef,
        0usize,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_imported_declaration(
        builder,
        compile_unit,
        subprogram,
        file,
        6u32,
        "bad\u{0}decl",
        0usize as *raw mut LLVMMetadataRef,
        0usize,
      ),
    ).kind() == ErrorKind::NulInString,
  );
  let imported_decl = match raw_di_builder_imported_declaration(
    builder,
    compile_unit,
    subprogram,
    file,
    6u32,
    "decl",
    0usize as *raw mut LLVMMetadataRef,
    0usize,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("imported declaration creation must succeed"),
  };
  assert(raw_metadata_kind(imported_decl) == 28u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_debug_location(
        0usize as LLVMContextRef,
        1u32,
        1u32,
        subprogram,
        null_metadata,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_debug_location(
        context,
        1u32,
        1u32,
        file,
        null_metadata,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_debug_location(
        context,
        1u32,
        1u32,
        subprogram,
        text,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let location = match raw_di_builder_create_debug_location(
    context,
    10u32,
    2u32,
    subprogram,
    null_metadata,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILocation creation must succeed"),
  };
  assert(raw_metadata_kind(location) == 5u32);
  let inlined_location = match raw_di_builder_create_debug_location(
    context,
    11u32,
    4u32,
    subprogram,
    location,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("inlined DILocation creation must succeed"),
  };
  assert(raw_metadata_kind(inlined_location) == 5u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_expression(
        null_builder,
        0usize as *raw mut u64,
        0usize,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_expression(
        builder,
        0usize as *raw mut u64,
        4_294_967_296usize,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_expression(
        builder,
        0usize as *raw mut u64,
        1usize,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let expression = dbg_ffi_expression(builder);
  assert(raw_metadata_kind(expression) == 6u32);
  let constant_expression = match raw_di_builder_create_constant_value_expression(
    builder,
    7u64,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant DIExpression creation must succeed"),
  };
  assert(raw_metadata_kind(constant_expression) == 6u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_global_variable_expression(
        builder,
        compile_unit,
        "g",
        "g",
        file,
        1u32,
        basic_type,
        false,
        basic_type,
        null_metadata,
        32u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_global_variable_expression(
        builder,
        compile_unit,
        "g",
        "g",
        file,
        1u32,
        text,
        false,
        expression,
        null_metadata,
        32u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_global_variable_expression(
        builder,
        compile_unit,
        "g",
        "g",
        file,
        1u32,
        basic_type,
        false,
        expression,
        file,
        32u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_global_variable_expression(
        builder,
        compile_unit,
        "bad\u{0}g",
        "g",
        file,
        1u32,
        basic_type,
        false,
        expression,
        null_metadata,
        32u32,
      ),
    ).kind() == ErrorKind::NulInString,
  );
  let global_expression = match raw_di_builder_create_global_variable_expression(
    builder,
    compile_unit,
    "g",
    "g",
    file,
    1u32,
    basic_type,
    true,
    expression,
    null_metadata,
    32u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DIGlobalVariableExpression creation must succeed"),
  };
  assert(raw_metadata_kind(global_expression) == 7u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_auto_variable(
        builder,
        file,
        "x",
        file,
        1u32,
        basic_type,
        false,
        0u32,
        32u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_auto_variable(
        builder,
        subprogram,
        "x",
        file,
        1u32,
        basic_type,
        false,
        0x80000000u32,
        32u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_auto_variable(
        builder,
        subprogram,
        "bad\u{0}x",
        file,
        1u32,
        basic_type,
        false,
        0u32,
        32u32,
      ),
    ).kind() == ErrorKind::NulInString,
  );
  let local_variable = match raw_di_builder_create_auto_variable(
    builder,
    subprogram,
    "x",
    file,
    20u32,
    basic_type,
    false,
    0u32,
    32u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILocalVariable creation must succeed"),
  };
  assert(raw_metadata_kind(local_variable) == 25u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_parameter_variable(
        builder,
        subprogram,
        "arg",
        0u32,
        file,
        1u32,
        basic_type,
        false,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_parameter_variable(
        builder,
        file,
        "arg",
        1u32,
        file,
        1u32,
        basic_type,
        false,
        0u32,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  let parameter = match raw_di_builder_create_parameter_variable(
    builder,
    subprogram,
    "arg",
    1u32,
    file,
    21u32,
    basic_type,
    false,
    0u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter DILocalVariable creation must succeed"),
  };
  assert(raw_metadata_kind(parameter) == 25u32);

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_label(builder, file, "lbl", file, 1u32, false),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_create_label(
        builder,
        subprogram,
        "bad\u{0}lbl",
        file,
        1u32,
        false,
      ),
    ).kind() == ErrorKind::NulInString,
  );
  let label = match raw_di_builder_create_label(
    builder,
    subprogram,
    "lbl",
    file,
    22u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILabel creation must succeed"),
  };
  assert(raw_metadata_kind(label) == 26u32);

  assert(
    dbg_ffi_expect_error(
      raw_finalize_di_subprogram(null_builder, subprogram),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_finalize_di_subprogram(builder, basic_type),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(raw_finalize_di_subprogram(builder, subprogram).is_ok());
  assert(raw_finalize_di_builder(builder).is_ok());
  raw_dispose_di_builder(builder);
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_di_builder_records_and_queries_validate() {
  let context = dbg_ffi_context();
  let module = dbg_ffi_module(context, "raw-di-records");
  let builder = dbg_ffi_builder(module);
  let file = dbg_ffi_file(builder);
  let compile_unit = dbg_ffi_compile_unit(builder, file);
  let basic_type = dbg_ffi_basic_type(builder, "int");
  let subroutine_type = dbg_ffi_subroutine_type(builder, file, basic_type);
  let subprogram = dbg_ffi_subprogram(
    builder,
    compile_unit,
    file,
    subroutine_type,
  );
  let function = dbg_ffi_function(module, context, "compute");
  let entry = match raw_append_basic_block(context, function, "entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("basic block creation must succeed"),
  };
  let ir_builder = match raw_create_builder(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("IR builder creation must succeed"),
  };
  assert(raw_position_builder_at_end(ir_builder, entry).is_ok());
  let i32_type = dbg_ffi_i32(context);
  let storage = match raw_build_alloca(ir_builder, i32_type, "storage") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("alloca construction must succeed"),
  };
  let zero = match raw_int_constant(i32_type, 0u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };
  let local_variable = match raw_di_builder_create_auto_variable(
    builder,
    subprogram,
    "x",
    file,
    20u32,
    basic_type,
    false,
    0u32,
    32u32,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILocalVariable creation must succeed"),
  };
  let expression = dbg_ffi_expression(builder);
  let location = match raw_di_builder_create_debug_location(
    context,
    10u32,
    2u32,
    subprogram,
    0usize as LLVMMetadataRef,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILocation creation must succeed"),
  };
  let label = match raw_di_builder_create_label(
    builder,
    subprogram,
    "lbl",
    file,
    22u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("DILabel creation must succeed"),
  };
  let text = match raw_md_string(context, "not-debug") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  let null_builder = 0usize as LLVMDIBuilderRef;
  let null_ir_builder = 0usize as LLVMBuilderRef;
  let null_value = 0usize as LLVMValueRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  let null_metadata = 0usize as LLVMMetadataRef;

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_before(
        null_builder,
        storage,
        local_variable,
        expression,
        location,
        storage,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_before(
        builder,
        null_value,
        local_variable,
        expression,
        location,
        storage,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_before(
        builder,
        storage,
        basic_type,
        expression,
        location,
        storage,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_before(
        builder,
        storage,
        local_variable,
        basic_type,
        location,
        storage,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_before(
        builder,
        storage,
        local_variable,
        expression,
        basic_type,
        storage,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_before(
        builder,
        storage,
        local_variable,
        expression,
        location,
        null_value,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_before(
        builder,
        storage,
        local_variable,
        expression,
        location,
        zero,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_declare_at_end(
        builder,
        storage,
        local_variable,
        expression,
        location,
        null_block,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_dbg_value_before(
        builder,
        zero,
        basic_type,
        expression,
        location,
        storage,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_dbg_value_at_end(
        builder,
        null_value,
        local_variable,
        expression,
        location,
        entry,
      ),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_label_before(
        builder,
        basic_type,
        location,
        storage,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_label_before(
        builder,
        label,
        basic_type,
        storage,
      ),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_insert_label_at_end(
        builder,
        label,
        location,
        null_block,
      ),
    ).kind() == ErrorKind::NullHandle,
  );

  assert(
    raw_di_builder_insert_declare_at_end(
      builder,
      storage,
      local_variable,
      expression,
      location,
      entry,
    ).is_ok(),
  );
  assert(
    raw_di_builder_insert_dbg_value_at_end(
      builder,
      zero,
      local_variable,
      expression,
      location,
      entry,
    ).is_ok(),
  );
  assert(
    raw_di_builder_insert_label_at_end(builder, label, location, entry).is_ok(),
  );

  let ret = match raw_build_ret(ir_builder, zero) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("return construction must succeed"),
  };
  assert(raw_instruction_count(entry) >= 1usize);

  assert(
    raw_di_builder_insert_declare_before(
      builder,
      storage,
      local_variable,
      expression,
      location,
      ret,
    ).is_ok(),
  );
  assert(
    raw_di_builder_insert_declare_at_end(
      builder,
      storage,
      local_variable,
      expression,
      location,
      entry,
    ).is_ok(),
  );
  assert(
    raw_di_builder_insert_dbg_value_before(
      builder,
      zero,
      local_variable,
      expression,
      location,
      ret,
    ).is_ok(),
  );
  assert(
    raw_di_builder_insert_dbg_value_at_end(
      builder,
      zero,
      local_variable,
      expression,
      location,
      entry,
    ).is_ok(),
  );
  assert(
    raw_di_builder_insert_label_before(
      builder,
      label,
      location,
      ret,
    ).is_ok(),
  );
  assert(
    raw_di_builder_insert_label_at_end(builder, label, location, entry).is_ok(),
  );

  assert(
    dbg_ffi_expect_error(
      raw_di_set_subprogram(null_value, subprogram),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_set_subprogram(zero, subprogram),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_set_subprogram(function, basic_type),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_set_subprogram(function, null_metadata),
    ).kind() == ErrorKind::NullHandle,
  );
  match raw_di_get_subprogram(function) {
    Result::Ok(Option::None) => {}
    _ => panic("an unattached function must have no subprogram"),
  }
  assert(raw_di_set_subprogram(function, subprogram).is_ok());
  match raw_di_get_subprogram(function) {
    Result::Ok(Option::Some(value)) => {
      assert((value as usize) == (subprogram as usize));
    }
    _ => panic("the attached subprogram must be returned"),
  }
  assert(
    dbg_ffi_expect_error(
      raw_di_get_subprogram(null_value),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_get_subprogram(zero),
    ).kind() == ErrorKind::InvalidArgument,
  );

  match raw_di_instruction_debug_location(ret) {
    Result::Ok(Option::None) => {}
    _ => panic("a new instruction must have no debug location"),
  }
  assert(
    dbg_ffi_expect_error(
      raw_di_instruction_debug_location(null_value),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_instruction_debug_location(zero),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_instruction_set_debug_location(null_value, location),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_instruction_set_debug_location(zero, location),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_instruction_set_debug_location(ret, basic_type),
    ).kind() == ErrorKind::InvalidArgument,
  );
  assert(raw_di_instruction_set_debug_location(ret, location).is_ok());
  match raw_di_instruction_debug_location(ret) {
    Result::Ok(Option::Some(value)) => {
      assert(raw_metadata_kind(value) == 5u32);
      assert(raw_di_location_line(value).unwrap() == 10u32);
      assert(raw_di_location_column(value).unwrap() == 2u32);
      let scope = raw_di_location_scope(value).unwrap();
      assert((scope as usize) == (subprogram as usize));
      match raw_di_location_inlined_at(value) {
        Result::Ok(Option::None) => {}
        _ => panic("a non-inlined location must have no inlined-at"),
      }
    }
    _ => panic("the instruction debug location must be returned"),
  }
  assert(
    dbg_ffi_expect_error(raw_di_location_line(text)).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(raw_di_location_column(text)).kind() == ErrorKind::InvalidArgument,
  );
  assert(
    dbg_ffi_expect_error(raw_di_location_scope(text)).kind() == ErrorKind::InvalidArgument,
  );
  assert(raw_di_instruction_set_debug_location(ret, null_metadata).is_ok());
  match raw_di_instruction_debug_location(ret) {
    Result::Ok(Option::None) => {}
    _ => panic("clearing the instruction debug location must work"),
  }

  assert(
    dbg_ffi_expect_error(
      raw_di_builder_current_location(null_ir_builder),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_set_location(null_ir_builder, location),
    ).kind() == ErrorKind::NullHandle,
  );
  assert(
    dbg_ffi_expect_error(
      raw_di_builder_set_location(ir_builder, basic_type),
    ).kind() == ErrorKind::InvalidArgument,
  );
  match raw_di_builder_current_location(ir_builder) {
    Result::Ok(Option::None) => {}
    _ => panic("a new IR builder must have no debug location"),
  }
  assert(raw_di_builder_set_location(ir_builder, location).is_ok());
  match raw_di_builder_current_location(ir_builder) {
    Result::Ok(Option::Some(value)) => {
      assert((value as usize) == (location as usize));
    }
    _ => panic("the IR builder debug location must be returned"),
  }
  assert(raw_di_builder_set_location(ir_builder, null_metadata).is_ok());
  match raw_di_builder_current_location(ir_builder) {
    Result::Ok(Option::None) => {}
    _ => panic("clearing the IR builder debug location must work"),
  }
  match raw_module_is_new_dbg_info_format(module) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("debug-info format query must succeed"),
  }

  raw_dispose_builder(ir_builder);
  assert(raw_finalize_di_subprogram(builder, subprogram).is_ok());
  assert(raw_finalize_di_builder(builder).is_ok());
  raw_dispose_di_builder(builder);
  raw_dispose_module(module);
  raw_dispose_context(context);
}
