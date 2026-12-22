// Integration tests for typed value handles: IntValue, FunctionValue, and
// InstructionValue. They use only the public sllvm API.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::InstructionValue;
use sllvm::IntValue;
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
    Result::Err(_) => panic("basic block creation must succeed"),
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

func expect_int_value<'m, 'ctx>(
  result: Result<IntValue<'m, 'ctx>, Error>,
) -> IntValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer value must be available"),
  }
}

func expect_instruction<'m, 'ctx>(
  result: Result<InstructionValue<'m, 'ctx>, Error>,
) -> InstructionValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("instruction creation must succeed"),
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
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func printed(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("printing must succeed"),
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
func int_values_expose_type_identity_and_constant_errors() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "values-constants"));
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let pointer_type = expect_type(context.pointer_type());
  let builder = expect_builder(Builder::new(&module));
  let forty_two = expect_int_value(builder.int_constant(i32_type, 42));
  let same = forty_two;
  assert(forty_two.is_same(same));
  let forty_three = expect_int_value(builder.int_constant(i32_type, 43));
  assert(!forty_two.is_same(forty_three));
  let value_type = expect_type(forty_two.value_type());
  assert(value_type.is_same(i32_type));
  assert_eq!(printed(value_type.print_to_string()).as_str(), "i32");
  assert_eq!(expect_string(forty_two.name()).as_str(), "");
  let constant_name_error = expect_error(forty_two.set_name("named_constant"));
  assert_invalid_argument(constant_name_error, "integer constant cannot be named");
  assert_eq!(expect_string(forty_two.name()).as_str(), "");
  let negative = expect_int_value(builder.int_constant(i64_type, -1));
  let negative_type = expect_type(negative.value_type());
  assert(negative_type.is_same(i64_type));
  assert_eq!(printed(negative_type.print_to_string()).as_str(), "i64");
  let non_integer = expect_error(builder.int_constant(pointer_type, 1));
  assert_invalid_argument(non_integer, "type is not an integer type");
  let other_context = expect_context(Context::new());
  let foreign_i32 = expect_type(other_context.int32_type());
  let foreign_error = expect_error(builder.int_constant(foreign_i32, 1));
  let foreign_kind = foreign_error.kind();
  assert(foreign_kind == ErrorKind::WrongOwner);
  match foreign_error.message() {
    Option::Some(message) => assert_eq!(message, "type belongs to a different LLVM context"),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func function_values_and_parameters_convert_to_typed_handles() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "values-functions"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("sum", function_type));
  let value = function.as_value();
  assert_eq!(expect_string(value.name()).as_str(), "sum");
  let value_copy = value;
  assert(value.is_same(value_copy));
  let other_function = expect_function(module.add_function("other", function_type));
  assert(!value.is_same(other_function.as_value()));
  let value_type = expect_type(value.function_type());
  assert(value_type.is_same(function_type));
  assert_eq!(printed(value_type.print_to_string()).as_str(), "i32 (i32, ptr)");
  expect_ok(value.set_name("renamed"));
  assert_eq!(expect_string(function.name()).as_str(), "renamed");
  match module.named_function("renamed") {
    Result::Ok(Option::Some(found)) => assert(found.is_same(function)),
    Result::Ok(Option::None) => panic("renamed function value must be found"),
    Result::Err(_) => panic("function lookup must succeed"),
  }
  let nul_name = expect_error(value.set_name("bad\u{0}name"));
  let nul_name_kind = nul_name.kind();
  assert(nul_name_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(value.name()).as_str(), "renamed");
  let first = expect_parameter(function.param(0usize));
  let first_int = expect_int_value(first.as_int_value());
  let first_type = expect_type(first_int.value_type());
  assert(first_type.is_same(i32_type));
  expect_ok(first_int.set_name("left"));
  assert_eq!(expect_string(first.name()).as_str(), "left");
  assert_eq!(expect_string(first_int.name()).as_str(), "left");
  let nul_int_name = expect_error(first_int.set_name("bad\u{0}name"));
  let nul_int_name_kind = nul_int_name.kind();
  assert(nul_int_name_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(first.name()).as_str(), "left");
  let second = expect_parameter(function.param(1usize));
  let not_integer = expect_error(second.as_int_value());
  assert_invalid_argument(not_integer, "value is not an integer");
}

@test
func instruction_values_expose_types_names_and_integer_views() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "values-instructions"));
  let i32_type = expect_type(context.int32_type());
  let void_type = expect_type(context.void_type());
  let params = [i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let callee = expect_function(module.add_function("callee", function_type));
  let caller = expect_function(module.add_function("caller", function_type));
  let entry = expect_block(caller.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let parameter = expect_parameter(caller.param(0usize));
  let argument = expect_int_value(parameter.as_int_value());
  let arguments = [argument];
  let call = expect_instruction(builder.build_call(
    callee.as_value(),
    &arguments[..],
    "call_result",
  ));
  assert_eq!(expect_string(call.name()).as_str(), "call_result");
  let call_type = expect_type(call.value_type());
  assert(call_type.is_same(i32_type));
  let call_copy = call;
  assert(call.is_same(call_copy));
  assert(!call.is_same(expect_instruction(builder.build_ret(argument))));
  let nul_call_name = expect_error(call.set_name("bad\u{0}name"));
  let nul_call_name_kind = nul_call_name.kind();
  assert(nul_call_name_kind == ErrorKind::NulInString);
  expect_ok(call.set_name("renamed_call"));
  assert_eq!(expect_string(call.name()).as_str(), "renamed_call");
  let call_int = expect_int_value(call.as_int_value());
  let call_int_type = expect_type(call_int.value_type());
  assert(call_int_type.is_same(i32_type));
  assert_eq!(expect_string(call_int.name()).as_str(), "renamed_call");
  let void_type_params = expect_type(context.function_type(void_type, &params[..], false));
  let void_callee = expect_function(module.add_function("sink", void_type_params));
  let void_caller = expect_function(module.add_function("call_sink", void_type_params));
  let void_entry = expect_block(void_caller.append_basic_block("entry"));
  expect_ok(builder.position_at_end(void_entry));
  let void_call = expect_instruction(builder.build_call(
    void_callee.as_value(),
    &arguments[..],
    "",
  ));
  let named_void_error = expect_error(builder.build_call(
    void_callee.as_value(),
    &arguments[..],
    "void_call",
  ));
  assert_invalid_argument(named_void_error, "void call cannot have a name");
  let void_call_type = expect_type(void_call.value_type());
  assert(void_call_type.is_same(void_type));
  assert_eq!(printed(void_call_type.print_to_string()).as_str(), "void");
  let not_integer = expect_error(void_call.as_int_value());
  assert_invalid_argument(not_integer, "value is not an integer");
  let ret_void = expect_instruction(builder.build_ret_void());
  let ret_type = expect_type(ret_void.value_type());
  assert(ret_type.is_same(void_type));
  let ret_name_error = expect_error(ret_void.set_name("named_ret"));
  assert_invalid_argument(ret_name_error, "void instruction cannot have a name");
  expect_ok(ret_void.set_name(""));
  let ret_not_integer = expect_error(ret_void.as_int_value());
  assert_invalid_argument(ret_not_integer, "value is not an integer");
}
