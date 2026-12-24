// Integration tests for extended terminators: switch, indirectbr, invoke,
// landingpad, resume, and callbr, with validation errors and verified IR.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::ConstantValue;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::InlineAsmDialect;
use sllvm::InlineAsmValue;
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

func expect_inline_asm<'ctx>(
  result: Result<InlineAsmValue<'ctx>, Error>,
) -> InlineAsmValue<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("inline assembly creation must succeed"),
  }
}

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("operation must succeed"),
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
func switch_and_indirectbr_build_and_reject_invalid_inputs() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-switch-indirectbr"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let pointer_type = expect_type(context.pointer_type());
  let switch_params = [i32_type];
  let switch_type = expect_type(
    context.function_type(void_type, &switch_params[..], false),
  );
  let switch_fn = expect_function(module.add_function("switch_fn", switch_type));
  let condition = match expect_parameter(switch_fn.param(0usize)).as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("condition conversion must succeed"),
  };
  let entry = expect_block(switch_fn.append_basic_block("entry"));
  let default_block = expect_block(switch_fn.append_basic_block("default"));
  let zero_block = expect_block(switch_fn.append_basic_block("zero"));
  let one_block = expect_block(switch_fn.append_basic_block("one"));
  let other_params = [i32_type];
  let other_type = expect_type(
    context.function_type(void_type, &other_params[..], false),
  );
  let other_fn = expect_function(module.add_function("other_fn", other_type));
  let other_block = expect_block(other_fn.append_basic_block("other_entry"));

  let ptr_params = [pointer_type, i32_type];
  let ibr_type = expect_type(
    context.function_type(void_type, &ptr_params[..], false),
  );
  let ibr_fn = expect_function(module.add_function("ibr_fn", ibr_type));
  let addr = expect_value(
    expect_parameter(ibr_fn.param(0usize)).to_value(),
  );
  let int_param = expect_parameter(ibr_fn.param(1usize));
  let int_value = match int_param.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("int conversion must succeed"),
  };
  let ibr_entry = expect_block(ibr_fn.append_basic_block("entry"));
  let dest_one = expect_block(ibr_fn.append_basic_block("dest_one"));
  let dest_two = expect_block(ibr_fn.append_basic_block("dest_two"));
  let ibr_other_fn = expect_function(module.add_function("ibr_other", switch_type));
  let ibr_other_block = expect_block(ibr_other_fn.append_basic_block("other"));

  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let zero = expect_value(builder.int_constant(i32_type, 0));
  let one = expect_value(builder.int_constant(i32_type, 1));
  let wide = expect_value(builder.int_constant(i64_type, 1));
  let empty_values: [IntValue; 0] = [];
  let empty_blocks: [BasicBlock; 0] = [];

  assert_error(
    expect_error(builder.build_switch(condition, default_block, &empty_values[..], &empty_blocks[..])),
    ErrorKind::InvalidArgument,
    "switch requires at least one case",
  );
  let one_value = [zero];
  let two_blocks = [zero_block, one_block];
  assert_error(
    expect_error(builder.build_switch(condition, default_block, &one_value[..], &two_blocks[..])),
    ErrorKind::InvalidArgument,
    "switch case values and destinations must have the same length",
  );
  let nonconstant_values = [condition];
  let single_block = [zero_block];
  assert_error(
    expect_error(builder.build_switch(condition, default_block, &nonconstant_values[..], &single_block[..])),
    ErrorKind::InvalidArgument,
    "switch case value must be an integer constant",
  );
  let duplicate_values = [zero, zero];
  let duplicate_blocks = [zero_block, one_block];
  assert_error(
    expect_error(builder.build_switch(condition, default_block, &duplicate_values[..], &duplicate_blocks[..])),
    ErrorKind::InvalidArgument,
    "switch case values must be distinct",
  );
  let wrong_type_values = [wide];
  assert_error(
    expect_error(builder.build_switch(condition, default_block, &wrong_type_values[..], &single_block[..])),
    ErrorKind::InvalidArgument,
    "switch case value type must match condition type",
  );
  let cross_blocks = [other_block];
  assert_error(
    expect_error(builder.build_switch(condition, default_block, &one_value[..], &cross_blocks[..])),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );

  let case_values = [zero, one];
  let case_blocks = [zero_block, one_block];
  expect_value(builder.build_switch(condition, default_block, &case_values[..], &case_blocks[..]));
  expect_ok(builder.position_at_end(default_block));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("default ret must succeed"),
  }
  expect_ok(builder.position_at_end(zero_block));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("zero ret must succeed"),
  }
  expect_ok(builder.position_at_end(one_block));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("one ret must succeed"),
  }
  expect_ok(builder.position_at_end(other_block));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("other ret must succeed"),
  }

  // indirectbr success and errors.
  expect_ok(builder.position_at_end(ibr_entry));
  assert_error(
    expect_error(builder.build_indirectbr(expect_value(int_value.to_value()), &single_block[..])),
    ErrorKind::InvalidArgument,
    "indirectbr address must be a pointer value",
  );
  let empty_destinations: [BasicBlock; 0] = [];
  assert_error(
    expect_error(builder.build_indirectbr(addr, &empty_destinations[..])),
    ErrorKind::InvalidArgument,
    "indirectbr requires at least one destination",
  );
  let duplicate_destinations = [dest_one, dest_one];
  assert_error(
    expect_error(builder.build_indirectbr(addr, &duplicate_destinations[..])),
    ErrorKind::InvalidArgument,
    "indirectbr destinations must be distinct",
  );
  let cross_destinations = [ibr_other_block];
  assert_error(
    expect_error(builder.build_indirectbr(addr, &cross_destinations[..])),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );
  let destinations = [dest_one, dest_two];
  expect_value(builder.build_indirectbr(addr, &destinations[..]));
  expect_ok(builder.position_at_end(dest_one));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("dest one ret must succeed"),
  }
  expect_ok(builder.position_at_end(dest_two));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("dest two ret must succeed"),
  }
  expect_ok(builder.position_at_end(ibr_other_block));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ibr other ret must succeed"),
  }

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("switch i32"));
  assert(text.contains("i32 0, label %zero"));
  assert(text.contains("i32 1, label %one"));
  assert(text.contains("indirectbr ptr"));
  assert(text.contains("label %dest_one"));
  assert(text.contains("label %dest_two"));
}

