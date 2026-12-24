// Integration tests for attributes: catalog metadata, enum and string
// construction, function/parameter/return/call-site CRUD, and validation.

use sllvm::Attribute;
use sllvm::AttributeKind;
use sllvm::AttributeLocation;
use sllvm::Builder;
use sllvm::Context;
use sllvm::EnumAttribute;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Module;
use sllvm::Parameter;
use sllvm::Type;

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
    Result::Err(_) => panic("function construction must succeed"),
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

func expect_attribute<'ctx>(
  result: Result<Attribute<'ctx>, Error>,
) -> Attribute<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("attribute construction must succeed"),
  }
}

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("string read must succeed"),
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_some<T>(result: Result<Option<T>, Error>) -> T {
  match result {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("expected an attribute"),
    Result::Err(_) => panic("attribute query must succeed"),
  }
}

func expect_none<T>(result: Result<Option<T>, Error>) {
  match result {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("expected no attribute"),
    Result::Err(_) => panic("attribute query must succeed"),
  }
}

func assert_none<T>(result: Result<Option<T>, Error>) {
  expect_none(result)
}

func assert_error(error: Error, kind: ErrorKind, expected: *str) {
  let actual = error.kind();
  assert(actual == kind);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

func expect_ir(module: *Module) -> String {
  match module.verify() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      match error.message() {
        Option::Some(message) => panic(message),
        Option::None => panic("generated module must verify"),
      }
    }
  }
  match module.print_to_string() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module printing must succeed"),
  }
}

@test
func enum_attribute_catalog_and_creation_validate_values() {
  assert_eq!(EnumAttribute::NoUnwind.code(), 45u32);
  assert_eq!(EnumAttribute::NoUnwind.name(), "nounwind");
  assert(EnumAttribute::NoUnwind.is_known());
  assert(!EnumAttribute::NoUnwind.takes_value());
  assert(EnumAttribute::NoUnwind.allows_function());
  assert(!EnumAttribute::NoUnwind.allows_parameter());
  assert(!EnumAttribute::NoUnwind.allows_return());
  assert(EnumAttribute::NoUnwind == EnumAttribute::from_code(45u32));

  assert_eq!(EnumAttribute::Alignment.code(), 91u32);
  assert_eq!(EnumAttribute::Alignment.name(), "align");
  assert(EnumAttribute::Alignment.takes_value());
  assert(EnumAttribute::Alignment.allows_parameter());
  assert(EnumAttribute::Alignment.allows_return());
  assert(!EnumAttribute::Alignment.allows_function());

  let unknown = EnumAttribute::Unknown(500u32);
  assert_eq!(unknown.code(), 500u32);
  assert_eq!(unknown.name(), "unknown");
  assert(!unknown.is_known());
  assert(unknown == EnumAttribute::from_code(500u32));

  let context = expect_context(Context::new());
  let nounwind = expect_attribute(context.enum_attribute(EnumAttribute::NoUnwind));
  assert(nounwind.is_enum_attribute());
  assert(!nounwind.is_string_attribute());
  assert(!nounwind.is_type_attribute());
  assert(expect_value(nounwind.kind()) == AttributeKind::Enum);
  assert(expect_value(nounwind.enum_kind()) == EnumAttribute::NoUnwind);
  assert_eq!(expect_value(nounwind.enum_value()), 0u64);
  assert(nounwind.is_same(nounwind));
  assert_error(
    expect_error(nounwind.string_key()),
    ErrorKind::InvalidArgument,
    "attribute is not a string attribute",
  );
  assert_error(
    expect_error(nounwind.string_value()),
    ErrorKind::InvalidArgument,
    "attribute is not a string attribute",
  );

  let aligned = expect_attribute(
    context.enum_attribute_with_value(EnumAttribute::Alignment, 16u64),
  );
  assert(expect_value(aligned.enum_kind()) == EnumAttribute::Alignment);
  assert_eq!(expect_value(aligned.enum_value()), 16u64);

  let int_attr = expect_attribute(
    context.enum_attribute_with_value(EnumAttribute::Dereferenceable, 32u64),
  );
  assert(expect_value(int_attr.enum_kind()) == EnumAttribute::Dereferenceable);
  assert_eq!(expect_value(int_attr.enum_value()), 32u64);

  assert_error(
    expect_error(context.enum_attribute(EnumAttribute::Unknown(0u32))),
    ErrorKind::InvalidArgument,
    "unknown enum attribute kind",
  );
  assert_error(
    expect_error(context.enum_attribute(EnumAttribute::Alignment)),
    ErrorKind::InvalidArgument,
    "enum attribute 'align' requires a value",
  );
  assert_error(
    expect_error(context.enum_attribute_with_value(EnumAttribute::NoUnwind, 1u64)),
    ErrorKind::InvalidArgument,
    "enum attribute 'nounwind' does not take a value",
  );
  assert_error(
    expect_error(context.enum_attribute_with_value(EnumAttribute::Unknown(9u32), 1u64)),
    ErrorKind::InvalidArgument,
    "unknown enum attribute kind",
  );
  assert_error(
    expect_error(context.enum_attribute_with_value(EnumAttribute::Alignment, 0u64)),
    ErrorKind::InvalidArgument,
    "alignment attribute must be a non-zero power of two",
  );
  assert_error(
    expect_error(context.enum_attribute_with_value(EnumAttribute::Alignment, 3u64)),
    ErrorKind::InvalidArgument,
    "alignment attribute must be a non-zero power of two",
  );
  assert_error(
    expect_error(context.enum_attribute_with_value(EnumAttribute::StackAlignment, 6u64)),
    ErrorKind::InvalidArgument,
    "alignment attribute must be a non-zero power of two",
  );
}

