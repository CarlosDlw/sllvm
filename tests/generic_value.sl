// Integration tests for the universal Value handle: kind, type, name, print,
// constant query, typed conversions, and stale-value checks.

use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Module;
use sllvm::Type;
use sllvm::ValueKind;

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
func generic_value_queries_and_typed_conversions() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "generic-value"));
  let i32_type = expect_type(context.int32_type());
  let pointer_type = expect_type(context.pointer_type());
  let params: [Type; 1] = [i32_type];
  let function_type = expect_type(
    context.function_type(i32_type, &params[..], false),
  );
  let function = expect_function(module.add_function("fval", function_type));
  let entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let parameter = match function.param(0usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter lookup must succeed"),
  };
  let mut builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(builder.position_at_end(entry));
  let parameter_value = expect_value(parameter.as_int_value());
  let one = expect_value(builder.int_constant(i32_type, 1i64));
  let sum = expect_value(builder.build_add(parameter_value, one, "sum"));
  let ret = expect_value(builder.build_ret(sum));
  drop(builder);

  let function_value = expect_value(function.to_value());
  assert(expect_value(function_value.kind()) == ValueKind::Function);
  assert(expect_value(function_value.to_function_value()).is_same(function.as_value()));
  let function_name = expect_string(function_value.name());
  assert_eq!(function_name.as_str(), "fval");
  expect_ok(function_value.set_name("renamed"));
  assert_eq!(expect_string(function.name()).as_str(), "renamed");
  assert(expect_value(function_value.is_constant()));

  let parameter_generic = expect_value(parameter.to_value());
  assert(expect_value(parameter_generic.kind()) == ValueKind::Argument);
  let parameter_generic_type = expect_type(parameter_generic.value_type());
  assert_eq!(expect_string(parameter_generic_type.print_to_string()).as_str(), "i32");
  expect_ok(parameter_generic.set_name("arg"));
  assert_eq!(expect_string(parameter.name()).as_str(), "arg");
  assert(
    expect_value(parameter_generic.to_int_value()).is_same(
      expect_value(parameter.as_int_value()),
    ),
  );
  assert_eq!(expect_string(parameter_generic.name()).as_str(), "arg");

  let sum_generic = expect_value(sum.to_value());
  assert(expect_value(sum_generic.kind()) == ValueKind::Instruction);
  let sum_type = expect_type(sum_generic.value_type());
  assert_eq!(expect_string(sum_type.print_to_string()).as_str(), "i32");
  assert_eq!(expect_string(sum_generic.name()).as_str(), "sum");
  assert(expect_value(sum_generic.print_to_string()).as_str().contains("add i32"));
  assert(
    expect_value(sum_generic.to_int_value()).is_same(sum),
  );
  let sum_instruction = expect_value(sum_generic.to_instruction_value());
  let sum_instruction_type = expect_type(sum_instruction.value_type());
  assert_eq!(expect_string(sum_instruction_type.print_to_string()).as_str(), "i32");

  let ret_generic = expect_value(ret.to_value());
  assert(expect_value(ret_generic.kind()) == ValueKind::Instruction);
  let ret_type = expect_type(ret_generic.value_type());
  assert_eq!(expect_string(ret_type.print_to_string()).as_str(), "void");
  assert(expect_value(ret_generic.print_to_string()).as_str().contains("ret i32"));
  assert(expect_value(ret_generic.to_instruction_value()).is_same(ret));

  let block_generic = expect_value(entry.to_value());
  assert(expect_value(block_generic.kind()) == ValueKind::BasicBlock);
  assert_eq!(expect_string(block_generic.name()).as_str(), "entry");

  let block_address = match function.block_address(entry) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block address creation must succeed"),
  };
  let block_address_generic = expect_value(block_address.to_value());
  assert(expect_value(block_address_generic.kind()) == ValueKind::BlockAddress);
  assert(expect_value(block_address_generic.is_constant()));
  assert(
    expect_value(block_address_generic.to_block_address()).is_same(block_address),
  );
  assert(expect_value(block_address_generic.print_to_string()).as_str().contains("blockaddress"));

  let global = match module.add_global("gval", i32_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  };
  let constant = expect_value(context.const_int(i32_type, 9u64, false));
  let constant_generic = expect_value(module.value_of_constant(constant));
  expect_ok(global.set_initializer(constant_generic));
  let global_generic = expect_value(global.to_value());
  assert(expect_value(global_generic.kind()) == ValueKind::GlobalVariable);
  assert(
    expect_value(global_generic.to_global_variable()).is_same(global),
  );
  assert(expect_value(global_generic.print_to_string()).as_str().contains("@gval ="));

  let alias = match module.add_alias("aval", i32_type, global_generic) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("alias creation must succeed"),
  };
  let alias_generic = expect_value(alias.to_value());
  assert(expect_value(alias_generic.kind()) == ValueKind::GlobalAlias);
  assert(
    expect_value(alias_generic.to_global_alias()).is_same(alias),
  );
  assert(expect_value(alias_generic.print_to_string()).as_str().contains("@aval = alias"));

  let constant_kind = expect_value(constant_generic.kind());
  assert(constant_kind == ValueKind::ConstantInt);
  assert(expect_value(constant_generic.is_constant()));
  let constant_type = expect_type(constant_generic.value_type());
  assert_eq!(expect_string(constant_type.print_to_string()).as_str(), "i32");
  assert_eq!(expect_value(constant_generic.print_to_string()).as_str(), "i32 9");
  assert_eq!(expect_string(constant_generic.name()).as_str(), "");
  assert_eq!(expect_value(constant.int_zext()), 9u64);
  let converted_constant = expect_value(constant_generic.to_int_value());
  assert(converted_constant.is_same(expect_value(constant_generic.to_int_value())));
  assert_error(
    expect_error(constant_generic.set_name("const_name")),
    ErrorKind::InvalidArgument,
    "value does not support naming",
  );
  assert_error(
    expect_error(function_value.set_name("bad\u{0}name")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );

  assert_error(
    expect_error(constant_generic.to_function_value()),
    ErrorKind::InvalidArgument,
    "value is not a function",
  );
  assert_error(
    expect_error(parameter_generic.to_function_value()),
    ErrorKind::InvalidArgument,
    "value is not a function",
  );
  assert_error(
    expect_error(global_generic.to_instruction_value()),
    ErrorKind::InvalidArgument,
    "value is not an instruction",
  );
  assert_error(
    expect_error(block_generic.to_int_value()),
    ErrorKind::InvalidArgument,
    "value is not an integer",
  );
  assert_error(
    expect_error(constant_generic.to_global_variable()),
    ErrorKind::InvalidArgument,
    "value is not a global variable",
  );
  assert_error(
    expect_error(global_generic.to_global_alias()),
    ErrorKind::InvalidArgument,
    "value is not a global alias",
  );
  assert_error(
    expect_error(alias_generic.to_global_ifunc()),
    ErrorKind::InvalidArgument,
    "value is not a global ifunc",
  );
  assert_error(
    expect_error(global_generic.to_block_address()),
    ErrorKind::InvalidArgument,
    "value is not a block address",
  );

  assert_error(
    expect_error(module.add_alias("bad_alias", i32_type, constant_generic)),
    ErrorKind::InvalidArgument,
    "alias target must be a pointer",
  );
  assert(expect_ir(&module).as_str().contains("@gval"));

  let no_params: [Type; 0] = [];
  let ifunc_type = expect_type(
    context.function_type(i32_type, &no_params[..], false),
  );
  let resolver_type = expect_type(
    context.function_type(pointer_type, &no_params[..], false),
  );
  let resolver = expect_function(module.add_function("resolver", resolver_type));
  let ifunc = match module.add_ifunc("ival", ifunc_type, resolver.as_value()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("ifunc creation must succeed"),
  };
  let ifunc_generic = expect_value(ifunc.to_value());
  assert(expect_value(ifunc_generic.kind()) == ValueKind::GlobalIFunc);
  assert(
    expect_value(ifunc_generic.to_global_ifunc()).is_same(ifunc),
  );
  assert(expect_value(ifunc_generic.print_to_string()).as_str().contains("@ival = ifunc"));

  let stale_global = match module.add_global("stale", i32_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  };
  let stale_value = expect_value(stale_global.to_value());
  expect_ok(stale_global.delete());
  assert_error(
    expect_error(stale_value.kind()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error(stale_value.value_type()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error(stale_value.print_to_string()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error(stale_value.to_global_variable()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
}

@test
func value_of_constant_rejects_foreign_context() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "value-owner"));
  let other_context = expect_context(Context::new());
  let i32_type = expect_type(context.int32_type());
  let foreign_type = expect_type(other_context.int32_type());
  let foreign_constant = expect_value(other_context.const_int(foreign_type, 1u64, false));
  assert_error(
    expect_error(module.value_of_constant(foreign_constant)),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM context",
  );
  let local_constant = expect_value(context.const_int(i32_type, 2u64, false));
  let local_value = expect_value(module.value_of_constant(local_constant));
  assert(expect_value(local_value.kind()) == ValueKind::ConstantInt);
  assert(local_value.is_same(expect_value(module.value_of_constant(local_constant))));
}
