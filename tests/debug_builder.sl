// Integration tests for DIBuilder, debug scopes, types, variables,
// expressions, debug locations, subprogram attachment, validation, and
// lifecycle. The tests exercise only the public sllvm API.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::ChecksumKind;
use sllvm::Context;
use sllvm::DebugFlag;
use sllvm::DebugFlags;
use sllvm::DIBuilder;
use sllvm::DIBasicType;
use sllvm::DICompileUnit;
use sllvm::DIExpression;
use sllvm::DIFile;
use sllvm::DIGlobalVariableExpression;
use sllvm::DIImportedEntity;
use sllvm::DILabel;
use sllvm::DILexicalBlock;
use sllvm::DILexicalBlockFile;
use sllvm::DILocation;
use sllvm::DIModule;
use sllvm::DINamespace;
use sllvm::DIScope;
use sllvm::DISubprogram;
use sllvm::DISubroutineType;
use sllvm::DIType;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Metadata;
use sllvm::Module;
use sllvm::Type;
use sllvm::TypeEncoding;

func expect_context(result: Result<Context, Error>) -> Context {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func expect_module<'ctx>(result: Result<Module<'ctx>, Error>) -> Module<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  }
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type construction must succeed"),
  }
}

func expect_function<'m, 'ctx>(
  result: Result<Function<'m, 'ctx>, Error>,
) -> Function<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

func expect_block<'m, 'ctx>(
  result: Result<BasicBlock<'m, 'ctx>, Error>,
) -> BasicBlock<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  }
}

func expect_builder<'m, 'ctx>(
  result: Result<Builder<'m, 'ctx>, Error>,
) -> Builder<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  }
}

func expect_di_builder<'m, 'ctx>(
  result: Result<DIBuilder<'m, 'ctx>, Error>,
) -> DIBuilder<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("debug builder creation must succeed"),
  }
}

func expect_file<'ctx>(result: Result<DIFile<'ctx>, Error>) -> DIFile<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("debug file creation must succeed"),
  }
}

func expect_compile_unit<'ctx>(
  result: Result<DICompileUnit<'ctx>, Error>,
) -> DICompileUnit<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("compile unit creation must succeed"),
  }
}

func expect_subprogram<'ctx>(
  result: Result<DISubprogram<'ctx>, Error>,
) -> DISubprogram<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("subprogram creation must succeed"),
  }
}

func expect_lexical_block<'ctx>(
  result: Result<DILexicalBlock<'ctx>, Error>,
) -> DILexicalBlock<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("lexical block creation must succeed"),
  }
}

func expect_lexical_block_file<'ctx>(
  result: Result<DILexicalBlockFile<'ctx>, Error>,
) -> DILexicalBlockFile<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("lexical block file creation must succeed"),
  }
}

func expect_namespace<'ctx>(
  result: Result<DINamespace<'ctx>, Error>,
) -> DINamespace<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("namespace creation must succeed"),
  }
}

func expect_di_module<'ctx>(result: Result<DIModule<'ctx>, Error>) -> DIModule<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("debug module creation must succeed"),
  }
}

func expect_imported<'ctx>(
  result: Result<DIImportedEntity<'ctx>, Error>,
) -> DIImportedEntity<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("imported entity creation must succeed"),
  }
}

func expect_location<'ctx>(
  result: Result<DILocation<'ctx>, Error>,
) -> DILocation<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("debug location creation must succeed"),
  }
}

func expect_basic_type<'ctx>(
  result: Result<DIBasicType<'ctx>, Error>,
) -> DIBasicType<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("basic type creation must succeed"),
  }
}

func expect_subroutine_type<'ctx>(
  result: Result<DISubroutineType<'ctx>, Error>,
) -> DISubroutineType<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("subroutine type creation must succeed"),
  }
}

func expect_expression<'ctx>(
  result: Result<DIExpression<'ctx>, Error>,
) -> DIExpression<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("expression creation must succeed"),
  }
}

func expect_global_expression<'ctx>(
  result: Result<DIGlobalVariableExpression<'ctx>, Error>,
) -> DIGlobalVariableExpression<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global variable expression creation must succeed"),
  }
}

func expect_label<'ctx>(result: Result<DILabel<'ctx>, Error>) -> DILabel<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("label creation must succeed"),
  }
}

func expect_scope<'ctx>(result: Result<DIScope<'ctx>, Error>) -> DIScope<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("scope query must succeed"),
  }
}

func expect_type_query<'ctx>(result: Result<DIType<'ctx>, Error>) -> DIType<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type query must succeed"),
  }
}