@test
func string_attributes_validate_keys_and_queries() {
  let context = expect_context(Context::new());
  let attribute = expect_attribute(
    context.string_attribute("target-features", "+sse2"),
  );
  assert(!attribute.is_enum_attribute());
  assert(attribute.is_string_attribute());
  assert(!attribute.is_type_attribute());
  assert(expect_value(attribute.kind()) == AttributeKind::String);
  assert_eq!(expect_string(attribute.string_key()).as_str(), "target-features");
  assert_eq!(expect_string(attribute.string_value()).as_str(), "+sse2");
  assert_error(
    expect_error(attribute.enum_kind()),
    ErrorKind::InvalidArgument,
    "attribute is not an enum attribute",
  );
  assert_error(
    expect_error(attribute.enum_value()),
    ErrorKind::InvalidArgument,
    "attribute is not an enum attribute",
  );

  let empty_value = expect_attribute(context.string_attribute("empty", ""));
  assert_eq!(expect_string(empty_value.string_key()).as_str(), "empty");
  assert_eq!(expect_string(empty_value.string_value()).as_str(), "");

  assert_error(
    expect_error(context.string_attribute("", "value")),
    ErrorKind::InvalidArgument,
    "string attribute key cannot be empty",
  );
  assert_error(
    expect_error(context.string_attribute("bad\u{0}key", "value")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  assert_error(
    expect_error(context.string_attribute("key", "va\u{0}lue")),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
}

@test
func function_parameter_and_return_attribute_crud_and_ir() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "attributes-function"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("attrs", function_type));
  let parameter = expect_parameter(function.param(0usize));
  let nounwind = expect_attribute(context.enum_attribute(EnumAttribute::NoUnwind));
  let noundef = expect_attribute(context.enum_attribute(EnumAttribute::NoUndef));
  let zeroext = expect_attribute(context.enum_attribute(EnumAttribute::ZExt));
  let aligned = expect_attribute(
    context.enum_attribute_with_value(EnumAttribute::Alignment, 8u64),
  );
  let custom = expect_attribute(context.string_attribute("custom", "value"));
  let feature = expect_attribute(context.string_attribute("target-features", "+sse2"));

  expect_ok(function.add_attribute(AttributeLocation::Function, nounwind));
  expect_ok(function.add_attribute(AttributeLocation::Function, feature));
  expect_ok(function.add_attribute(AttributeLocation::Parameter(0usize), aligned));
  expect_ok(function.add_attribute(AttributeLocation::Return, zeroext));
  expect_ok(parameter.add_attribute(noundef));
  expect_ok(parameter.add_attribute(custom));

  assert_eq!(expect_value(function.attribute_count(AttributeLocation::Function)), 2usize);
  assert_eq!(
    expect_value(function.attribute_count(AttributeLocation::Parameter(0usize))),
    3usize,
  );
  assert_eq!(expect_value(function.attribute_count(AttributeLocation::Return)), 1usize);

  let found_function = expect_some(
    function.enum_attribute(AttributeLocation::Function, EnumAttribute::NoUnwind),
  );
  assert(expect_value(found_function.enum_kind()) == EnumAttribute::NoUnwind);
  let found_param = expect_some(
    parameter.enum_attribute(EnumAttribute::Alignment),
  );
  assert_eq!(expect_value(found_param.enum_value()), 8u64);
  let found_return = expect_some(
    function.enum_attribute(AttributeLocation::Return, EnumAttribute::ZExt),
  );
  assert(expect_value(found_return.enum_kind()) == EnumAttribute::ZExt);
  let found_string = expect_some(parameter.string_attribute("custom"));
  assert_eq!(expect_string(found_string.string_value()).as_str(), "value");
  assert_none(function.enum_attribute(AttributeLocation::Function, EnumAttribute::Cold));
  assert_none(function.string_attribute(AttributeLocation::Function, "missing"));
  assert_none(parameter.string_attribute("missing"));

  let first = expect_some(function.attribute_at(AttributeLocation::Function, 0usize));
  assert(first.is_enum_attribute() || first.is_string_attribute());
  assert_none(function.attribute_at(AttributeLocation::Function, 99usize));
  assert_eq!(expect_value(parameter.attribute_count()), 3usize);
  assert(expect_some(parameter.attribute_at(0usize)).is_enum_attribute()
    || expect_some(parameter.attribute_at(0usize)).is_string_attribute());

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("nounwind"));
  assert(text.contains("align 8"));
  assert(text.contains("zeroext"));
  assert(text.contains("noundef"));
  assert(text.contains("target-features"));
  assert(text.contains("custom"));

  expect_ok(function.remove_attribute(AttributeLocation::Function, feature));
  assert_none(function.enum_attribute(AttributeLocation::Function, EnumAttribute::Cold));
  assert_eq!(expect_value(function.attribute_count(AttributeLocation::Function)), 1usize);
  expect_ok(parameter.remove_enum_attribute(EnumAttribute::NoUndef));
  expect_ok(parameter.remove_string_attribute("custom"));
  assert_eq!(expect_value(parameter.attribute_count()), 1usize);
  assert_none(parameter.enum_attribute(EnumAttribute::NoUndef));
  expect_ok(parameter.remove_attribute(aligned));
  assert_eq!(
    expect_value(function.attribute_count(AttributeLocation::Parameter(0usize))),
    0usize,
  );
  expect_ok(function.remove_enum_attribute(AttributeLocation::Return, EnumAttribute::ZExt));
  assert_none(
    function.enum_attribute(AttributeLocation::Return, EnumAttribute::ZExt),
  );
  expect_ok(function.remove_string_attribute(AttributeLocation::Function, "missing"));
  expect_ok(function.remove_enum_attribute(AttributeLocation::Function, EnumAttribute::Cold));
}

