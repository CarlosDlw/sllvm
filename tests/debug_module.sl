// Integration tests for module debug state and end-to-end debug metadata:
// struct types, member types, debug global variable, subprogram with
// parameters/locals/locations, and member access. Exercises only the public
// sllvm API.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::DebugFlag;
use sllvm::DebugFlags;
use sllvm::DIBuilder;
use sllvm::DIBasicType;
use sllvm::DICompileUnit;
use sllvm::DICompositeType;
use sllvm::DIDerivedType;
use sllvm::DIFile;
use sllvm::DIGlobalVariableExpression;
use sllvm::DIExpression;
use sllvm::DILocation;
use sllvm::DISubprogram;
use sllvm::DISubroutineType;
use sllvm::DIType;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::IntValue;
use sllvm::Module;
use sllvm::Parameter;
use sllvm::PointerValue;
use sllvm::Type;
use sllvm::TypeEncoding;
use sllvm::DEBUG_METADATA_VERSION;
use sllvm::debug_metadata_version;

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
    Result::Err(_) => panic("type creation must succeed"),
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

func expect_parameter<'m, 'ctx>(
  result: Result<Parameter<'m, 'ctx>, Error>,
) -> Parameter<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter read must succeed"),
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
  expect_value(result)
}

func expect_file<'ctx>(result: Result<DIFile<'ctx>, Error>) -> DIFile<'ctx> {
  expect_value(result)
}

func expect_compile_unit<'ctx>(
  result: Result<DICompileUnit<'ctx>, Error>,
) -> DICompileUnit<'ctx> {
  expect_value(result)
}

func expect_basic_type<'ctx>(
  result: Result<DIBasicType<'ctx>, Error>,
) -> DIBasicType<'ctx> {
  expect_value(result)
}

func expect_subroutine_type<'ctx>(
  result: Result<DISubroutineType<'ctx>, Error>,
) -> DISubroutineType<'ctx> {
  expect_value(result)
}

func expect_derived<'ctx>(
  result: Result<DIDerivedType<'ctx>, Error>,
) -> DIDerivedType<'ctx> {
  expect_value(result)
}

func expect_composite<'ctx>(
  result: Result<DICompositeType<'ctx>, Error>,
) -> DICompositeType<'ctx> {
  expect_value(result)
}

func expect_subprogram<'ctx>(
  result: Result<DISubprogram<'ctx>, Error>,
) -> DISubprogram<'ctx> {
  expect_value(result)
}

func expect_expression<'ctx>(
  result: Result<DIExpression<'ctx>, Error>,
) -> DIExpression<'ctx> {
  expect_value(result)
}

func expect_location<'ctx>(
  result: Result<DILocation<'ctx>, Error>,
) -> DILocation<'ctx> {
  expect_value(result)
}

func expect_global_expression<'ctx>(
  result: Result<DIGlobalVariableExpression<'ctx>, Error>,
) -> DIGlobalVariableExpression<'ctx> {
  expect_value(result)
}

func expect_pointer<'m, 'ctx>(
  result: Result<PointerValue<'m, 'ctx>, Error>,
) -> PointerValue<'m, 'ctx> {
  expect_value(result)
}

func expect_int<'m, 'ctx>(
  result: Result<IntValue<'m, 'ctx>, Error>,
) -> IntValue<'m, 'ctx> {
  expect_value(result)
}

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => match error.message() {
      Option::Some(message) => panic(message),
      Option::None => panic("operation must succeed"),
    },
  }
}

func expect_string(result: Result<String, Error>) -> String {
  expect_value(result)
}

