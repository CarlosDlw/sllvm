// Integration tests for the complete debug type surface: derived, composite,
// string, subrange, enumerator, subrange type, type arrays, module debug
// state, validation, and replacement.

use sllvm::Context;
use sllvm::DebugFlag;
use sllvm::DebugFlags;
use sllvm::DIBuilder;
use sllvm::DIBasicType;
use sllvm::DICompileUnit;
use sllvm::DICompositeType;
use sllvm::DIDerivedType;
use sllvm::DIEnumerator;
use sllvm::DIFile;
use sllvm::DIStringType;
use sllvm::DISubrange;
use sllvm::DISubrangeType;
use sllvm::DISubroutineType;
use sllvm::DIType;
use sllvm::DITypeArray;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Module;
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

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => match error.message() {
      Option::Some(message) => panic(message),
      Option::None => panic("operation must succeed"),
    },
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

func expect_subrange<'ctx>(
  result: Result<DISubrange<'ctx>, Error>,
) -> DISubrange<'ctx> {
  expect_value(result)
}

func expect_enumerator<'ctx>(
  result: Result<DIEnumerator<'ctx>, Error>,
) -> DIEnumerator<'ctx> {
  expect_value(result)
}

func expect_subrange_type<'ctx>(
  result: Result<DISubrangeType<'ctx>, Error>,
) -> DISubrangeType<'ctx> {
  expect_value(result)
}

func expect_type_array<'ctx>(
  result: Result<DITypeArray<'ctx>, Error>,
) -> DITypeArray<'ctx> {
  expect_value(result)
}

func expect_type<'ctx>(result: Result<DIType<'ctx>, Error>) -> DIType<'ctx> {
  expect_value(result)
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