@test
func call_site_attribute_crud_and_non_call_errors() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "attributes-call-site"));
  let i32_type = expect_type(context.int32_type());
  let params = [i32_type];
  let callee_type = expect_type(context.function_type(i32_type, &params[..], false));
  let callee = expect_function(module.add_function("callee", callee_type));
  let caller = expect_function(module.add_function("caller", callee_type));
  let entry = match caller.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(builder.position_at_end(entry));
  let parameter = expect_parameter(caller.param(0usize));
  let x = match parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter conversion must succeed"),
  };
  let arguments = [x];
  let call = match builder.build_call(callee.as_value(), &arguments[..], "result") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("call construction must succeed"),
  };
  let add = match builder.build_add(x, x, "sum") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("add construction must succeed"),
  };
  let add_instruction = expect_value(expect_value(add.to_value()).to_instruction_value());
  match builder.build_ret(match call.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("call result conversion must succeed"),
  }) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret construction must succeed"),
  }

  let noundef = expect_attribute(context.enum_attribute(EnumAttribute::NoUndef));
  let zeroext = expect_attribute(context.enum_attribute(EnumAttribute::ZExt));
  let nounwind = expect_attribute(context.enum_attribute(EnumAttribute::NoUnwind));
  let custom = expect_attribute(context.string_attribute("call-key", "call-value"));

  expect_ok(call.add_call_attribute(AttributeLocation::Return, zeroext));
  expect_ok(call.add_call_attribute(AttributeLocation::Parameter(0usize), noundef));
  expect_ok(call.add_call_attribute(AttributeLocation::Function, nounwind));
  expect_ok(call.add_call_attribute(AttributeLocation::Parameter(0usize), custom));

  assert_eq!(expect_value(call.call_attribute_count(AttributeLocation::Return)), 1usize);
  assert_eq!(
    expect_value(call.call_attribute_count(AttributeLocation::Parameter(0usize))),
    2usize,
  );
  assert_eq!(expect_value(call.call_attribute_count(AttributeLocation::Function)), 1usize);
  assert(expect_some(
    call.call_enum_attribute(AttributeLocation::Return, EnumAttribute::ZExt),
  ).is_enum_attribute());
  assert(expect_some(
    call.call_enum_attribute(AttributeLocation::Parameter(0usize), EnumAttribute::NoUndef),
  ).is_enum_attribute());
  assert_eq!(
    expect_string(expect_some(
      call.call_string_attribute(AttributeLocation::Parameter(0usize), "call-key"),
    ).string_value()).as_str(),
    "call-value",
  );
  assert_none(
    call.call_enum_attribute(AttributeLocation::Function, EnumAttribute::Cold),
  );
  assert_none(
    call.call_string_attribute(AttributeLocation::Function, "missing"),
  );
  assert(expect_some(call.call_attribute_at(AttributeLocation::Function, 0usize)).is_enum_attribute());
  assert_none(call.call_attribute_at(AttributeLocation::Function, 5usize));

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("nounwind"));
  assert(text.contains("zeroext"));
  assert(text.contains("noundef"));
  assert(text.contains("call-key"));

  expect_ok(call.remove_call_enum_attribute(AttributeLocation::Return, EnumAttribute::ZExt));
  expect_ok(call.remove_call_string_attribute(AttributeLocation::Parameter(0usize), "call-key"));
  expect_ok(call.remove_call_attribute(AttributeLocation::Parameter(0usize), noundef));
  expect_ok(call.remove_call_enum_attribute(AttributeLocation::Function, EnumAttribute::NoUnwind));
  assert_eq!(expect_value(call.call_attribute_count(AttributeLocation::Return)), 0usize);
  assert_eq!(
    expect_value(call.call_attribute_count(AttributeLocation::Parameter(0usize))),
    0usize,
  );
  assert_eq!(expect_value(call.call_attribute_count(AttributeLocation::Function)), 0usize);

  // Non-call instructions reject call-site attribute operations.
  assert_error(
    expect_error(add_instruction.add_call_attribute(AttributeLocation::Function, nounwind)),
    ErrorKind::InvalidArgument,
    "instruction is not a call site",
  );
  assert_error(
    expect_error(add_instruction.call_attribute_count(AttributeLocation::Function)),
    ErrorKind::InvalidArgument,
    "instruction is not a call site",
  );
  assert_error(
    expect_error(add_instruction.remove_call_enum_attribute(
      AttributeLocation::Function,
      EnumAttribute::NoUnwind,
    )),
    ErrorKind::InvalidArgument,
    "instruction is not a call site",
  );
}