func expect_ok(result: Result<(), Error>) {
  expect_value(result)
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

@test
func debug_module_versions_flags_and_stripping() {
  assert_eq!(DEBUG_METADATA_VERSION, 3u32);
  assert_eq!(debug_metadata_version(), DEBUG_METADATA_VERSION);

  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "debug-module-flags"));
  assert_eq!(module.debug_metadata_version().unwrap(), 0u32);
  assert(module.debug_info_version().unwrap().is_none());
  assert(module.dwarf_version().unwrap().is_none());
  assert_invalid(
    expect_error(module.set_debug_info_version(2u32)),
    "debug info version must match LLVM debug metadata version",
  );
  assert_invalid(
    expect_error(module.set_dwarf_version(0u32)),
    "DWARF version must be greater than zero",
  );
  expect_ok(module.set_debug_info_version(DEBUG_METADATA_VERSION));
  assert_eq!(
    module.debug_metadata_version().unwrap(),
    DEBUG_METADATA_VERSION,
  );
  assert_eq!(module.debug_info_version().unwrap().unwrap(), 3u32);
  expect_ok(module.set_debug_info_version(DEBUG_METADATA_VERSION));
  expect_ok(module.set_dwarf_version(5u32));
  assert_eq!(module.dwarf_version().unwrap().unwrap(), 5u32);
  expect_ok(module.set_dwarf_version(5u32));
  assert_invalid(
    expect_error(module.set_dwarf_version(4u32)),
    "module DWARF version is already set",
  );
  let flagged = expect_string(module.print_to_string());
  assert(flagged.as_str().contains("Debug Info Version"));
  assert(flagged.as_str().contains("Dwarf Version"));
  module.verify().unwrap();

  let mut no_debug = expect_module(Module::new(&context, "debug-module-empty"));
  assert_eq!(no_debug.strip_debug_info().unwrap(), false);

  let mut debug_module = expect_module(Module::new(&context, "debug-module-strip"));
  expect_ok(debug_module.set_debug_info_version(DEBUG_METADATA_VERSION));
  let mut di = expect_di_builder(DIBuilder::new(&debug_module));
  let file = expect_file(di.file("strip.c", "/src"));
  let _compile_unit = expect_compile_unit(di.compile_unit(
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
  expect_ok(di.finalize());
  drop(di);
  let before = expect_string(debug_module.print_to_string());
  assert(before.as_str().contains("!DICompileUnit"));
  assert_eq!(
    debug_module.debug_metadata_version().unwrap(),
    DEBUG_METADATA_VERSION,
  );
  assert(debug_module.strip_debug_info().unwrap());
  let after = expect_string(debug_module.print_to_string());
  assert(!after.as_str().contains("!DICompileUnit"));
  assert(!after.as_str().contains("llvm.dbg.cu"));
  assert_eq!(debug_module.strip_debug_info().unwrap(), false);
}

@test
func debug_module_end_to_end_struct_global_and_subprogram() {
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "debug-module-e2e"));
  expect_ok(module.set_debug_info_version(DEBUG_METADATA_VERSION));
  expect_ok(module.set_dwarf_version(5u32));
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("program.c", "/src"));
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
  let namespace = expect_value(di.namespace(compile_unit.as_scope(), "program", true));
  let llvm_i32 = expect_type(context.int32_type());
  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  let no_ops: [u64; 0] = [];
  let empty_expression = expect_expression(di.expression(&no_ops[..]));

  let temp_pair = expect_composite(di.replaceable_composite_type(
    19u32,
    "Pair",
    namespace.as_scope(),
    file,
    5u32,
    0u32,
    64u64,
    32u32,
    DebugFlags::none().with(DebugFlag::FwdDecl),
    "program.pair",
  ));
  let x_member = expect_derived(di.member_type(
    temp_pair.as_scope(),
    "x",
    file,
    6u32,
    32u64,
    32u32,
    0u64,
    DebugFlags::none().with(DebugFlag::Public),
    i32_type.as_type(),
  ));
  let y_member = expect_derived(di.member_type(
    temp_pair.as_scope(),
    "y",
    file,
    7u32,
    32u64,
    32u32,
    32u64,
    DebugFlags::none().with(DebugFlag::Public),
    i32_type.as_type(),
  ));
  let pair_members: [DIDerivedType; 2] = [x_member, y_member];
  let pair_type = expect_composite(di.struct_type(
    namespace.as_scope(),
    "Pair",
    file,
    5u32,
    64u64,
    32u32,
    DebugFlags::none(),
    Option::None,
    &pair_members[..],
    0u32,
    Option::None,
    "program.pair",
  ));
  expect_ok(di.replace_composite_type(temp_pair, pair_type));
  assert_eq!(pair_type.member_count().unwrap(), 2usize);
  assert_eq!(expect_string(pair_type.member_at(1usize).unwrap().name()).as_str(), "y");

  let global = match module.add_global("counter", llvm_i32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  };
  let global_expression = expect_global_expression(di.global_variable_expression(
    namespace.as_scope(),
    "counter",
    "counter",
    file,
    20u32,
    i32_type.as_type(),
    true,
    empty_expression,
    Option::None,
    32u32,
  ));
  let global_variable = global_expression.variable().unwrap();
  assert_eq!(expect_string(global_variable.name()).as_str(), "counter");
  assert_eq!(expect_string(global_variable.linkage_name()).as_str(), "counter");
  assert(expect_some(global_variable.scope()).is_same(namespace.as_scope()));
  assert(expect_some(global_variable.file()).is_same(file));
  assert(global_variable.line().unwrap() == 20u32);
  assert(global_variable.is_definition().unwrap());
  assert(global_variable.ty().unwrap().is_same(i32_type.as_type()));
  let global_metadata = expect_value(global_expression.as_metadata());
  expect_ok(global.set_metadata("dbg", global_metadata));
  assert(expect_some(global.metadata("dbg")).is_same(global_metadata));

  let params: [Type; 1] = [llvm_i32];
  let llvm_function_type = expect_type(
    context.function_type(llvm_i32, &params[..], false),
  );
  let function = expect_function(module.add_function("compute", llvm_function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let parameter_types: [DIType; 1] = [i32_type.as_type()];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &parameter_types[..],
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  let subprogram = expect_subprogram(di.subprogram(
    namespace.as_scope(),
    "compute",
    "compute_link",
    file,
    10u32,
    function_type,
    true,
    true,
    10u32,
    DebugFlags::none().with(DebugFlag::Prototyped),
    false,
  ));
  expect_ok(function.set_subprogram(subprogram));
  assert(expect_some(function.subprogram()).is_same(subprogram));
  assert(expect_some(subprogram.scope()).is_same(namespace.as_scope()));
  assert_eq!(subprogram.line().unwrap(), 10u32);

  let parameter_variable = expect_value(di.parameter_variable(
    subprogram.as_scope(),
    "arg",
    1u32,
    file,
    10u32,
    i32_type.as_type(),
    true,
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  assert_eq!(expect_string(parameter_variable.name()).as_str(), "arg");
  assert(parameter_variable.ty().unwrap().is_same(i32_type.as_type()));

  let block = match di.lexical_block(subprogram.as_scope(), file, 12u32, 1u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("lexical block creation must succeed"),
  };
  assert(block.scope().unwrap().is_same(subprogram.as_scope()));
  let pair_local = expect_value(di.auto_variable(
    block.as_scope(),
    "pair",
    file,
    12u32,
    pair_type.as_type(),
    true,
    DebugFlags::none(),
    64u32,
  ));
  assert_eq!(expect_string(pair_local.name()).as_str(), "pair");
  assert(pair_local.scope().unwrap().is_same(block.as_scope()));
  assert(pair_local.ty().unwrap().is_same(pair_type.as_type()));
  let location = expect_location(di.debug_location(
    12u32,
    3u32,
    block.as_scope(),
    Option::None,
  ));
  assert_eq!(location.line().unwrap(), 12u32);
  assert_eq!(location.column().unwrap(), 3u32);
  assert(location.scope().unwrap().is_same(block.as_scope()));
  assert(location.inlined_at().unwrap().is_none());

  let llvm_pair_fields: [Type; 2] = [llvm_i32, llvm_i32];
  let llvm_pair = expect_type(context.struct_type(&llvm_pair_fields[..], false));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  expect_ok(builder.set_debug_location(location));
  let pair_pointer = expect_pointer(builder.build_alloca(llvm_pair, "pair"));
  let pair_value = expect_value(pair_pointer.to_value());
  let y_pointer = expect_pointer(builder.build_struct_gep(
    llvm_pair,
    pair_pointer,
    1u32,
    "y_ptr",
  ));
  let y_load = expect_value(builder.build_load(llvm_i32, y_pointer, "y_value"));
  let y_int = expect_int(y_load.as_int_value());
  let arg_int = expect_int(expect_parameter(function.param(0usize)).as_int_value());
  let sum = expect_int(builder.build_add(arg_int, y_int, "sum"));
  let ret = expect_value(builder.build_ret(sum));
  assert(expect_some(ret.debug_location()).is_same(location));
  expect_ok(di.insert_declare_at_end(
    pair_value,
    pair_local,
    empty_expression,
    location,
    entry,
  ));

  expect_ok(di.finalize());
  drop(builder);
  module.verify().unwrap();
  let printed = expect_string(module.print_to_string());
  assert(printed.as_str().contains("!DICompositeType"));
  assert(printed.as_str().contains("name: \"Pair\""));
  assert(printed.as_str().contains("!DIDerivedType"));
  assert(printed.as_str().contains("name: \"x\""));
  assert(printed.as_str().contains("name: \"y\""));
  assert(printed.as_str().contains("!DIGlobalVariableExpression"));
  assert(printed.as_str().contains("!DISubprogram"));
  assert(printed.as_str().contains("!DILocalVariable"));
  assert(printed.as_str().contains("!DILocation"));
  assert(printed.as_str().contains("llvm.dbg.cu"));
  assert(printed.as_str().contains("llvm.module.flags"));
  assert(printed.as_str().contains("Debug Info Version"));
  assert(printed.as_str().contains("Dwarf Version"));
  assert(printed.as_str().contains("@counter"));
  assert(printed.as_str().contains("!dbg"));
  assert_eq!(
    module.debug_metadata_version().unwrap(),
    DEBUG_METADATA_VERSION,
  );
  assert_eq!(module.debug_info_version().unwrap().unwrap(), 3u32);
  assert_eq!(module.dwarf_version().unwrap().unwrap(), 5u32);
}