func expect_metadata<'ctx>(
  result: Result<Metadata<'ctx>, Error>,
) -> Metadata<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata conversion must succeed"),
  }
}

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_value_named<T>(result: Result<T, Error>, label: *str) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => {
      match error.message() {
        Option::Some(message) => panic(message),
        Option::None => panic(label),
      }
    }
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("string query must succeed"),
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_ok_named(result: Result<(), Error>, label: *str) {
  match result {
    Result::Ok(_) => {}
    Result::Err(error) => {
      match error.message() {
        Option::Some(message) => panic(message),
        Option::None => panic(label),
      }
    }
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_some<T>(result: Result<Option<T>, Error>) -> T {
  match result {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("the option must be present"),
    Result::Err(_) => panic("option query must succeed"),
  }
}

func assert_invalid(error: Error, expected: *str) {
  assert(error.kind() == ErrorKind::InvalidArgument);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_wrong_owner(error: Error, expected: *str) {
  assert(error.kind() == ErrorKind::WrongOwner);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func debug_function<'m, 'ctx>(
  module: *'m Module<'ctx>,
  context: *'ctx Context,
  name: *str,
) -> Function<'m, 'ctx> {
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 1] = [i32_type];
  let function_type = expect_type(
    context.function_type(i32_type, &params[..], false),
  );
  let created: Result<Function<'m, 'ctx>, Error> = module.add_function(
    name,
    function_type,
  );
  match created {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

@test
func debug_builder_builds_compile_unit_and_scopes() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-scopes"));
  let function = debug_function(&module, &context, "compute");
  let mut di = expect_di_builder(DIBuilder::new(&module));

  let file = expect_file(di.file("debug.c", "/src"));
  assert_eq!(expect_string(file.directory()).as_str(), "/src");
  assert_eq!(expect_string(file.filename()).as_str(), "debug.c");
  assert_eq!(expect_string(file.source()).as_str(), "");

  let checksum_file = expect_file(di.file_with_checksum(
    "debug.c",
    "/src",
    ChecksumKind::MD5,
    "0123456789abcdef0123456789abcdef",
    "int main(void) { return 0; }\n",
  ));
  assert(expect_string(checksum_file.source()).as_str().contains("int main"));
  assert_eq!(
    expect_string(checksum_file.source()).as_str(),
    "int main(void) { return 0; }\n",
  );
  assert_invalid(
    expect_error(di.file("", "/src")),
    "file name must not be empty",
  );
  assert_invalid(
    expect_error(di.file_with_checksum(
      "debug.c",
      "/src",
      ChecksumKind::SHA1,
      "0123456789abcdef0123456789abcdef",
      "",
    )),
    "checksum must contain 40 hexadecimal digits",
  );
  assert_invalid(
    expect_error(di.file_with_checksum(
      "debug.c",
      "/src",
      ChecksumKind::MD5,
      "0123456789abcdef0123456789abcdeg",
      "",
    )),
    "checksum must contain hexadecimal digits",
  );
  assert_invalid(
    expect_error(di.file_with_checksum(
      "debug.c",
      "/src",
      ChecksumKind::Unknown(9u32),
      "0123456789abcdef0123456789abcdef",
      "",
    )),
    "checksum kind code is not supported",
  );

  let compile_unit = expect_compile_unit(di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "-g -O0",
    1u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    false,
    true,
    "/sysroot",
    "sdk-1",
  ));
  let unit_file = expect_file(compile_unit.file());
  assert(unit_file.is_same(file));
  assert(compile_unit.language().unwrap() == DWARFSourceLanguage::C);
  assert_eq!(expect_string(compile_unit.producer()).as_str(), "sllvm");
  assert(!compile_unit.is_optimized().unwrap());
  assert_eq!(expect_string(compile_unit.flags()).as_str(), "-g -O0");
  assert_eq!(compile_unit.runtime_version().unwrap(), 1u32);
  assert_eq!(expect_string(compile_unit.split_name()).as_str(), "");
  assert(compile_unit.emission_kind().unwrap() == DWARFEmissionKind::Full);
  assert_eq!(compile_unit.dwo_id().unwrap(), 0u32);
  assert(!compile_unit.split_debug_inlining().unwrap());
  assert(compile_unit.debug_info_for_profiling().unwrap());
  assert_eq!(expect_string(compile_unit.sys_root()).as_str(), "/sysroot");
  assert_eq!(expect_string(compile_unit.sdk()).as_str(), "sdk-1");
  assert_eq!(
    expect_string(compile_unit.print_to_string()).as_str().contains("DW_LANG_C"),
    true,
  );

  let namespace = expect_namespace(di.namespace(
    compile_unit.as_scope(),
    "demo",
    true,
  ));
  assert_eq!(expect_string(namespace.name()).as_str(), "demo");
  assert(namespace.export_symbols().unwrap());
  let _namespace_scope = namespace.scope().unwrap();

  let di_module = expect_di_module(di.module(
    namespace.as_scope(),
    "demo_module",
    "-DDEMO=1",
    "/include",
    "/include/demo.apinotes",
  ));
  assert_eq!(expect_string(di_module.name()).as_str(), "demo_module");
  assert_eq!(
    expect_string(di_module.config_macros()).as_str(),
    "-DDEMO=1",
  );
  assert_eq!(expect_string(di_module.include_path()).as_str(), "/include");
  assert_eq!(
    expect_string(di_module.api_notes_file()).as_str(),
    "/include/demo.apinotes",
  );
  assert_eq!(
    di_module.scope().unwrap().unwrap().is_same(namespace.as_scope()),
    true,
  );

  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none().with(DebugFlag::Public),
  ));
  assert_eq!(expect_string(i32_type.name()).as_str(), "int");
  assert_eq!(i32_type.size_in_bits().unwrap(), 32u64);
  assert(i32_type.encoding().unwrap() == TypeEncoding::Signed);
  assert(i32_type.flags().unwrap().contains(DebugFlag::Public));
  assert(i32_type.as_type().kind().code() == 11u32);

  let parameter_types: [DIType; 1] = [i32_type.as_type()];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &parameter_types[..],
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  assert(function_type.flags().unwrap().contains(DebugFlag::Prototyped));
  let no_parameters: [DIType; 0] = [];
  let void_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::None,
    &no_parameters[..],
    DebugFlags::none(),
  ));
  assert(!void_type.print_to_string().unwrap().as_str().is_empty());

  let subprogram = expect_subprogram(di.subprogram(
    namespace.as_scope(),
    "compute",
    "compute_link",
    file,
    12u32,
    function_type,
    true,
    true,
    13u32,
    DebugFlags::none().with(DebugFlag::Prototyped),
    false,
  ));
  assert_eq!(expect_string(subprogram.name()).as_str(), "compute");
  assert_eq!(
    expect_string(subprogram.linkage_name()).as_str(),
    "compute_link",
  );
  let subprogram_scope = expect_some(subprogram.scope());
  assert(subprogram_scope.is_same(namespace.as_scope()));
  let subprogram_file = expect_some(subprogram.file());
  assert(subprogram_file.is_same(file));
  assert_eq!(subprogram.line().unwrap(), 12u32);
  assert_eq!(subprogram.scope_line().unwrap(), 13u32);
  assert(subprogram.function_type().unwrap().is_same(function_type));
  let unit = expect_some(subprogram.unit());
  assert(unit.is_same(compile_unit));
  assert(subprogram.flags().unwrap().contains(DebugFlag::Prototyped));
  assert(subprogram.is_local_to_unit().unwrap());
  assert(subprogram.is_definition().unwrap());
  assert(!subprogram.is_optimized().unwrap());

  expect_ok(di.finalize());
  assert_invalid(
    expect_error(di.file("late.c", "/src")),
    "debug builder is already finalized",
  );
  assert_invalid(
    expect_error(di.finalize_subprogram(subprogram)),
    "debug builder is already finalized",
  );
}

