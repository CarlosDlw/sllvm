// Integration tests for the public Builder success paths: positions,
// constants, arithmetic, branches, loops, calls, terminators, and lifecycle.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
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
func builder_builds_verified_function_returning_42() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-answer"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("answer", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  match builder.insertion_block() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("a new builder must stay unpositioned"),
    Result::Err(_) => panic("a new builder must report no position"),
  }
  expect_ok(builder.position_at_end(entry));
  match builder.insertion_block() {
    Result::Ok(Option::Some(block)) => assert(block.is_same(entry)),
    Result::Ok(Option::None) => panic("positioned builder must expose its insertion block"),
    Result::Err(_) => panic("positioned builder must keep a valid position"),
  }
  let forty_two = expect_int_value(builder.int_constant(i32_type, 42));
  let ret = expect_instruction(builder.build_ret(forty_two));
  let ret_type = expect_type(ret.value_type());
  assert_eq!(expect_string(ret_type.print_to_string()).as_str(), "void");
  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("define i32 @answer()"));
  assert(text.contains("entry:"));
  assert(text.contains("ret i32 42"));
}

@test
func builder_arithmetic_supports_parameters_and_all_operations() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-arithmetic"));
  let i32_type = expect_type(context.int32_type());
  let params = [i32_type, i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("arith", function_type));
  let lhs_parameter = expect_parameter(function.param(0usize));
  expect_ok(lhs_parameter.set_name("lhs"));
  let lhs = match lhs_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("lhs conversion must succeed"),
  };
  let rhs_parameter = expect_parameter(function.param(1usize));
  expect_ok(rhs_parameter.set_name("rhs"));
  let rhs = match rhs_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("rhs conversion must succeed"),
  };
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let add = expect_int_value(builder.build_add(lhs, rhs, "sum"));
  assert_eq!(expect_string(add.name()).as_str(), "sum");
  let sub = expect_int_value(builder.build_sub(lhs, rhs, "difference"));
  let mul = expect_int_value(builder.build_mul(lhs, rhs, "product"));
  let sdiv = expect_int_value(builder.build_sdiv(lhs, rhs, "signed_quotient"));
  let udiv = expect_int_value(builder.build_udiv(lhs, rhs, "unsigned_quotient"));
  let srem = expect_int_value(builder.build_srem(lhs, rhs, "signed_remainder"));
  let urem = expect_int_value(builder.build_urem(lhs, rhs, "unsigned_remainder"));
  assert_eq!(expect_string(sub.name()).as_str(), "difference");
  assert_eq!(expect_string(mul.name()).as_str(), "product");
  assert_eq!(expect_string(sdiv.name()).as_str(), "signed_quotient");
  assert_eq!(expect_string(udiv.name()).as_str(), "unsigned_quotient");
  assert_eq!(expect_string(srem.name()).as_str(), "signed_remainder");
  assert_eq!(expect_string(urem.name()).as_str(), "unsigned_remainder");
  expect_instruction(builder.build_ret(urem));
  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("add i32 %lhs, %rhs"));
  assert(text.contains("sub i32 %lhs, %rhs"));
  assert(text.contains("mul i32 %lhs, %rhs"));
  assert(text.contains("sdiv i32 %lhs, %rhs"));
  assert(text.contains("udiv i32 %lhs, %rhs"));
  assert(text.contains("srem i32 %lhs, %rhs"));
  assert(text.contains("urem i32 %lhs, %rhs"));
  assert(text.contains("ret i32 %unsigned_remainder"));
}