@test
func invoke_landingpad_resume_build_verified_eh() {
  let context = expect_context(Context::new());
  let other_context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-eh"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let pointer_type = expect_type(context.pointer_type());
  let no_params: [Type; 0] = [];
  let void_fn_type = expect_type(context.function_type(void_type, &no_params[..], false));
  let i32_fn_type = expect_type(context.function_type(i32_type, &no_params[..], false));
  let i32_params = [i32_type];
  let i32_arg_fn_type = expect_type(context.function_type(void_type, &i32_params[..], false));
  let callee = expect_function(module.add_function("g", void_fn_type));
  let arg_callee = expect_function(module.add_function("g_arg", i32_arg_fn_type));
  let pers = expect_function(module.add_function("pers", i32_fn_type));
  let f = expect_function(module.add_function("f", void_fn_type));
  let f_entry = expect_block(f.append_basic_block("entry"));
  let f_then = expect_block(f.append_basic_block("then"));
  let f_catch = expect_block(f.append_basic_block("catch"));
  expect_ok(f.set_personality(pers.as_value()));

  let rv = expect_function(module.add_function("rv", void_fn_type));
  let rv_entry = expect_block(rv.append_basic_block("entry"));
  expect_ok(rv.set_personality(pers.as_value()));

  let no_pers = expect_function(module.add_function("no_pers", void_fn_type));
  let no_pers_entry = expect_block(no_pers.append_basic_block("entry"));

  let other_fn = expect_function(module.add_function("foreign", void_fn_type));
  let foreign_entry = expect_block(other_fn.append_basic_block("entry"));

  let fields = [pointer_type, i32_type];
  let landingpad_type = expect_type(context.struct_type(&fields[..], false));
  let null_pointer = expect_value(context.const_pointer_null(pointer_type));
  let bad_clause_value = expect_value(context.const_int(i32_type, 1u64, false));
  let foreign_pointer_type = expect_type(other_context.pointer_type());
  let foreign_clause = expect_value(other_context.const_pointer_null(foreign_pointer_type));

  let mut builder = expect_builder(Builder::new(&module));
  let empty_args: [IntValue; 0] = [];
  let constant_one = expect_value(builder.int_constant(i64_type, 1));
  let resume_value = expect_value(constant_one.to_value());

  // Invoke errors are validated before a terminator is emitted.
  expect_ok(builder.position_at_end(f_entry));
  assert_error(
    expect_error(builder.build_invoke(
      callee.as_value(),
      &empty_args[..],
      f_then,
      f_then,
      "",
    )),
    ErrorKind::InvalidArgument,
    "invoke then and catch destinations must be different",
  );
  assert_error(
    expect_error(builder.build_invoke(
      callee.as_value(),
      &empty_args[..],
      f_then,
      foreign_entry,
      "",
    )),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );
  assert_error(
    expect_error(builder.build_invoke(
      callee.as_value(),
      &empty_args[..],
      f_then,
      f_catch,
      "named",
    )),
    ErrorKind::InvalidArgument,
    "void call cannot have a name",
  );
  let one_arg = [constant_one];
  assert_error(
    expect_error(builder.build_invoke(
      arg_callee.as_value(),
      &empty_args[..],
      f_then,
      f_catch,
      "",
    )),
    ErrorKind::InvalidArgument,
    "call argument count does not match function signature",
  );
  assert_error(
    expect_error(builder.build_invoke(
      arg_callee.as_value(),
      &one_arg[..],
      f_then,
      f_catch,
      "",
    )),
    ErrorKind::InvalidArgument,
    "call argument 0 type does not match function parameter type",
  );
  expect_value(builder.build_invoke(callee.as_value(), &empty_args[..], f_then, f_catch, ""));
  expect_ok(builder.position_at_end(f_then));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("then ret must succeed"),
  }

  // Landingpad and resume error paths.
  expect_ok(builder.position_at_end(f_catch));
  let empty_clauses: [ConstantValue; 0] = [];
  assert_error(
    expect_error(builder.build_landingpad(
      i32_type,
      true,
      &empty_clauses[..],
      "bad_lp",
    )),
    ErrorKind::InvalidArgument,
    "landingpad result type must be a struct type",
  );
  assert_error(
    expect_error(builder.build_landingpad(
      landingpad_type,
      false,
      &empty_clauses[..],
      "bad_lp",
    )),
    ErrorKind::InvalidArgument,
    "landingpad requires cleanup or at least one clause",
  );
  let bad_clauses = [bad_clause_value];
  assert_error(
    expect_error(builder.build_landingpad(
      landingpad_type,
      true,
      &bad_clauses[..],
      "bad_lp",
    )),
    ErrorKind::InvalidArgument,
    "landingpad clause must be a pointer or array constant",
  );
  let foreign_clauses = [foreign_clause];
  assert_error(
    expect_error(builder.build_landingpad(
      landingpad_type,
      true,
      &foreign_clauses[..],
      "bad_lp",
    )),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM context",
  );
  let clauses = [null_pointer];
  let landingpad = expect_value(builder.build_landingpad(
    landingpad_type,
    true,
    &clauses[..],
    "lp",
  ));
  expect_value(builder.build_resume(landingpad));

  // Resume rejects void values in a function with a personality.
  expect_ok(builder.position_at_end(rv_entry));
  let rv_call = match builder.build_call(callee.as_value(), &empty_args[..], "") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("rv call must succeed"),
  };
  let rv_void = expect_value(rv_call.to_value());
  assert_error(
    expect_error(builder.build_resume(rv_void)),
    ErrorKind::InvalidArgument,
    "resume requires a non-void value",
  );
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("rv ret must succeed"),
  }

  // Functions without a personality reject landingpad and resume before LLVM.
  expect_ok(builder.position_at_end(no_pers_entry));
  assert_error(
    expect_error(builder.build_landingpad(
      landingpad_type,
      true,
      &empty_clauses[..],
      "bad_lp",
    )),
    ErrorKind::InvalidArgument,
    "landingpad requires a function personality",
  );
  assert_error(
    expect_error(builder.build_resume(resume_value)),
    ErrorKind::InvalidArgument,
    "resume requires a function personality",
  );
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("no_pers ret must succeed"),
  }
  expect_ok(builder.position_at_end(foreign_entry));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("foreign ret must succeed"),
  }

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("invoke void @g()"));
  assert(text.contains("landingpad { ptr, i32 }"));
  assert(text.contains("cleanup"));
  assert(text.contains("catch ptr null"));
  assert(text.contains("resume { ptr, i32 }"));
  assert(text.contains("personality ptr @pers"));
}

