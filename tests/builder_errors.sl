// Integration tests for Builder validation and typed error paths.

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
    Result::Err(_) => panic("integer value creation must succeed"),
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

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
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

@test
func builder_rejects_unpositioned_and_terminated_operations() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-position-errors"));
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let void_type = expect_type(context.void_type());
  let params = [i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let no_params: [Type; 0] = [];
  let void_type_value = expect_type(context.function_type(void_type, &no_params[..], false));
  let function = expect_function(module.add_function("f", function_type));
  let callee = expect_function(module.add_function("g", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let second = expect_block(function.append_basic_block("second"));
  let void_function = expect_function(module.add_function("v", void_type_value));
  let void_entry = expect_block(void_function.append_basic_block("entry"));
  let parameter = expect_parameter(function.param(0usize));
  let x = match parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter conversion must succeed"),
  };
  let mut builder = expect_builder(Builder::new(&module));
  let one = expect_int_value(builder.int_constant(i32_type, 1));
  let wide = expect_int_value(builder.int_constant(i64_type, 1));
  assert_error(
    expect_error(builder.build_add(x, one, "no_position")),
    ErrorKind::InvalidArgument,
    "builder has no insertion position",
  );
  let call_arguments = [x];
  assert_error(
    expect_error(builder.build_call(callee.as_value(), &call_arguments[..], "call")),
    ErrorKind::InvalidArgument,
    "builder has no insertion position",
  );
  assert_error(
    expect_error(builder.build_ret_void()),
    ErrorKind::InvalidArgument,
    "builder has no insertion position",
  );
  assert_error(
    expect_error(builder.build_br(second)),
    ErrorKind::InvalidArgument,
    "builder has no insertion position",
  );
  match builder.insertion_block() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("a new builder must stay unpositioned"),
    Result::Err(_) => panic("a new builder must report no position"),
  }
  expect_ok(builder.position_at_end(entry));
  expect_instruction(builder.build_ret(x));
  assert_error(
    expect_error(builder.build_add(x, one, "after_terminator")),
    ErrorKind::InvalidArgument,
    "basic block already has a terminator",
  );
  assert_error(
    expect_error(builder.build_call(callee.as_value(), &call_arguments[..], "call")),
    ErrorKind::InvalidArgument,
    "basic block already has a terminator",
  );
  assert_error(
    expect_error(builder.build_ret(x)),
    ErrorKind::InvalidArgument,
    "basic block already has a terminator",
  );
  assert_error(
    expect_error(builder.build_ret_void()),
    ErrorKind::InvalidArgument,
    "basic block already has a terminator",
  );
  assert_error(
    expect_error(builder.position_at_end(entry)),
    ErrorKind::InvalidArgument,
    "basic block already has a terminator",
  );
  match builder.insertion_block() {
    Result::Ok(Option::Some(block)) => assert(block.is_same(entry)),
    Result::Ok(Option::None) => panic("a failed position request must preserve the old position"),
    Result::Err(_) => panic("a failed position request must preserve a valid position"),
  }
  expect_ok(builder.clear_insertion_point());
  match builder.insertion_block() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("clear_insertion_point must clear the position"),
    Result::Err(_) => panic("clear_insertion_point must clear the position"),
  }
  assert_error(
    expect_error(builder.build_ret(x)),
    ErrorKind::InvalidArgument,
    "builder has no insertion position",
  );
  expect_ok(builder.position_at_end(second));
  assert_error(
    expect_error(builder.build_ret_void()),
    ErrorKind::InvalidArgument,
    "function return type is not void",
  );
  assert_error(
    expect_error(builder.build_ret(wide)),
    ErrorKind::InvalidArgument,
    "return value type does not match function return type",
  );
  expect_ok(builder.position_at_end(void_entry));
  assert_error(
    expect_error(builder.build_ret(one)),
    ErrorKind::InvalidArgument,
    "function return type is void; use build_ret_void",
  );
  expect_instruction(builder.build_ret_void());
  assert_error(
    expect_error(builder.position_at_end(void_entry)),
    ErrorKind::InvalidArgument,
    "basic block already has a terminator",
  );
}