@test
func debug_builder_builds_blocks_variables_and_imports() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-vars"));
  let function = debug_function(&module, &context, "work");
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("vars.c", "/src"));
  let other_file = expect_file(di.file("other.c", "/src"));
  let compile_unit = expect_compile_unit(di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    true,
    "-g",
    0u32,
    "",
    DWARFEmissionKind::LineTablesOnly,
    0u32,
    true,
    false,
    "",
    "",
  ));
  assert(compile_unit.emission_kind().unwrap() == DWARFEmissionKind::LineTablesOnly);
  assert(compile_unit.is_optimized().unwrap());
  assert(compile_unit.split_debug_inlining().unwrap());
  assert(!compile_unit.debug_info_for_profiling().unwrap());

  let namespace = expect_namespace(di.namespace(
    compile_unit.as_scope(),
    "ns",
    false,
  ));
  let di_module = expect_di_module(di.module(
    namespace.as_scope(),
    "mod",
    "",
    "",
    "",
  ));
  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  let parameter_types: [DIType; 1] = [i32_type.as_type()];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &parameter_types[..],
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  let subprogram = expect_subprogram(di.subprogram(
    namespace.as_scope(),
    "work",
    "work_link",
    file,
    5u32,
    function_type,
    true,
    true,
    5u32,
    DebugFlags::none().with(DebugFlag::Prototyped),
    true,
  ));
  let block = expect_lexical_block(di.lexical_block(
    subprogram.as_scope(),
    file,
    8u32,
    3u32,
  ));
  let block_scope = expect_scope(block.scope());
  assert(block_scope.is_same(subprogram.as_scope()));
  assert(expect_file(block.file()).is_same(file));
  assert_eq!(block.line().unwrap(), 8u32);
  assert_eq!(block.column().unwrap(), 3u32);

  let block_file = expect_lexical_block_file(di.lexical_block_file(
    block.as_scope(),
    other_file,
    7u32,
  ));
  let block_file_scope = expect_scope(block_file.scope());
  assert(block_file_scope.is_same(block.as_scope()));
  assert(expect_file(block_file.file()).is_same(other_file));
  assert_eq!(block_file.discriminator().unwrap(), 7u32);

  let empty_ops: [u64; 0] = [];
  let empty_expression = expect_expression(di.expression(&empty_ops[..]));
  assert(empty_expression.is_empty().unwrap());
  assert_eq!(empty_expression.elements().unwrap().len(), 0usize);
  let constant_expression = expect_expression(di.constant_value_expression(42u64));
  assert(!constant_expression.is_empty().unwrap());
  let constant_elements = constant_expression.elements().unwrap();
  assert(constant_elements.len() >= 2usize);
  assert(constant_elements[0].as_str() == "DW_OP_constu");

  let auto_variable = expect_value(di.auto_variable(
    block.as_scope(),
    "local",
    file,
    9u32,
    i32_type.as_type(),
    true,
    DebugFlags::none().with(DebugFlag::Artificial),
    32u32,
  ));
  assert_eq!(expect_string(auto_variable.name()).as_str(), "local");
  assert(expect_value(auto_variable.scope()).is_same(block.as_scope()));
  assert(expect_some(auto_variable.file()).is_same(file));
  assert_eq!(auto_variable.line().unwrap(), 9u32);
  assert(expect_type_query(auto_variable.ty()).is_same(i32_type.as_type()));
  assert(auto_variable.arg_index().unwrap().is_none());
  assert(auto_variable.flags().unwrap().contains(DebugFlag::Artificial));
  assert_eq!(auto_variable.align_in_bits().unwrap(), 32u32);

  let parameter_variable = expect_value(di.parameter_variable(
    subprogram.as_scope(),
    "arg",
    1u32,
    file,
    5u32,
    i32_type.as_type(),
    true,
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  assert_eq!(expect_string(parameter_variable.name()).as_str(), "arg");
  assert(expect_value(parameter_variable.scope()).is_same(subprogram.as_scope()));
  assert_eq!(parameter_variable.line().unwrap(), 5u32);
  assert(expect_type_query(parameter_variable.ty()).is_same(i32_type.as_type()));
  assert_eq!(parameter_variable.arg_index().unwrap().unwrap(), 1u32);
  assert_invalid(
    expect_error(di.parameter_variable(
      block.as_scope(),
      "bad_scope",
      1u32,
      file,
      5u32,
      i32_type.as_type(),
      true,
      DebugFlags::none(),
    )),
    "parameter variable requires a subprogram scope",
  );
  assert_invalid(
    expect_error(di.parameter_variable(
      subprogram.as_scope(),
      "bad_arg",
      0u32,
      file,
      5u32,
      i32_type.as_type(),
      true,
      DebugFlags::none(),
    )),
    "parameter argument number must be at least 1",
  );

  let label = expect_label(di.label(
    block.as_scope(),
    "loop_label",
    file,
    10u32,
    true,
  ));
  assert_eq!(expect_string(label.name()).as_str(), "loop_label");
  assert(expect_scope(label.scope()).is_same(block.as_scope()));
  assert(expect_some(label.file()).is_same(file));
  assert_eq!(label.line().unwrap(), 10u32);

  let global_expression = expect_global_expression(di.global_variable_expression(
    namespace.as_scope(),
    "global_value",
    "global_link",
    file,
    20u32,
    i32_type.as_type(),
    true,
    empty_expression,
    Option::None,
    64u32,
  ));
  let global_variable = global_expression.variable().unwrap();
  assert_eq!(expect_string(global_variable.name()).as_str(), "global_value");
  assert_eq!(
    expect_string(global_variable.linkage_name()).as_str(),
    "global_link",
  );
  assert(expect_some(global_variable.scope()).is_same(namespace.as_scope()));
  assert(expect_some(global_variable.file()).is_same(file));
  assert(expect_type_query(global_variable.ty()).is_same(i32_type.as_type()));
  assert_eq!(global_variable.line().unwrap(), 20u32);
  assert(global_variable.is_local_to_unit().unwrap());
  assert(global_variable.is_definition().unwrap());
  assert_eq!(global_variable.align_in_bits().unwrap(), 64u32);
  assert(global_expression.expression().unwrap().is_same(empty_expression));

  let no_imports: [DIImportedEntity; 0] = [];
  let imported_namespace = expect_imported(di.imported_module_from_namespace(
    subprogram.as_scope(),
    namespace,
    file,
    30u32,
  ));
  assert(expect_scope(imported_namespace.scope()).is_same(subprogram.as_scope()));
  assert(expect_metadata(imported_namespace.entity()).is_same(
    expect_metadata(namespace.as_metadata()),
  ));
  assert(expect_some(imported_namespace.file()).is_same(file));
  assert_eq!(imported_namespace.line().unwrap(), 30u32);
  assert_eq!(
    expect_string(imported_namespace.tag_name()).as_str(),
    "DW_TAG_imported_module",
  );

  let imported_module = expect_imported(di.imported_module_from_module(
    subprogram.as_scope(),
    di_module,
    file,
    31u32,
    &no_imports[..],
  ));
  assert(expect_scope(imported_module.scope()).is_same(subprogram.as_scope()));
  assert(expect_metadata(imported_module.entity()).is_same(
    expect_metadata(di_module.as_metadata()),
  ));
  assert_eq!(imported_module.line().unwrap(), 31u32);

  let imported_alias = expect_imported(di.imported_module_from_alias(
    subprogram.as_scope(),
    imported_module,
    file,
    32u32,
    &no_imports[..],
  ));
  assert(expect_metadata(imported_alias.entity()).is_same(
    expect_metadata(imported_module.as_metadata()),
  ));

  let declaration_metadata = expect_metadata(subprogram.as_metadata());
  let imported_declaration = expect_imported(di.imported_declaration(
    subprogram.as_scope(),
    declaration_metadata,
    file,
    33u32,
    "decl_alias",
    &no_imports[..],
  ));
  let declaration_name = expect_some(imported_declaration.name());
  assert_eq!(declaration_name.as_str(), "decl_alias");
  assert(expect_metadata(imported_declaration.entity()).is_same(declaration_metadata));
  assert_eq!(
    expect_string(imported_declaration.tag_name()).as_str(),
    "DW_TAG_imported_declaration",
  );
  assert_invalid(
    expect_error(di.imported_declaration(
      subprogram.as_scope(),
      expect_metadata(file.as_metadata()),
      file,
      34u32,
      "bad",
      &no_imports[..],
    )),
    "imported declaration metadata must be a function, type, or variable",
  );

  let location = expect_location(di.debug_location(
    40u32,
    2u32,
    block.as_scope(),
    Option::None,
  ));
  assert_eq!(location.line().unwrap(), 40u32);
  assert_eq!(location.column().unwrap(), 2u32);
  assert(expect_scope(location.scope()).is_same(block.as_scope()));
  assert(location.inlined_at().unwrap().is_none());
  let inlined = expect_location(di.debug_location(
    41u32,
    4u32,
    block.as_scope(),
    Option::Some(location),
  ));
  assert_eq!(inlined.line().unwrap(), 41u32);
  assert_eq!(inlined.column().unwrap(), 4u32);
  assert(expect_some(inlined.inlined_at()).is_same(location));
  assert_invalid(
    expect_error(di.debug_location(
      1u32,
      1u32,
      compile_unit.as_scope(),
      Option::None,
    )),
    "scope metadata must be a local debug scope",
  );
  assert_invalid(
    expect_error(di.lexical_block(
      compile_unit.as_scope(),
      file,
      1u32,
      1u32,
    )),
    "scope metadata must be a local debug scope",
  );
  assert_invalid(
    expect_error(di.auto_variable(
      compile_unit.as_scope(),
      "bad",
      file,
      1u32,
      i32_type.as_type(),
      false,
      DebugFlags::none(),
      0u32,
    )),
    "scope metadata must be a local debug scope",
  );

  expect_ok(di.finalize_subprogram(subprogram));
  expect_ok(di.finalize_subprogram(subprogram));
  assert_invalid(
    expect_error(di.auto_variable(
      block.as_scope(),
      "late",
      file,
      50u32,
      i32_type.as_type(),
      false,
      DebugFlags::none(),
      0u32,
    )),
    "subprogram is already finalized",
  );
  assert_invalid(
    expect_error(di.auto_variable(
      subprogram.as_scope(),
      "late_param_scope",
      file,
      50u32,
      i32_type.as_type(),
      false,
      DebugFlags::none(),
      0u32,
    )),
    "subprogram is already finalized",
  );
  expect_ok(di.finalize());
}

@test
func debug_builder_attaches_subprogram_and_records() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-records"));
  let function = debug_function(&module, &context, "sum");
  let entry = expect_block(function.append_basic_block("entry"));
  let second = expect_block(function.append_basic_block("second"));
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("records.c", "/src"));
  let compile_unit = expect_compile_unit(di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "-g",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    true,
    false,
    "",
    "",
  ));
  let llvm_i32 = expect_type(context.int32_type());
  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  let parameter_types: [DIType; 1] = [i32_type.as_type()];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &parameter_types[..],
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  let subprogram = expect_subprogram(di.subprogram(
    compile_unit.as_scope(),
    "sum",
    "sum_link",
    file,
    1u32,
    function_type,
    true,
    true,
    1u32,
    DebugFlags::none().with(DebugFlag::Prototyped),
    false,
  ));
  expect_ok(function.set_subprogram(subprogram));
  let attached = expect_some(function.subprogram());
  assert(attached.is_same(subprogram));

  let block = expect_lexical_block(di.lexical_block(
    subprogram.as_scope(),
    file,
    3u32,
    1u32,
  ));
  let parameter_variable = expect_value(di.parameter_variable(
    subprogram.as_scope(),
    "value",
    1u32,
    file,
    1u32,
    i32_type.as_type(),
    true,
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  let local_variable = expect_value(di.auto_variable(
    block.as_scope(),
    "acc",
    file,
    4u32,
    i32_type.as_type(),
    true,
    DebugFlags::none(),
    32u32,
  ));
  let empty_ops: [u64; 0] = [];
  let expression = expect_expression(di.expression(&empty_ops[..]));
  let location = expect_location(di.debug_location(
    4u32,
    5u32,
    block.as_scope(),
    Option::None,
  ));
  let replacement_location = expect_location(di.debug_location(
    5u32,
    6u32,
    block.as_scope(),
    Option::None,
  ));

  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  assert(builder.current_debug_location().unwrap().is_none());
  expect_ok(builder.set_debug_location(location));
  assert(expect_some(builder.current_debug_location()).is_same(location));

  let storage = expect_value(builder.build_alloca(llvm_i32, "acc"));
  let one = expect_value(builder.int_constant(llvm_i32, 1i64));
  let parameter_value = expect_value(expect_value(function.param(0usize)).as_int_value());
  let sum = expect_value(builder.build_add(parameter_value, one, "sum"));
  let sum_value = expect_value(sum.to_value());
  let sum_instruction = expect_value(sum_value.to_instruction_value());
  let sum_location = expect_some(sum_instruction.debug_location());
  assert(sum_location.is_same(location));

  expect_ok(sum_instruction.set_debug_location(replacement_location));
  assert(expect_some(sum_instruction.debug_location()).is_same(replacement_location));
  expect_ok(builder.clear_debug_location());
  assert(builder.current_debug_location().unwrap().is_none());
  let ret = expect_value(builder.build_ret(sum));
  assert(ret.debug_location().unwrap().is_none());

  let storage_value = expect_value(storage.to_value());
  expect_ok(di.insert_declare_before(
    storage_value,
    local_variable,
    expression,
    replacement_location,
    sum_instruction,
  ));
  expect_ok(di.insert_declare_at_end(
    storage_value,
    local_variable,
    expression,
    replacement_location,
    entry,
  ));
  expect_ok(di.insert_dbg_value_before(
    sum_value,
    local_variable,
    expression,
    replacement_location,
    ret,
  ));
  expect_ok(di.insert_dbg_value_at_end(
    sum_value,
    local_variable,
    expression,
    replacement_location,
    entry,
  ));
  let label = expect_label(di.label(
    block.as_scope(),
    "sum_label",
    file,
    6u32,
    true,
  ));
  expect_ok(di.insert_label_before(label, location, ret));
  expect_ok(di.insert_label_at_end(label, location, entry));

  expect_ok(builder.position_at_end(second));
  let zero = expect_value(builder.int_constant(llvm_i32, 0i64));
  let second_ret = expect_value(builder.build_ret(zero));
  assert(second_ret.debug_location().unwrap().is_none());
  expect_ok(di.insert_label_at_end(label, location, second));
  expect_ok(di.finalize());
  drop(builder);

  module.verify().unwrap();
  let printed = expect_string(module.print_to_string());
  assert(printed.as_str().contains("!DICompileUnit"));
  assert(printed.as_str().contains("!DISubprogram"));
  assert(printed.as_str().contains("!DILexicalBlock"));
  assert(printed.as_str().contains("!DILocalVariable"));
  assert(printed.as_str().contains("!DILocation"));
  assert(printed.as_str().contains("llvm.dbg.cu"));
  assert(printed.as_str().contains("dbg_"));
}

@test
func debug_builder_finalize_subprogram_and_missing_compile_unit() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-lifecycle"));
  let _function = debug_function(&module, &context, "f");
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("lifecycle.c", "/src"));
  assert_invalid(
    expect_error(di.namespace(file.as_scope(), "n", false)),
    "debug builder requires a compile unit",
  );
  assert_invalid(
    expect_error(di.debug_location(1u32, 1u32, file.as_scope(), Option::None)),
    "debug builder requires a compile unit",
  );
  let compile_unit = expect_compile_unit(di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    true,
    false,
    "",
    "",
  ));
  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  let no_parameters: [DIType; 0] = [];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &no_parameters[..],
    DebugFlags::none(),
  ));
  let subprogram = expect_subprogram(di.subprogram(
    compile_unit.as_scope(),
    "f",
    "f_link",
    file,
    2u32,
    function_type,
    true,
    true,
    2u32,
    DebugFlags::none(),
    false,
  ));
  expect_ok(di.finalize_subprogram(subprogram));
  assert_invalid(
    expect_error(di.auto_variable(
      subprogram.as_scope(),
      "late",
      file,
      3u32,
      i32_type.as_type(),
      false,
      DebugFlags::none(),
      0u32,
    )),
    "subprogram is already finalized",
  );
  assert_invalid(
    expect_error(di.label(
      subprogram.as_scope(),
      "late_label",
      file,
      3u32,
      false,
    )),
    "subprogram is already finalized",
  );
  expect_ok(di.finalize());
  expect_ok(di.finalize());

  let no_cu_module = expect_module(Module::new(&context, "debug-no-cu"));
  let mut allow_di = expect_di_builder(DIBuilder::new(&no_cu_module));
  let no_cu_file = expect_file(allow_di.file("no_cu.c", "/src"));
  assert_invalid(
    expect_error(allow_di.namespace(no_cu_file.as_scope(), "n", false)),
    "debug builder requires a compile unit",
  );
  expect_ok(allow_di.finalize());

  let strict_module = expect_module(Module::new(&context, "debug-strict-no-cu"));
  let mut strict_di = expect_di_builder(DIBuilder::new_disallow_unresolved(
    &strict_module,
  ));
  let strict_file = expect_file(strict_di.file("strict.c", "/src"));
  assert_invalid(
    expect_error(strict_di.namespace(strict_file.as_scope(), "n", false)),
    "debug builder requires a compile unit",
  );
  expect_ok(strict_di.finalize());
}