func assert_wrong_owner(error: Error, expected: *str) {
  assert(error.kind() == ErrorKind::WrongOwner);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func debug_types_build_derived_composite_and_subrange_types() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-types"));
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("types.c", "/src"));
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
  let namespace = expect_value(di.namespace(compile_unit.as_scope(), "types", false));

  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  assert_eq!(i32_type.tag().unwrap(), 36u32);
  assert(i32_type.file().unwrap().is_none());
  assert(i32_type.scope().unwrap().is_none());

  let pointer = expect_derived(di.pointer_type(
    i32_type.as_type(),
    64u64,
    64u32,
    0u32,
    "",
  ));
  assert_eq!(pointer.tag().unwrap(), 15u32);
  assert_eq!(pointer.size_in_bits().unwrap(), 64u64);
  assert_eq!(pointer.align_in_bits().unwrap(), 64u32);
  assert(expect_some(pointer.base_type()).is_same(i32_type.as_type()));
  assert(pointer.as_type().tag().unwrap() == 15u32);
  assert(pointer.as_type().as_derived_type().unwrap().unwrap().is_same(pointer));
  assert(pointer.as_type().as_basic_type().unwrap().is_none());

  let const_type = expect_derived(di.const_type(i32_type.as_type()));
  assert_eq!(const_type.tag().unwrap(), 0x26u32);
  let volatile_type = expect_derived(di.volatile_type(i32_type.as_type()));
  assert_eq!(volatile_type.tag().unwrap(), 0x35u32);
  let restrict_type = expect_derived(di.restrict_type(i32_type.as_type()));
  assert_eq!(restrict_type.tag().unwrap(), 0x37u32);
  let atomic_type = expect_derived(di.atomic_type(i32_type.as_type()));
  assert_eq!(atomic_type.tag().unwrap(), 0x47u32);
  assert_invalid(
    expect_error(di.qualified_type(1u32, i32_type.as_type())),
    "qualified type tag is not supported",
  );

  let reference = expect_derived(di.reference_type(i32_type.as_type()));
  assert_eq!(reference.tag().unwrap(), 0x10u32);
  let rvalue = expect_derived(di.rvalue_reference_type(i32_type.as_type()));
  assert_eq!(rvalue.tag().unwrap(), 0x42u32);

  let alias = expect_derived(di.typedef_type(
    "my_int",
    file,
    5u32,
    namespace.as_scope(),
    i32_type.as_type(),
    32u32,
  ));
  assert_eq!(alias.tag().unwrap(), 22u32);
  assert_eq!(expect_string(alias.name()).as_str(), "my_int");
  assert_eq!(alias.line().unwrap(), 5u32);
  assert(expect_some(alias.file()).is_same(file));
  assert(expect_some(alias.scope()).is_same(namespace.as_scope()));
  assert(expect_some(alias.base_type()).is_same(i32_type.as_type()));

  let unspecified = expect_basic_type(di.unspecified_type("unspecified"));
  assert_eq!(unspecified.tag().unwrap(), 0x3bu32);
  assert_eq!(expect_string(unspecified.name()).as_str(), "unspecified");

  let string_type = expect_basic_type(di.string_type(
    "wchar",
    32u64,
    TypeEncoding::UTF,
  ));
  assert_eq!(string_type.encoding().unwrap().code(), 16u32);
  assert_eq!(string_type.as_type().tag().unwrap(), 36u32);
  assert(string_type.as_type().as_string_type().unwrap().is_none());
  assert_invalid(
    expect_error(di.string_type("bad", 32u64, TypeEncoding::Signed)),
    "string type encoding must be UTF, UCS, or ASCII",
  );
  assert_invalid(
    expect_error(DIStringType::from_metadata(
      expect_value(i32_type.as_metadata()),
    )),
    "metadata is not a DIStringType",
  );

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
    "pair.uid",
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
  assert_eq!(x_member.tag().unwrap(), 13u32);
  assert_eq!(expect_string(x_member.name()).as_str(), "x");
  assert(expect_some(x_member.scope()).is_same(temp_pair.as_scope()));
  assert(expect_some(x_member.file()).is_same(file));
  assert_eq!(x_member.line().unwrap(), 6u32);
  assert_eq!(x_member.size_in_bits().unwrap(), 32u64);
  assert_eq!(x_member.offset_in_bits().unwrap(), 0u64);
  assert(x_member.flags().unwrap().contains(DebugFlag::Public));
  assert(expect_some(x_member.base_type()).is_same(i32_type.as_type()));
  assert(!x_member.is_bit_field().unwrap());
  assert(x_member.storage_offset_in_bits().unwrap().is_none());
  assert(x_member.class_type().unwrap().is_none());

  let flags_member = expect_derived(di.bit_field_member_type(
    temp_pair.as_scope(),
    "flags",
    file,
    7u32,
    3u64,
    32u64,
    32u64,
    DebugFlags::none().with(DebugFlag::BitField).with(DebugFlag::Private),
    i32_type.as_type(),
  ));
  assert(flags_member.is_bit_field().unwrap());
  assert(flags_member.flags().unwrap().contains(DebugFlag::Private));
  assert_eq!(flags_member.offset_in_bits().unwrap(), 32u64);
  assert_eq!(flags_member.size_in_bits().unwrap(), 3u64);
  assert_eq!(flags_member.storage_offset_in_bits().unwrap().unwrap(), 32u64);

  let pair_members: [DIDerivedType; 2] = [x_member, flags_member];
  let pair = expect_composite(di.struct_type(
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
    "pair.uid",
  ));
  assert_eq!(pair.tag().unwrap(), 19u32);
  assert_eq!(expect_string(pair.name()).as_str(), "Pair");
  assert(expect_some(pair.file()).is_same(file));
  assert(expect_some(pair.scope()).is_same(namespace.as_scope()));
  assert_eq!(pair.size_in_bits().unwrap(), 64u64);
  assert_eq!(pair.align_in_bits().unwrap(), 32u32);
  assert_eq!(pair.line().unwrap(), 5u32);
  assert(pair.base_type().unwrap().is_none());
  assert(pair.element_type().unwrap().is_none());
  assert_eq!(expect_some(pair.identifier()).as_str(), "pair.uid");
  assert_eq!(pair.runtime_lang().unwrap(), 0u32);
  assert_eq!(pair.member_count().unwrap(), 2usize);
  assert(pair.member_at(0usize).unwrap().is_same(x_member));
  assert(pair.member_at(1usize).unwrap().is_same(flags_member));
  assert(pair.members().unwrap().len() == 2usize);
  assert_eq!(pair.base_classes().unwrap().len(), 0usize);
  assert(pair.print_to_string().unwrap().as_str().contains("DW_TAG_structure_type"));
  assert_invalid(
    expect_error(pair.member_at(2usize)),
    "composite type member index 2 is out of bounds",
  );

  expect_ok(di.replace_composite_type(temp_pair, pair));
  assert(expect_some(x_member.scope()).is_same(pair.as_scope()));

  let temp_union = expect_composite(di.replaceable_composite_type(
    23u32,
    "Value",
    namespace.as_scope(),
    file,
    10u32,
    0u32,
    32u64,
    32u32,
    DebugFlags::none().with(DebugFlag::FwdDecl),
    "",
  ));
  let union_member = expect_derived(di.member_type(
    temp_union.as_scope(),
    "bits",
    file,
    11u32,
    32u64,
    32u32,
    0u64,
    DebugFlags::none(),
    i32_type.as_type(),
  ));
  let union_members: [DIDerivedType; 1] = [union_member];
  let union_type = expect_composite(di.union_type(
    namespace.as_scope(),
    "Value",
    file,
    10u32,
    32u64,
    32u32,
    DebugFlags::none(),
    &union_members[..],
    0u32,
    "",
  ));
  expect_ok(di.replace_composite_type(temp_union, union_type));
  assert_eq!(union_type.tag().unwrap(), 23u32);
  assert_eq!(union_type.member_count().unwrap(), 1usize);
  assert(union_type.member_at(0usize).unwrap().is_same(union_member));

  let empty_members: [DIDerivedType; 0] = [];
  let base = expect_composite(di.struct_type(
    namespace.as_scope(),
    "Base",
    file,
    12u32,
    32u64,
    32u32,
    DebugFlags::none(),
    Option::None,
    &empty_members[..],
    0u32,
    Option::None,
    "",
  ));
  let temp_class = expect_composite(di.replaceable_composite_type(
    2u32,
    "Derived",
    namespace.as_scope(),
    file,
    13u32,
    0u32,
    64u64,
    32u32,
    DebugFlags::none().with(DebugFlag::FwdDecl),
    "",
  ));
  let inheritance = expect_derived(di.inheritance(
    temp_class.as_type(),
    base.as_type(),
    0u64,
    0u32,
    DebugFlags::none().with(DebugFlag::SingleInheritance),
  ));
  assert_eq!(inheritance.tag().unwrap(), 28u32);
  assert(expect_some(inheritance.base_type()).is_same(base.as_type()));
  assert(expect_some(inheritance.scope()).is_same(temp_class.as_scope()));
  assert(inheritance.print_to_string().unwrap().as_str().contains("DW_TAG_inheritance"));
  let class_members: [DIDerivedType; 1] = [inheritance];
  let derived = expect_composite(di.class_type(
    namespace.as_scope(),
    "Derived",
    file,
    13u32,
    64u64,
    32u32,
    0u64,
    DebugFlags::none(),
    Option::Some(base.as_type()),
    &class_members[..],
    Option::None,
    Option::None,
    "",
  ));
  expect_ok(di.replace_composite_type(temp_class, derived));
  assert_eq!(derived.tag().unwrap(), 2u32);
  assert(derived.base_type().unwrap().unwrap().is_same(base.as_type()));
  let base_classes = derived.base_classes().unwrap();
  assert_eq!(base_classes.len(), 1usize);
  assert(base_classes[0].is_same(inheritance));

  let member_pointer = expect_derived(di.member_pointer_type(
    i32_type.as_type(),
    derived.as_type(),
    64u64,
    64u32,
    DebugFlags::none(),
  ));
  assert_eq!(member_pointer.tag().unwrap(), 31u32);
  assert(expect_some(member_pointer.base_type()).is_same(i32_type.as_type()));
  assert(member_pointer.class_type().unwrap().unwrap().is_same(derived));

  let dimension = expect_subrange(di.subrange(0i64, 4i64));
  assert_eq!(dimension.count().unwrap(), 4i64);
  assert_eq!(dimension.lower_bound().unwrap(), 0i64);
  assert(dimension.upper_bound().unwrap().is_none());
  assert(dimension.stride().unwrap().is_none());
  assert(dimension.print_to_string().unwrap().as_str().contains("DISubrange"));
  let dimensions: [DISubrange; 1] = [dimension];
  let array_type = expect_composite(di.array_type(
    128u64,
    32u32,
    i32_type.as_type(),
    &dimensions[..],
  ));
  assert_eq!(array_type.tag().unwrap(), 1u32);
  assert(expect_some(array_type.base_type()).is_same(i32_type.as_type()));
  assert(expect_some(array_type.element_type()).is_same(i32_type.as_type()));
  assert_eq!(array_type.size_in_bits().unwrap(), 128u64);
  let array_dimensions = array_type.array_dimensions().unwrap();
  assert_eq!(array_dimensions.len(), 1usize);
  assert(array_dimensions[0].is_same(dimension));
  assert_eq!(array_dimensions[0].count().unwrap(), 4i64);

  let vector_type = expect_composite(di.vector_type(
    128u64,
    32u32,
    i32_type.as_type(),
    &dimensions[..],
  ));
  assert_eq!(vector_type.tag().unwrap(), 1u32);
  assert(vector_type.flags().unwrap().contains(DebugFlag::Vector));
  assert_eq!(vector_type.array_dimensions().unwrap().len(), 1usize);

  let zero = expect_enumerator(di.enumerator("ZERO", 0i64, false));
  let negative = expect_enumerator(di.enumerator("NEG", -1i64, false));
  let unsigned = expect_enumerator(di.enumerator("MAX", 4294967295i64, true));
  assert_eq!(expect_string(zero.name()).as_str(), "ZERO");
  assert_eq!(zero.value().unwrap(), 0i64);
  assert_eq!(negative.value().unwrap(), -1i64);
  assert_eq!(unsigned.value().unwrap(), 4294967295i64);
  assert_eq!(unsigned.value_u64().unwrap(), 4294967295u64);
  assert(!zero.is_unsigned().unwrap());
  assert(unsigned.is_unsigned().unwrap());
  assert(zero.print_to_string().unwrap().as_str().contains("DIEnumerator"));
  let wide = expect_enumerator(di.enumerator_words(
    "WIDE",
    128u64,
    &[1u64, 2u64][..],
    true,
  ));
  assert_eq!(expect_string(wide.name()).as_str(), "WIDE");
  assert(wide.is_unsigned().unwrap());
  let enum_elements: [DIEnumerator; 3] = [zero, negative, unsigned];
  let enum_type = expect_composite(di.enumeration_type(
    namespace.as_scope(),
    "Mode",
    file,
    30u32,
    32u64,
    32u32,
    &enum_elements[..],
    Option::Some(i32_type.as_type()),
  ));
  assert_eq!(enum_type.tag().unwrap(), 4u32);
  assert(expect_some(enum_type.base_type()).is_same(i32_type.as_type()));
  let enum_values = enum_type.enum_values().unwrap();
  assert_eq!(enum_values.len(), 3usize);
  assert(enum_values[0].is_same(zero));
  assert(enum_values[2].is_same(unsigned));
  assert_eq!(enum_type.member_count().unwrap(), 0usize);
  assert_invalid(
    expect_error(enum_type.array_dimensions()),
    "composite type element is not a DISubrange",
  );

  let subrange_type = expect_subrange_type(di.subrange_type(
    namespace.as_scope(),
    "range",
    31u32,
    file,
    32u64,
    32u32,
    DebugFlags::none(),
    i32_type.as_type(),
    Option::None,
    Option::None,
    Option::None,
    Option::None,
  ));
  assert_eq!(subrange_type.tag().unwrap(), 0x21u32);
  assert(expect_some(subrange_type.base_type()).is_same(i32_type.as_type()));
  assert(subrange_type.lower_bound().unwrap().is_none());
  assert(subrange_type.upper_bound().unwrap().is_none());
  assert(subrange_type.stride().unwrap().is_none());
  assert(subrange_type.bias().unwrap().is_none());
  assert(subrange_type.as_type().as_subrange_type().unwrap().unwrap().is_same(subrange_type));

  let type_array_types: [DIType; 2] = [i32_type.as_type(), i32_type.as_type()];
  let type_array = expect_type_array(di.type_array(&type_array_types[..]));
  assert_eq!(type_array.len().unwrap(), 2usize);
  assert(expect_some(type_array.get(0usize)).is_same(i32_type.as_type()));
  assert_invalid(
    expect_error(type_array.get(2usize)),
    "type array index 2 is out of bounds",
  );

  let parameter_types: [DIType; 1] = [i32_type.as_type()];
  let function_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(i32_type.as_type()),
    &parameter_types[..],
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  assert(expect_some(function_type.return_type()).is_same(i32_type.as_type()));
  let subroutine_parameters = function_type.parameter_types().unwrap();
  assert_eq!(subroutine_parameters.len(), 1usize);
  assert(subroutine_parameters[0].is_same(i32_type.as_type()));
  assert(function_type.type_array().unwrap().len().unwrap() == 2usize);
  let no_parameters: [DIType; 0] = [];
  let void_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::None,
    &no_parameters[..],
    DebugFlags::none(),
  ));
  assert(void_type.return_type().unwrap().is_none());
  assert_eq!(void_type.parameter_types().unwrap().len(), 0usize);

  expect_ok(di.finalize());
  assert_invalid(
    expect_error(di.pointer_type(i32_type.as_type(), 64u64, 64u32, 0u32, "")),
    "debug builder is already finalized",
  );
  assert_invalid(
    expect_error(di.subrange(0i64, 1i64)),
    "debug builder is already finalized",
  );
  module.verify().unwrap();
  let printed = expect_string(module.print_to_string());
  assert(printed.as_str().contains("!DICompileUnit"));
  assert(printed.as_str().contains("llvm.dbg.cu"));
}