@test
func builder_rejects_operand_branch_and_call_mismatches() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-type-errors"));
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let i1_type = expect_type(context.int1_type());
  let void_type = expect_type(context.void_type());
  let params = [i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let pair_params = [i32_type, i32_type];
  let pair_type = expect_type(context.function_type(i32_type, &pair_params[..], false));
  let void_params = [i32_type];
  let void_call_type = expect_type(context.function_type(void_type, &void_params[..], false));
  let function = expect_function(module.add_function("f", function_type));
  let callee = expect_function(module.add_function("single", function_type));
  let pair_callee = expect_function(module.add_function("pair", pair_type));
  let void_callee = expect_function(module.add_function("sink", void_call_type));
  let other_function = expect_function(module.add_function("other", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let second = expect_block(function.append_basic_block("second"));
  let other_block = expect_block(other_function.append_basic_block("entry"));
  let parameter = expect_parameter(function.param(0usize));
  let x = match parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter conversion must succeed"),
  };
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let one = expect_int_value(builder.int_constant(i32_type, 1));
  let wide = expect_int_value(builder.int_constant(i64_type, 2));
  let condition = expect_int_value(builder.int_constant(i1_type, 1));
  assert_error(
    expect_error(builder.build_add(x, wide, "mismatch")),
    ErrorKind::InvalidArgument,
    "integer operands must have the same type",
  );
  let nul_add = expect_error(builder.build_add(x, one, "bad\u{0}name"));
  assert(nul_add.kind() == ErrorKind::NulInString);
  assert_error(
    expect_error(builder.build_condbr(x, second, second)),
    ErrorKind::InvalidArgument,
    "condition must be an i1 integer value",
  );
  assert_error(
    expect_error(builder.build_br(other_block)),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );
  assert_error(
    expect_error(builder.build_condbr(condition, second, other_block)),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );
  assert_error(
    expect_error(builder.build_condbr(condition, other_block, second)),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );
  let one_argument = [x];
  let two_arguments = [x, one];
  let wrong_count = expect_error(builder.build_call(
    callee.as_value(),
    &two_arguments[..],
    "wrong_count",
  ));
  assert_error(
    wrong_count,
    ErrorKind::InvalidArgument,
    "call argument count does not match function signature",
  );
  let wrong_first = [wide];
  assert_error(
    expect_error(builder.build_call(callee.as_value(), &wrong_first[..], "wrong_first")),
    ErrorKind::InvalidArgument,
    "call argument 0 type does not match function parameter type",
  );
  let wrong_second = [x, wide];
  assert_error(
    expect_error(builder.build_call(pair_callee.as_value(), &wrong_second[..], "wrong_second")),
    ErrorKind::InvalidArgument,
    "call argument 1 type does not match function parameter type",
  );
  let nul_call = expect_error(builder.build_call(
    callee.as_value(),
    &one_argument[..],
    "bad\u{0}name",
  ));
  assert(nul_call.kind() == ErrorKind::NulInString);
  assert_error(
    expect_error(builder.build_call(
      void_callee.as_value(),
      &one_argument[..],
      "void_name",
    )),
    ErrorKind::InvalidArgument,
    "void call cannot have a name",
  );
  expect_instruction(builder.build_call(void_callee.as_value(), &one_argument[..], ""));
  expect_instruction(builder.build_ret(x));
}

@test
func builder_rejects_cross_module_blocks_values_instructions_and_calls() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-owner-errors"));
  let other_module = expect_module(Module::new(&context, "builder-other-module"));
  let i32_type = expect_type(context.int32_type());
  let i1_type = expect_type(context.int1_type());
  let params = [i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("f", function_type));
  let callee = expect_function(module.add_function("callee", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let second = expect_block(function.append_basic_block("second"));
  let foreign_function = expect_function(other_module.add_function("foreign", function_type));
  let foreign_block = expect_block(foreign_function.append_basic_block("entry"));
  let foreign_parameter = expect_parameter(foreign_function.param(0usize));
  let foreign_value = match foreign_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign parameter conversion must succeed"),
  };
  let parameter = expect_parameter(function.param(0usize));
  let x = match parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter conversion must succeed"),
  };
  let mut other_builder = expect_builder(Builder::new(&other_module));
  expect_ok(other_builder.position_at_end(foreign_block));
  let foreign_constant = expect_int_value(other_builder.int_constant(i32_type, 7));
  let foreign_ret = expect_instruction(other_builder.build_ret(foreign_constant));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let one = expect_int_value(builder.int_constant(i32_type, 1));
  let condition = expect_int_value(builder.int_constant(i1_type, 1));
  assert_error(
    expect_error(builder.position_at_end(foreign_block)),
    ErrorKind::WrongOwner,
    "basic block belongs to a different LLVM module",
  );
  match builder.insertion_block() {
    Result::Ok(Option::Some(block)) => assert(block.is_same(entry)),
    Result::Ok(Option::None) => panic("a failed cross-module position must preserve the old position"),
    Result::Err(_) => panic("a failed cross-module position must preserve a valid position"),
  }
  assert_error(
    expect_error(builder.position_before(foreign_ret)),
    ErrorKind::WrongOwner,
    "instruction belongs to a different LLVM module",
  );
  match builder.insertion_block() {
    Result::Ok(Option::Some(block)) => assert(block.is_same(entry)),
    Result::Ok(Option::None) => panic("a failed cross-module position_before must preserve the old position"),
    Result::Err(_) => panic("a failed cross-module position_before must preserve a valid position"),
  }
  assert_error(
    expect_error(builder.build_add(x, foreign_value, "cross_add")),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  assert_error(
    expect_error(builder.build_add(foreign_value, one, "cross_lhs")),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  assert_error(
    expect_error(builder.build_ret(foreign_value)),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  assert_error(
    expect_error(builder.build_br(foreign_block)),
    ErrorKind::WrongOwner,
    "basic block belongs to a different LLVM module",
  );
  assert_error(
    expect_error(builder.build_condbr(condition, foreign_block, second)),
    ErrorKind::WrongOwner,
    "basic block belongs to a different LLVM module",
  );
  assert_error(
    expect_error(builder.build_condbr(condition, second, foreign_block)),
    ErrorKind::WrongOwner,
    "basic block belongs to a different LLVM module",
  );
  assert_error(
    expect_error(builder.build_condbr(foreign_value, second, second)),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  let one_argument = [x];
  assert_error(
    expect_error(builder.build_call(
      foreign_function.as_value(),
      &one_argument[..],
      "cross_callee",
    )),
    ErrorKind::WrongOwner,
    "function value belongs to a different LLVM module",
  );
  let foreign_argument = [foreign_value];
  assert_error(
    expect_error(builder.build_call(
      callee.as_value(),
      &foreign_argument[..],
      "cross_argument",
    )),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  expect_instruction(builder.build_ret(x));
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("operation must succeed"),
  }
}