@test
func debug_builder_rejects_invalid_kinds_and_foreign_handles() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-errors"));
  let function = debug_function(&module, &context, "errors");
  let _entry = expect_block(function.append_basic_block("entry"));
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("errors.c", "/src"));
  let compile_unit = expect_compile_unit(di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    true,
    false,
    "",
    "",
  ));
  assert_invalid(
    expect_error(DIFile::from_metadata(expect_metadata(compile_unit.as_metadata()))),
    "metadata is not a DIFile",
  );
  assert_invalid(
    expect_error(DISubprogram::from_metadata(expect_metadata(file.as_metadata()))),
    "metadata is not a DISubprogram",
  );
  assert_invalid(
    expect_error(DIExpression::from_metadata(expect_metadata(file.as_metadata()))),
    "metadata is not a DIExpression",
  );
  assert_invalid(
    expect_error(DIType::from_metadata(expect_metadata(file.as_metadata()))),
    "metadata is not a debug type",
  );
  assert_invalid(
    expect_error(DIImportedEntity::from_metadata(expect_metadata(file.as_metadata()))),
    "metadata is not a DIImportedEntity",
  );
  assert_invalid(
    expect_error(DILocation::from_metadata(expect_metadata(file.as_metadata()))),
    "metadata is not a DILocation",
  );
  assert_invalid(
    expect_error(di.basic_type(
      "bad",
      32u64,
      TypeEncoding::Unknown(99u32),
      DebugFlags::none(),
    )),
    "type encoding code is not supported",
  );

  let other_context = expect_context(Context::new());
  let other_module = expect_module(Module::new(&other_context, "debug-other"));
  let mut other_di = expect_di_builder(DIBuilder::new(&other_module));
  let other_file = expect_file(other_di.file("other.c", "/src"));
  assert_wrong_owner(
    expect_error(di.compile_unit(
      DWARFSourceLanguage::C,
      other_file,
      "sllvm",
      false,
      "",
      0u32,
      "",
      DWARFEmissionKind::Full,
      0u32,
      true,
      false,
      "",
      "",
    )),
    "debug metadata belongs to a different LLVM context",
  );
  expect_ok(other_di.finalize());

  let same_context_module = expect_module(Module::new(&context, "debug-same-context"));
  let mut same_context_di = expect_di_builder(DIBuilder::new(&same_context_module));
  let same_context_file = expect_file(same_context_di.file("same.c", "/src"));
  assert_wrong_owner(
    expect_error(di.compile_unit(
      DWARFSourceLanguage::C,
      same_context_file,
      "sllvm",
      false,
      "",
      0u32,
      "",
      DWARFEmissionKind::Full,
      0u32,
      true,
      false,
      "",
      "",
    )),
    "debug metadata belongs to a different LLVM module",
  );
  expect_ok(same_context_di.finalize());

  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  let no_parameters: [DIType; 0] = [];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &no_parameters[..],
    DebugFlags::none(),
  ));
  let subprogram = expect_subprogram(di.subprogram(
    compile_unit.as_scope(),
    "errors",
    "errors_link",
    file,
    1u32,
    function_type,
    true,
    true,
    1u32,
    DebugFlags::none(),
    false,
  ));
  let location = expect_location(di.debug_location(
    1u32,
    1u32,
    subprogram.as_scope(),
    Option::None,
  ));

  let mut other_context_module = expect_module(Module::new(&other_context, "foreign-fn"));
  let foreign_function = debug_function(&other_context_module, &other_context, "foreign");
  assert_wrong_owner(
    expect_error(foreign_function.set_subprogram(subprogram)),
    "debug metadata belongs to a different LLVM context",
  );
  let mut same_context_function_module = expect_module(Module::new(
    &context,
    "foreign-same-context-fn",
  ));
  let same_context_function = debug_function(
    &same_context_function_module,
    &context,
    "foreign_same",
  );
  assert_wrong_owner(
    expect_error(same_context_function.set_subprogram(subprogram)),
    "debug metadata belongs to a different LLVM module",
  );

  assert_invalid(
    expect_error(di.parameter_variable(
      compile_unit.as_scope(),
      "bad",
      1u32,
      file,
      1u32,
      i32_type.as_type(),
      false,
      DebugFlags::none(),
    )),
    "parameter variable requires a subprogram scope",
  );
  expect_ok(di.finalize());
  drop(foreign_function);
  drop(other_context_module);
}