@test
func callbr_inline_asm_builds_and_rejects_invalid_inputs() {
  let context = expect_context(Context::new());
  let other_context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-callbr"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let no_params: [Type; 0] = [];
  let void_fn_type = expect_type(context.function_type(void_type, &no_params[..], false));
  let i32_params = [i32_type];
  let one_arg_fn_type = expect_type(context.function_type(void_type, &i32_params[..], false));
  let function = expect_function(module.add_function("use_callbr", void_fn_type));
  let ordinary = expect_function(module.add_function("ordinary", void_fn_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let default_block = expect_block(function.append_basic_block("default"));
  let indirect_block = expect_block(function.append_basic_block("indirect"));
  let other_fn = expect_function(module.add_function("other_cbr", void_fn_type));
  let other_entry = expect_block(other_fn.append_basic_block("entry"));

  let asm_value = expect_inline_asm(context.inline_asm(
    void_fn_type,
    "",
    "!i",
    true,
    false,
    InlineAsmDialect::Att,
    false,
  ));
  let no_label_asm = expect_inline_asm(context.inline_asm(
    void_fn_type,
    "",
    "",
    true,
    false,
    InlineAsmDialect::Att,
    false,
  ));
  let typed_asm = expect_inline_asm(context.inline_asm(
    one_arg_fn_type,
    "",
    "!i",
    true,
    false,
    InlineAsmDialect::Att,
    false,
  ));
  let foreign_void = expect_type(other_context.void_type());
  let foreign_no_params: [Type; 0] = [];
  let foreign_fn_type = expect_type(other_context.function_type(
    foreign_void,
    &foreign_no_params[..],
    false,
  ));
  let foreign_asm = expect_inline_asm(other_context.inline_asm(
    foreign_fn_type,
    "",
    "!i",
    true,
    false,
    InlineAsmDialect::Att,
    false,
  ));

  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let empty_args: [IntValue; 0] = [];
  let one_indirect = [indirect_block];

  assert_error(
    expect_error(builder.build_callbr(
      ordinary.as_value(),
      &empty_args[..],
      default_block,
      &one_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "callbr callee must be inline assembly or an LLVM intrinsic",
  );
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      no_label_asm,
      &empty_args[..],
      default_block,
      &one_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "callbr inline assembly requires a label constraint",
  );
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      foreign_asm,
      &empty_args[..],
      default_block,
      &one_indirect[..],
      "",
    )),
    ErrorKind::WrongOwner,
    "inline assembly belongs to a different LLVM context",
  );
  let empty_destinations: [BasicBlock; 0] = [];
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      asm_value,
      &empty_args[..],
      default_block,
      &empty_destinations[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "callbr requires at least one indirect destination",
  );
  let duplicate_default = [default_block];
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      asm_value,
      &empty_args[..],
      default_block,
      &duplicate_default[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "callbr destinations must be distinct",
  );
  let duplicate_indirect = [indirect_block, indirect_block];
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      asm_value,
      &empty_args[..],
      default_block,
      &duplicate_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "callbr destinations must be distinct",
  );
  let cross_destination = [other_entry];
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      asm_value,
      &empty_args[..],
      default_block,
      &cross_destination[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      asm_value,
      &empty_args[..],
      default_block,
      &one_indirect[..],
      "named",
    )),
    ErrorKind::InvalidArgument,
    "void call cannot have a name",
  );
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      typed_asm,
      &empty_args[..],
      default_block,
      &one_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "call argument count does not match function signature",
  );
  let wide = expect_value(builder.int_constant(i64_type, 1));
  let wrong_typed_args = [wide];
  assert_error(
    expect_error(builder.build_callbr_inline_asm(
      typed_asm,
      &wrong_typed_args[..],
      default_block,
      &one_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "call argument 0 type does not match function parameter type",
  );

  expect_value(builder.build_callbr_inline_asm(
    asm_value,
    &empty_args[..],
    default_block,
    &one_indirect[..],
    "",
  ));
  expect_ok(builder.position_at_end(default_block));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("default ret must succeed"),
  }
  expect_ok(builder.position_at_end(indirect_block));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("indirect ret must succeed"),
  }
  expect_ok(builder.position_at_end(other_entry));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("other ret must succeed"),
  }

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("callbr void asm"));
  assert(text.contains("to label %default"));
  assert(text.contains("label %indirect"));
}