@test
func debug_types_validate_kinds_parents_and_ownership() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "debug-type-validation"));
  let mut di = expect_di_builder(DIBuilder::new(&module));
  let file = expect_file(di.file("validation.c", "/src"));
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
  let i32_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));

  let empty_module = expect_module(Module::new(&context, "debug-no-cu-types"));
  let empty_struct_members: [DIDerivedType; 0] = [];
  let mut no_cu_di = expect_di_builder(DIBuilder::new(&empty_module));
  let no_cu_file = expect_file(no_cu_di.file("no_cu.c", "/src"));
  let no_cu_i32 = expect_basic_type(no_cu_di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  assert_invalid(
    expect_error(no_cu_di.pointer_type(
      no_cu_i32.as_type(),
      64u64,
      64u32,
      0u32,
      "",
    )),
    "debug builder requires a compile unit",
  );
  assert_invalid(
    expect_error(no_cu_di.subrange(0i64, 2i64)),
    "debug builder requires a compile unit",
  );
  assert_invalid(
    expect_error(no_cu_di.type_array(&[no_cu_i32.as_type()][..])),
    "debug builder requires a compile unit",
  );
  assert_invalid(
    expect_error(no_cu_di.forward_decl(
      19u32,
      "Forward",
      no_cu_file.as_scope(),
      no_cu_file,
      1u32,
      0u32,
      0u64,
      0u32,
      "",
    )),
    "debug builder requires a compile unit",
  );
  expect_ok(no_cu_di.finalize());

  assert_invalid(
    expect_error(di.member_type(
      compile_unit.as_scope(),
      "bad",
      file,
      1u32,
      32u64,
      32u32,
      0u64,
      DebugFlags::none(),
      i32_type.as_type(),
    )),
    "member scope must be a class, structure, or union type",
  );
  assert_invalid(
    expect_error(di.member_pointer_type(
      i32_type.as_type(),
      i32_type.as_type(),
      64u64,
      64u32,
      DebugFlags::none(),
    )),
    "member pointer class type must be a class, structure, or union type",
  );
  assert_invalid(
    expect_error(di.inheritance(
      i32_type.as_type(),
      i32_type.as_type(),
      0u64,
      0u32,
      DebugFlags::none(),
    )),
    "inheritance types must be class or structure types",
  );
  assert_invalid(
    expect_error(di.forward_decl(
      99u32,
      "Bad",
      compile_unit.as_scope(),
      file,
      1u32,
      0u32,
      0u64,
      0u32,
      "",
    )),
    "composite type tag is not supported",
  );
  let same_type = expect_composite(di.struct_type(
    compile_unit.as_scope(),
    "Same",
    file,
    2u32,
    0u64,
    0u32,
    DebugFlags::none(),
    Option::None,
    &empty_struct_members[..],
    0u32,
    Option::None,
    "",
  ));
  assert_invalid(
    expect_error(di.replace_composite_type(same_type, same_type)),
    "replacement type must be different from temporary type",
  );

  let temp_struct = expect_composite(di.replaceable_composite_type(
    19u32,
    "ButNotUnion",
    compile_unit.as_scope(),
    file,
    3u32,
    0u32,
    32u64,
    32u32,
    DebugFlags::none().with(DebugFlag::FwdDecl),
    "",
  ));
  let member = expect_derived(di.member_type(
    temp_struct.as_scope(),
    "x",
    file,
    4u32,
    32u64,
    32u32,
    0u64,
    DebugFlags::none(),
    i32_type.as_type(),
  ));
  let temp_union = expect_composite(di.replaceable_composite_type(
    23u32,
    "OtherUnion",
    compile_unit.as_scope(),
    file,
    5u32,
    0u32,
    32u64,
    32u32,
    DebugFlags::none().with(DebugFlag::FwdDecl),
    "",
  ));
  let bad_members: [DIDerivedType; 1] = [member];
  let valid_struct = expect_composite(di.struct_type(
    compile_unit.as_scope(),
    "ButNotUnion",
    file,
    3u32,
    32u64,
    32u32,
    DebugFlags::none(),
    Option::None,
    &bad_members[..],
    0u32,
    Option::None,
    "",
  ));
  expect_ok(di.replace_composite_type(temp_struct, valid_struct));
  assert_invalid(
    expect_error(di.union_type(
      compile_unit.as_scope(),
      "OtherUnion",
      file,
      5u32,
      32u64,
      32u32,
      DebugFlags::none(),
      &bad_members[..],
      0u32,
      "",
    )),
    "member type belongs to a different composite kind",
  );
  let valid_union = expect_composite(di.union_type(
    compile_unit.as_scope(),
    "OtherUnion",
    file,
    5u32,
    32u64,
    32u32,
    DebugFlags::none(),
    &empty_struct_members[..],
    0u32,
    "",
  ));
  expect_ok(di.replace_composite_type(temp_union, valid_union));

  let foreign_context = expect_context(Context::new());
  let foreign_module = expect_module(Module::new(&foreign_context, "foreign-types"));
  let mut foreign_di = expect_di_builder(DIBuilder::new(&foreign_module));
  let foreign_i32 = expect_basic_type(foreign_di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  assert_wrong_owner(
    expect_error(di.pointer_type(
      foreign_i32.as_type(),
      64u64,
      64u32,
      0u32,
      "",
    )),
    "debug metadata belongs to a different LLVM context",
  );
  expect_ok(foreign_di.finalize());

  let other_module = expect_module(Module::new(&context, "other-module-types"));
  let mut other_di = expect_di_builder(DIBuilder::new(&other_module));
  let other_file = expect_file(other_di.file("other.c", "/other"));
  let other_i32 = expect_basic_type(other_di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  assert_wrong_owner(
    expect_error(di.pointer_type(
      other_i32.as_type(),
      64u64,
      64u32,
      0u32,
      "",
    )),
    "debug metadata belongs to a different LLVM module",
  );
  assert_invalid(
    expect_error(DIDerivedType::from_metadata(
      expect_value(i32_type.as_metadata()),
    )),
    "metadata is not a DIDerivedType",
  );
  assert_invalid(
    expect_error(DICompositeType::from_metadata(
      expect_value(other_file.as_metadata()),
    )),
    "metadata is not a DICompositeType",
  );
  assert_invalid(
    expect_error(DISubrange::from_metadata(
      expect_value(i32_type.as_metadata()),
    )),
    "metadata is not a DISubrange",
  );
  assert_invalid(
    expect_error(DIEnumerator::from_metadata(
      expect_value(i32_type.as_metadata()),
    )),
    "metadata is not a DIEnumerator",
  );
  assert_invalid(
    expect_error(DISubrangeType::from_metadata(
      expect_value(i32_type.as_metadata()),
    )),
    "metadata is not a DISubrangeType",
  );
  expect_ok(other_di.finalize());
  expect_ok(di.finalize());
  module.verify().unwrap();
}
