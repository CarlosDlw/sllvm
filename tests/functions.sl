// Integration tests for the public Function and Parameter API. They use only
// the public sllvm API and prove that no raw pointer, C handle, or unsafe
// block is required.

use sllvm::Context;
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

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("name read must succeed"),
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("name write must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func printed<'ctx>(value: *Type<'ctx>) -> String {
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
func functions_can_be_declared_looked_up_and_renamed() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "functions-module"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("move", function_type));
  assert_eq!(expect_string(function.name()).as_str(), "move");
  assert(function.is_declaration());
  assert(!function.is_definition());
  assert(function.entry_block().is_none());
  assert(function.basic_block_count() == 0usize);
  let signature = expect_type(function.function_type());
  assert_eq!(printed(&signature).as_str(), "i32 (i32, ptr)");
  assert(module.function_count() == 1usize);
  let by_index = match module.function_at(0usize) {
    Option::Some(value) => value,
    Option::None => panic("function_at must return the first function"),
  };
  assert(by_index.is_same(function));
  assert(module.function_at(1usize).is_none());
  let by_name = match module.named_function("move") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("named_function must find move"),
    Result::Err(_) => panic("named_function must not fail for a valid name"),
  };
  assert(by_name.is_same(function));
  match module.named_function("missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing function must not be found"),
    Result::Err(_) => panic("missing lookup must not fail"),
  }
  expect_ok(function.set_name("forward"));
  assert_eq!(expect_string(function.name()).as_str(), "forward");
  match module.named_function("forward") {
    Result::Ok(Option::Some(value)) => assert(value.is_same(function)),
    Result::Ok(Option::None) => panic("renamed function must be found"),
    Result::Err(_) => panic("renamed lookup must succeed"),
  }
  match module.named_function("move") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("old function name must be gone"),
    Result::Err(_) => panic("old lookup must succeed"),
  }
  expect_ok(function.set_name("func_λ"));
  assert_eq!(expect_string(function.name()).as_str(), "func_λ");
  expect_ok(function.set_name(""));
  assert_eq!(expect_string(function.name()).as_str(), "");
}

@test
func duplicate_function_names_receive_unique_suffixes() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "duplicate-functions"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let first = expect_function(module.add_function("dup", function_type));
  let second = expect_function(module.add_function("dup", function_type));
  assert_eq!(expect_string(first.name()).as_str(), "dup");
  let second_name = expect_string(second.name());
  assert(second_name.as_str() != "dup");
  assert(second_name.as_str().starts_with("dup"));
  assert(module.function_count() == 2usize);
  let by_first_name = match module.named_function("dup") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("first duplicate must be found"),
    Result::Err(_) => panic("duplicate lookup must succeed"),
  };
  assert(by_first_name.is_same(first));
  let by_second_name = match module.named_function(second_name.as_str()) {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("second duplicate must be found"),
    Result::Err(_) => panic("duplicate lookup must succeed"),
  };
  assert(by_second_name.is_same(second));
  let absent = match module.function_at(2usize) {
    Option::Some(_) => panic("index past the end must return None"),
    Option::None => true,
  };
  assert(absent);
  expect_ok(second.set_name("unique"));
  assert_eq!(expect_string(second.name()).as_str(), "unique");
  let absent_old = match module.named_function(second_name.as_str()) {
    Result::Ok(Option::None) => true,
    Result::Ok(Option::Some(_)) => panic("old duplicate name must be gone"),
    Result::Err(_) => panic("lookup must succeed"),
  };
  assert(absent_old);
}

@test
func unnamed_functions_are_addressable_by_index() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "unnamed-functions"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let unnamed = expect_function(module.add_function("", function_type));
  assert_eq!(expect_string(unnamed.name()).as_str(), "");
  assert(module.function_count() == 1usize);
  let by_index = match module.function_at(0usize) {
    Option::Some(value) => value,
    Option::None => panic("unnamed function must be found by index"),
  };
  assert(by_index.is_same(unnamed));
  match module.named_function("") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("empty name must not find unnamed function"),
    Result::Err(_) => panic("empty lookup must not fail"),
  }
  expect_ok(unnamed.set_name("now_named"));
  let found = match module.named_function("now_named") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("renamed unnamed function must be found"),
    Result::Err(_) => panic("lookup must succeed"),
  };
  assert(found.is_same(unnamed));
}