@test
func builder_branches_loops_and_cross_block_values_verify() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-branches"));
  let i32_type = expect_type(context.int32_type());
  let i1_type = expect_type(context.int1_type());
  let void_type = expect_type(context.void_type());

  let cond_params = [i1_type, i32_type];
  let conditional_type = expect_type(context.function_type(i32_type, &cond_params[..], false));
  let conditional = expect_function(module.add_function("choose", conditional_type));
  let condition_parameter = expect_parameter(conditional.param(0usize));
  expect_ok(condition_parameter.set_name("cond"));
  let condition = match condition_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("condition conversion must succeed"),
  };
  let operand_parameter = expect_parameter(conditional.param(1usize));
  expect_ok(operand_parameter.set_name("x"));
  let operand = match operand_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("branch operand conversion must succeed"),
  };
  let entry = expect_block(conditional.append_basic_block("entry"));
  let then_block = expect_block(conditional.append_basic_block("then"));
  let else_block = expect_block(conditional.append_basic_block("else"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let one = expect_int_value(builder.int_constant(i32_type, 1));
  let zero = expect_int_value(builder.int_constant(i32_type, 0));
  let sum = expect_int_value(builder.build_add(operand, one, "sum"));
  expect_instruction(builder.build_condbr(condition, then_block, else_block));
  expect_ok(builder.position_at_end(then_block));
  expect_instruction(builder.build_ret(sum));
  expect_ok(builder.position_at_end(else_block));
  expect_instruction(builder.build_ret(zero));

  let loop_params = [i1_type];
  let loop_type = expect_type(context.function_type(void_type, &loop_params[..], false));
  let loop_function = expect_function(module.add_function("spin", loop_type));
  let loop_parameter = expect_parameter(loop_function.param(0usize));
  expect_ok(loop_parameter.set_name("again"));
  let loop_condition = match loop_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("loop condition conversion must succeed"),
  };
  let loop_entry = expect_block(loop_function.append_basic_block("loop_entry"));
  let loop_body = expect_block(loop_function.append_basic_block("loop_body"));
  let loop_exit = expect_block(loop_function.append_basic_block("loop_exit"));
  expect_ok(builder.position_at_end(loop_entry));
  expect_instruction(builder.build_br(loop_body));
  expect_ok(builder.position_at_end(loop_body));
  expect_instruction(builder.build_condbr(loop_condition, loop_body, loop_exit));
  expect_ok(builder.position_at_end(loop_exit));
  expect_instruction(builder.build_ret_void());

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("br i1 %cond, label %then, label %else"));
  assert(text.contains("then:"));
  assert(text.contains("else:"));
  assert(text.contains("%sum = add i32 %x, 1"));
  assert(text.contains("ret i32 %sum"));
  assert(text.contains("br label %loop_body"));
  assert(text.contains("br i1 %again, label %loop_body, label %loop_exit"));
  assert(text.contains("ret void"));
}

@test
func builder_calls_build_direct_fixed_and_vararg_calls() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-calls"));
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let void_type = expect_type(context.void_type());

  let pair_params = [i32_type, i32_type];
  let pair_type = expect_type(context.function_type(i32_type, &pair_params[..], false));
  let callee = expect_function(module.add_function("add_pair", pair_type));
  let one_param = [i32_type];
  let caller_type = expect_type(context.function_type(i32_type, &one_param[..], false));
  let caller = expect_function(module.add_function("call_pair", caller_type));
  let caller_parameter = expect_parameter(caller.param(0usize));
  expect_ok(caller_parameter.set_name("x"));
  let x = match caller_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("call argument conversion must succeed"),
  };
  let entry = expect_block(caller.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let five = expect_int_value(builder.int_constant(i32_type, 5));
  let pair_arguments = [x, five];
  let call = expect_instruction(builder.build_call(
    callee.as_value(),
    &pair_arguments[..],
    "pair",
  ));
  let pair_result = match call.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer call result conversion must succeed"),
  };
  expect_instruction(builder.build_ret(pair_result));

  let void_type_params = [i32_type];
  let sink_type = expect_type(context.function_type(void_type, &void_type_params[..], false));
  let sink = expect_function(module.add_function("sink", sink_type));
  let sink_caller = expect_function(module.add_function("call_sink", sink_type));
  let sink_parameter = expect_parameter(sink_caller.param(0usize));
  expect_ok(sink_parameter.set_name("value"));
  let sink_value = match sink_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void call argument conversion must succeed"),
  };
  let sink_entry = expect_block(sink_caller.append_basic_block("entry"));
  expect_ok(builder.position_at_end(sink_entry));
  let sink_arguments = [sink_value];
  let sink_call = expect_instruction(builder.build_call(
    sink.as_value(),
    &sink_arguments[..],
    "",
  ));
  let sink_result_type = expect_type(sink_call.value_type());
  assert(sink_result_type.is_same(void_type));
  expect_instruction(builder.build_ret_void());

  let variadic_type = expect_type(context.function_type(i32_type, &one_param[..], true));
  let variadic = expect_function(module.add_function("variadic", variadic_type));
  let variadic_caller = expect_function(module.add_function("call_variadic", caller_type));
  let variadic_parameter = expect_parameter(variadic_caller.param(0usize));
  expect_ok(variadic_parameter.set_name("first"));
  let first = match variadic_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("vararg fixed argument conversion must succeed"),
  };
  let variadic_entry = expect_block(variadic_caller.append_basic_block("entry"));
  expect_ok(builder.position_at_end(variadic_entry));
  let wide = expect_int_value(builder.int_constant(i64_type, 7));
  let variadic_arguments = [first, wide];
  let variadic_call = expect_instruction(builder.build_call(
    variadic.as_value(),
    &variadic_arguments[..],
    "varied",
  ));
  let variadic_result = match variadic_call.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("vararg call result conversion must succeed"),
  };
  expect_instruction(builder.build_ret(variadic_result));

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("%pair = call i32 @add_pair(i32 %x, i32 5)"));
  assert(text.contains("call void @sink(i32 %value)"));
  assert(text.contains("%varied = call i32 (i32, ...) @variadic(i32 %first, i64 7)"));
}