@test
func debug_builder_rejects_stale_handles() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-stale"));
  let function = debug_function(&module, &context, "stale");
  let kept = expect_block(function.append_basic_block("kept"));
  let doomed = expect_block(function.append_basic_block("doomed"));
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("stale.c", "/src"));
  let compile_unit = expect_compile_unit(di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    true,
    false,
    "",
    "",
  ));
  let llvm_i32 = expect_type(context.int32_type());
  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  let no_parameters: [DIType; 0] = [];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &no_parameters[..],
    DebugFlags::none(),
  ));
  let subprogram = expect_subprogram(di.subprogram(
    compile_unit.as_scope(),
    "stale",
    "stale_link",
    file,
    1u32,
    function_type,
    true,
    true,
    1u32,
    DebugFlags::none(),
    false,
  ));
  let variable = expect_value(di.auto_variable(
    subprogram.as_scope(),
    "stale_var",
    file,
    2u32,
    i32_type.as_type(),
    false,
    DebugFlags::none(),
    0u32,
  ));
  let empty_ops: [u64; 0] = [];
  let expression = expect_expression(di.expression(&empty_ops[..]));
  let location = expect_location(di.debug_location(
    2u32,
    1u32,
    subprogram.as_scope(),
    Option::None,
  ));
  let label = expect_label(di.label(
    subprogram.as_scope(),
    "stale_label",
    file,
    2u32,
    false,
  ));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok_named(builder.position_at_end(kept), "position kept");
  let zero = expect_value_named(builder.int_constant(llvm_i32, 0i64), "zero");
  let kept_ret = expect_value_named(builder.build_ret(zero), "kept ret");
  expect_ok_named(builder.position_at_end(doomed), "position doomed");
  let one = expect_value_named(builder.int_constant(llvm_i32, 1i64), "one");
  let parameter_value = expect_value_named(
    expect_value(function.param(0usize)).as_int_value(),
    "parameter int",
  );
  let doomed_storage = expect_value_named(builder.build_alloca(llvm_i32, "doomed_storage"), "alloca");
  let doomed_storage_value = expect_value_named(doomed_storage.to_value(), "alloca value");
  let doomed_sum = expect_value_named(builder.build_add(parameter_value, one, "doomed_sum"), "add");
  let doomed_value = expect_value_named(doomed_sum.to_value(), "sum value");
  let doomed_instruction = expect_value_named(doomed_value.to_instruction_value(), "sum instruction");
  let doomed_ret = expect_value_named(builder.build_ret(doomed_sum), "doomed ret");
  drop(builder);
  expect_ok_named(di.insert_declare_at_end(
    doomed_storage_value,
    variable,
    expression,
    location,
    doomed,
  ), "declare");
  expect_ok_named(function.delete_basic_block(doomed), "delete doomed");
  assert_invalid(
    expect_error(doomed_instruction.debug_location()),
    "instruction is no longer valid",
  );
  assert_invalid(
    expect_error(doomed_instruction.set_debug_location(location)),
    "instruction is no longer valid",
  );
  assert_invalid(
    expect_error(doomed_instruction.clear_debug_location()),
    "instruction is no longer valid",
  );
  assert_invalid(
    expect_error(di.insert_label_at_end(label, location, doomed)),
    "basic block is no longer valid",
  );
  assert_invalid(
    expect_error(di.insert_label_before(label, location, doomed_instruction)),
    "instruction is no longer valid",
  );
  let live_kept = match function.entry_block() {
    Option::Some(value) => value,
    Option::None => panic("kept block must still exist"),
  };
  expect_ok_named(di.insert_label_at_end(label, location, live_kept), "label kept");
  expect_ok_named(di.finalize(), "finalize stale");
  drop(kept_ret);
}