@test
func function_parameters_expose_names_and_types() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "parameter-module"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("weights", function_type));
  assert(function.param_count() == 2usize);
  let first = expect_parameter(function.param(0usize));
  let second = expect_parameter(function.param(1usize));
  assert_eq!(expect_string(first.name()).as_str(), "");
  assert_eq!(expect_string(second.name()).as_str(), "");
  let first_type = expect_type(first.param_type());
  let second_type = expect_type(second.param_type());
  assert_eq!(printed(&first_type).as_str(), "i32");
  assert_eq!(printed(&second_type).as_str(), "ptr");
  assert(first_type.is_same(expect_type(context.int32_type())));
  assert(second_type.is_same(expect_type(context.pointer_type())));
  let first_again = expect_parameter(function.param(0usize));
  assert(first.is_same(first_again));
  assert(!first.is_same(second));
  expect_ok(first.set_name("count"));
  expect_ok(second.set_name("state_λ"));
  assert_eq!(expect_string(first.name()).as_str(), "count");
  assert_eq!(expect_string(second.name()).as_str(), "state_λ");
  expect_ok(first.set_name(""));
  assert_eq!(expect_string(first.name()).as_str(), "");
  let out_of_range = expect_error(function.param(2usize));
  assert_invalid_argument(out_of_range, "parameter index 2 is out of bounds");
  let no_params: [Type; 0] = [];
  let zero_arg_type = expect_type(context.function_type(
    expect_type(context.void_type()),
    &no_params[..],
    false,
  ));
  let zero_arg = expect_function(module.add_function("zero", zero_arg_type));
  assert(zero_arg.param_count() == 0usize);
  let zero_error = expect_error(zero_arg.param(0usize));
  assert_invalid_argument(zero_error, "parameter index 0 is out of bounds");
}

@test
func function_inputs_reject_invalid_types_and_names() {
  let context = expect_context(Context::new());
  let other_context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "function-errors"));
  let i32_type = expect_type(context.int32_type());
  let not_function = expect_error(module.add_function("bad", i32_type));
  assert_invalid_argument(not_function, "type is not a function type");
  let foreign_i32 = expect_type(other_context.int32_type());
  let foreign_pointer = expect_type(other_context.pointer_type());
  let foreign_params = [foreign_i32, foreign_pointer];
  let foreign_type = expect_type(other_context.function_type(
    foreign_i32,
    &foreign_params[..],
    false,
  ));
  let wrong_owner = expect_error(module.add_function("bad", foreign_type));
  let wrong_kind = wrong_owner.kind();
  assert(wrong_kind == ErrorKind::WrongOwner);
  let pointer_type = expect_type(context.pointer_type());
  let params = [i32_type, pointer_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let nul_add = expect_error(module.add_function("bad\u{0}name", function_type));
  let nul_add_kind = nul_add.kind();
  assert(nul_add_kind == ErrorKind::NulInString);
  let nul_lookup = expect_error(module.named_function("bad\u{0}name"));
  let nul_lookup_kind = nul_lookup.kind();
  assert(nul_lookup_kind == ErrorKind::NulInString);
  let function = expect_function(module.add_function("valid", function_type));
  let nul_set = expect_error(function.set_name("bad\u{0}name"));
  let nul_set_kind = nul_set.kind();
  assert(nul_set_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(function.name()).as_str(), "valid");
  let parameter = expect_parameter(function.param(0usize));
  let nul_param = expect_error(parameter.set_name("bad\u{0}name"));
  let nul_param_kind = nul_param.kind();
  assert(nul_param_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(parameter.name()).as_str(), "");
  assert(module.function_count() == 1usize);
}