@test
func builder_position_before_clear_unreachable_and_lifecycle_work() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-position"));
  let i32_type = expect_type(context.int32_type());
  let params = [i32_type];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("offset", function_type));
  let offset_parameter = expect_parameter(function.param(0usize));
  expect_ok(offset_parameter.set_name("x"));
  let x = match offset_parameter.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("offset parameter conversion must succeed"),
  };
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let one = expect_int_value(builder.int_constant(i32_type, 1));
  let ret = expect_instruction(builder.build_ret(x));
  expect_ok(builder.position_before(ret));
  match builder.insertion_block() {
    Result::Ok(Option::Some(block)) => assert(block.is_same(entry)),
    Result::Ok(Option::None) => panic("position_before must keep a live insertion block"),
    Result::Err(_) => panic("position_before must keep a valid position"),
  }
  let offset = expect_int_value(builder.build_add(x, one, "offset"));
  assert_eq!(expect_string(offset.name()).as_str(), "offset");
  let second = expect_int_value(builder.build_add(offset, one, "twice"));
  assert_eq!(expect_string(second.name()).as_str(), "twice");
  let ir = expect_ir(&module);
  let text = ir.as_str();
  let first_add = match text.find("%offset = add i32 %x, 1") {
    Option::Some(index) => index,
    Option::None => panic("the first inserted add must be printed"),
  };
  let second_add = match text.find("%twice = add i32 %offset, 1") {
    Option::Some(index) => index,
    Option::None => panic("the second inserted add must be printed"),
  };
  let ret_position = match text.find("ret i32 %x") {
    Option::Some(index) => index,
    Option::None => panic("the return instruction must be printed"),
  };
  assert(first_add < second_add);
  assert(second_add < ret_position);

  expect_ok(builder.clear_insertion_point());
  match builder.insertion_block() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("cleared builder must report no position"),
    Result::Err(_) => panic("cleared builder must report no position"),
  }

  let void_type = expect_type(context.void_type());
  let no_params: [Type; 0] = [];
  let dead_type = expect_type(context.function_type(void_type, &no_params[..], false));
  let dead = expect_function(module.add_function("dead", dead_type));
  let dead_entry = expect_block(dead.append_basic_block("entry"));
  expect_ok(builder.position_at_end(dead_entry));
  let unreachable = expect_instruction(builder.build_unreachable());
  let dead_type_result = expect_type(unreachable.value_type());
  assert(dead_type_result.is_same(void_type));
  let dead_ir = expect_ir(&module);
  assert(dead_ir.as_str().contains("unreachable"));

  let mut iteration = 0usize;
  while iteration < 16usize {
    let loop_context = expect_context(Context::new());
    let loop_module = expect_module(Module::new(&loop_context, "builder-lifecycle"));
    let loop_i32 = expect_type(loop_context.int32_type());
    let loop_params: [Type; 0] = [];
    let loop_function_type = expect_type(
      loop_context.function_type(loop_i32, &loop_params[..], false),
    );
    let loop_function = expect_function(loop_module.add_function("value", loop_function_type));
    let loop_entry = expect_block(loop_function.append_basic_block("entry"));
    let mut loop_builder = expect_builder(Builder::new(&loop_module));
    expect_ok(loop_builder.position_at_end(loop_entry));
    let loop_constant = expect_int_value(loop_builder.int_constant(loop_i32, 42));
    expect_instruction(loop_builder.build_ret(loop_constant));
    match loop_module.verify() {
      Result::Ok(_) => {}
      Result::Err(_) => panic("lifecycle module must verify"),
    }
    iteration += 1usize;
  }
}