@test
func attribute_validation_rejects_wrong_context_locations_indices_and_void() {
  let context = expect_context(Context::new());
  let other_context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "attributes-errors"));
  let i32_type = expect_type(context.int32_type());
  let void_type = expect_type(context.void_type());
  let params = [i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("f", function_type));
  let no_params: [Type; 0] = [];
  let void_type_fn = expect_type(context.function_type(void_type, &no_params[..], false));
  let void_function = expect_function(module.add_function("v", void_type_fn));

  let nounwind = expect_attribute(context.enum_attribute(EnumAttribute::NoUnwind));
  let readonly = expect_attribute(context.enum_attribute(EnumAttribute::ReadOnly));
  let foreign = expect_attribute(other_context.enum_attribute(EnumAttribute::NoUnwind));
  let parameter = expect_parameter(function.param(0usize));

  assert_error(
    expect_error(function.add_attribute(AttributeLocation::Function, foreign)),
    ErrorKind::WrongOwner,
    "attribute belongs to a different LLVM context",
  );
  assert_error(
    expect_error(parameter.add_attribute(foreign)),
    ErrorKind::WrongOwner,
    "attribute belongs to a different LLVM context",
  );
  assert_error(
    expect_error(function.add_attribute(AttributeLocation::Parameter(1usize), readonly)),
    ErrorKind::InvalidArgument,
    "parameter index 1 is out of bounds",
  );
  assert_error(
    expect_error(function.attribute_count(AttributeLocation::Parameter(1usize))),
    ErrorKind::InvalidArgument,
    "parameter index 1 is out of bounds",
  );
  assert_error(
    expect_error(function.remove_string_attribute(AttributeLocation::Parameter(1usize), "k")),
    ErrorKind::InvalidArgument,
    "parameter index 1 is out of bounds",
  );
  assert_error(
    expect_error(function.add_attribute(AttributeLocation::Function, readonly)),
    ErrorKind::InvalidArgument,
    "attribute 'readonly' does not apply at this location",
  );
  assert_error(
    expect_error(function.add_attribute(AttributeLocation::Parameter(0usize), nounwind)),
    ErrorKind::InvalidArgument,
    "attribute 'nounwind' does not apply at this location",
  );
  assert_error(
    expect_error(function.add_attribute(AttributeLocation::Return, nounwind)),
    ErrorKind::InvalidArgument,
    "attribute 'nounwind' does not apply at this location",
  );
  assert_error(
    expect_error(void_function.add_attribute(AttributeLocation::Return, readonly)),
    ErrorKind::InvalidArgument,
    "void function cannot have return attributes",
  );
  assert_error(
    expect_error(function.enum_attribute(AttributeLocation::Function, EnumAttribute::Unknown(1u32))),
    ErrorKind::InvalidArgument,
    "unknown enum attribute kind",
  );
  assert_error(
    expect_error(function.enum_attribute(AttributeLocation::Function, EnumAttribute::ReadOnly)),
    ErrorKind::InvalidArgument,
    "attribute 'readonly' does not apply at this location",
  );
  assert_error(
    expect_error(function.string_attribute(AttributeLocation::Function, "")),
    ErrorKind::InvalidArgument,
    "string attribute key cannot be empty",
  );
  assert_error(
    expect_error(function.string_attribute(AttributeLocation::Function, "bad\u{0}key")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );

  assert(AttributeLocation::Return == AttributeLocation::Return);
  assert(AttributeLocation::Function != AttributeLocation::Parameter(0usize));
  assert(AttributeLocation::Parameter(1usize) == AttributeLocation::Parameter(1usize));
  assert(AttributeLocation::Parameter(0usize) != AttributeLocation::Parameter(1usize));
}