@test
func debug_enums_codes_names_and_flags() {
  assert_eq!(DWARFSourceLanguage::C.code(), 1u32);
  assert_eq!(DWARFSourceLanguage::C.name(), "C");
  assert_eq!(DWARFSourceLanguage::Unknown(1234u32).code(), 1234u32);
  assert_eq!(DWARFSourceLanguage::Unknown(1234u32).name(), "Unknown");
  assert(DWARFSourceLanguage::C == DWARFSourceLanguage::C);
  assert(DWARFSourceLanguage::C != DWARFSourceLanguage::C99);
  assert_eq!(DWARFEmissionKind::None.code(), 0u32);
  assert_eq!(DWARFEmissionKind::Full.code(), 1u32);
  assert_eq!(DWARFEmissionKind::LineTablesOnly.code(), 2u32);
  assert_eq!(DWARFEmissionKind::Full.name(), "Full");
  assert_eq!(ChecksumKind::MD5.code(), 0u32);
  assert_eq!(ChecksumKind::SHA1.code(), 1u32);
  assert_eq!(ChecksumKind::SHA256.code(), 2u32);
  assert_eq!(ChecksumKind::Unknown(5u32).name(), "Unknown");
  assert_eq!(TypeEncoding::Signed.code(), 5u32);
  assert_eq!(TypeEncoding::ASCII.code(), 18u32);
  assert_eq!(TypeEncoding::Unknown(77u32).code(), 77u32);

  let flags = DebugFlags::none();
  assert(flags.is_empty());
  let public_flags = flags.with(DebugFlag::Public);
  assert_eq!(public_flags.bits(), 3u32);
  assert(public_flags.contains(DebugFlag::Public));
  assert(!public_flags.contains(DebugFlag::Private));
  let private_flags = public_flags.with(DebugFlag::Private);
  assert_eq!(private_flags.bits(), 1u32);
  assert(private_flags.contains(DebugFlag::Private));
  assert(!private_flags.contains(DebugFlag::Public));
  let inheritance = private_flags
    .with(DebugFlag::SingleInheritance)
    .with(DebugFlag::VirtualInheritance);
  assert_eq!(inheritance.bits() & 0x00030000u32, 0x00030000u32);
  assert(inheritance.contains(DebugFlag::VirtualInheritance));
  assert(!inheritance.contains(DebugFlag::SingleInheritance));
  let without_public = private_flags.without(DebugFlag::Private);
  assert_eq!(without_public.bits(), 0u32);
  assert_eq!(DebugFlags::from_bits(1u32 | 0x2000u32).unwrap().bits(), 0x2001u32);
  assert_invalid(
    expect_error(DebugFlags::from_bits(0x00200000u32)),
    "debug flags contain unsupported bits",
  );
  assert_invalid(
    expect_error(DebugFlags::from_bits(0x80000000u32)),
    "debug flags contain unsupported bits",
  );
  assert_eq!(DebugFlag::Public.code(), 3u32);
  assert_eq!(DebugFlag::Public.name(), "Public");
  assert_eq!(DebugFlag::Public.ir_name(), "DIFlagPublic");
}
