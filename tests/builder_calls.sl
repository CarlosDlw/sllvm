// Integration tests for generic value-argument calls, indirect calls, invokes,
// and callbr with inline assembly.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::ConstantValue;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::InlineAsmDialect;
use sllvm::InlineAsmValue;
use sllvm::Module;
use sllvm::Opcode;
use sllvm::Parameter;
use sllvm::Type;
use sllvm::Value;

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

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => match error.message() {
      Option::Some(message) => panic(message),
      Option::None => panic("operation must succeed"),
    },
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
func generic_call_invoke_and_callbr_builders_emit_verified_ir() {
  let context = expect_context(Context::new());
  let other_module = expect_module(Module::new(&context, "calls-other"));
  let module = expect_module(Module::new(&context, "builder-calls"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let ptr_type = expect_type(context.pointer_type());
  let no_types: [Type; 0] = [];
  let void_function_type = expect_type(
    context.function_type(void_type, &no_types[..], false),
  );
  let i32_params = [i32_type];
  let callee_type = expect_type(
    context.function_type(i32_type, &i32_params[..], false),
  );
  let vararg_type = expect_type(
    context.function_type(i32_type, &i32_params[..], true),
  );
  let callee = expect_function(module.add_function("callee", callee_type));
  let void_fn = expect_function(module.add_function("void_fn", void_function_type));
  let vararg_fn = expect_function(module.add_function("vararg", vararg_type));
  let pers = expect_function(module.add_function("pers", callee_type));
  let foreign = expect_function(other_module.add_function("foreign", callee_type));

  let main_params = [ptr_type, i32_type];
  let main_type = expect_type(
    context.function_type(void_type, &main_params[..], false),
  );
  let main = expect_function(module.add_function("main", main_type));
  let entry = expect_block(main.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  let ptr_value = expect_value(expect_parameter(main.param(0usize)).to_value());
  let x = expect_value(expect_parameter(main.param(1usize)).as_int_value());
  let x_value = expect_value(x.to_value());
  let no_values: [Value; 0] = [];

  let direct = expect_value(
    builder.build_call_with_values(callee.as_value(), &[x_value][..], "direct"),
  );
  assert!(expect_value(direct.opcode()) == Opcode::Call);
  assert_eq!(expect_value(direct.name()).as_str(), "direct");
  let direct_type = expect_value(direct.value_type());
  assert!(direct_type.is_same(i32_type));

  let empty_call = expect_value(
    builder.build_call_with_values(void_fn.as_value(), &no_values[..], ""),
  );
  assert!(expect_value(empty_call.opcode()) == Opcode::Call);
  assert_error(
    expect_error(builder.build_call_with_values(callee.as_value(), &no_values[..], "bad")),
    ErrorKind::InvalidArgument,
    "call argument count does not match function signature",
  );
  assert_error(
    expect_error(builder.build_call_with_values(
      callee.as_value(),
      &[ptr_value][..],
      "bad",
    )),
    ErrorKind::InvalidArgument,
    "call argument 0 type does not match function parameter type",
  );
  assert_error(
    expect_error(builder.build_call_with_values(
      void_fn.as_value(),
      &no_values[..],
      "named",
    )),
    ErrorKind::InvalidArgument,
    "void call cannot have a name",
  );
  assert_error(
    expect_error(builder.build_call_with_values(
      foreign.as_value(),
      &[x_value][..],
      "bad",
    )),
    ErrorKind::WrongOwner,
    "function value belongs to a different LLVM module",
  );
  let foreign_value = expect_value(foreign.as_value().to_value());
  assert_error(
    expect_error(builder.build_call_with_values(
      callee.as_value(),
      &[foreign_value][..],
      "bad",
    )),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  let vararg_args = [x_value, ptr_value];
  let vararg_call = expect_value(
    builder.build_call_with_values(vararg_fn.as_value(), &vararg_args[..], "var"),
  );
  assert!(expect_value(vararg_call.opcode()) == Opcode::Call);

  let indirect = expect_value(
    builder.build_indirect_call(callee_type, ptr_value, &[x_value][..], "indirect"),
  );
  assert!(expect_value(indirect.opcode()) == Opcode::Call);
  assert_error(
    expect_error(builder.build_indirect_call(
      i32_type,
      ptr_value,
      &[x_value][..],
      "bad",
    )),
    ErrorKind::InvalidArgument,
    "indirect call requires a function type",
  );
  assert_error(
    expect_error(builder.build_indirect_call(
      callee_type,
      x_value,
      &[x_value][..],
      "bad",
    )),
    ErrorKind::InvalidArgument,
    "indirect call callee must be a pointer value",
  );
  assert_error(
    expect_error(builder.build_indirect_call(
      callee_type,
      ptr_value,
      &no_values[..],
      "bad",
    )),
    ErrorKind::InvalidArgument,
    "call argument count does not match function signature",
  );

  expect_value(builder.build_ret_void());

  let asm_params = [ptr_type];
  let asm_type = expect_type(
    context.function_type(void_type, &asm_params[..], false),
  );
  let asm = expect_inline_asm(context.inline_asm(
    asm_type,
    "",
    "r,!i",
    true,
    false,
    InlineAsmDialect::Att,
    false,
  ));
  let no_label_asm = expect_inline_asm(context.inline_asm(
    asm_type,
    "",
    "r",
    true,
    false,
    InlineAsmDialect::Att,
    false,
  ));
  let callbr_params = [ptr_type];
  let callbr_type = expect_type(
    context.function_type(void_type, &callbr_params[..], false),
  );
  let callbr_fn = expect_function(module.add_function("use_callbr", callbr_type));
  let callbr_entry = expect_block(callbr_fn.append_basic_block("entry"));
  let callbr_default = expect_block(callbr_fn.append_basic_block("default"));
  let callbr_indirect = expect_block(callbr_fn.append_basic_block("indirect"));
  expect_ok(builder.position_at_end(callbr_entry));
  let callbr_ptr = expect_value(
    expect_parameter(callbr_fn.param(0usize)).to_value(),
  );
  let one_indirect = [callbr_indirect];
  assert_error(
    expect_error(builder.build_callbr_with_values(
      callee.as_value(),
      &[x_value][..],
      callbr_default,
      &one_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "callbr callee must be inline assembly or an LLVM intrinsic",
  );
  assert_error(
    expect_error(builder.build_callbr_inline_asm_with_values(
      no_label_asm,
      &[callbr_ptr][..],
      callbr_default,
      &one_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "callbr inline assembly requires a label constraint",
  );
  assert_error(
    expect_error(builder.build_callbr_inline_asm_with_values(
      asm,
      &no_values[..],
      callbr_default,
      &one_indirect[..],
      "",
    )),
    ErrorKind::InvalidArgument,
    "call argument count does not match function signature",
  );
  assert_error(
    expect_error(builder.build_callbr_inline_asm_with_values(
      asm,
      &[callbr_ptr][..],
      callbr_default,
      &one_indirect[..],
      "named",
    )),
    ErrorKind::InvalidArgument,
    "void call cannot have a name",
  );
  expect_value(builder.build_callbr_inline_asm_with_values(
    asm,
    &[callbr_ptr][..],
    callbr_default,
    &one_indirect[..],
    "",
  ));
  expect_ok(builder.position_at_end(callbr_default));
  expect_value(builder.build_ret_void());
  expect_ok(builder.position_at_end(callbr_indirect));
  expect_value(builder.build_ret_void());

  let landingpad_fields = [ptr_type, i32_type];
  let landingpad_type = expect_type(
    context.struct_type(&landingpad_fields[..], false),
  );
  let no_clauses: [ConstantValue; 0] = [];

  let eh_params = [i32_type];
  let eh_type = expect_type(
    context.function_type(void_type, &eh_params[..], false),
  );
  let eh_direct = expect_function(module.add_function("eh_direct", eh_type));
  let eh_entry = expect_block(eh_direct.append_basic_block("entry"));
  let eh_then = expect_block(eh_direct.append_basic_block("then"));
  let eh_catch = expect_block(eh_direct.append_basic_block("catch"));
  expect_ok(eh_direct.set_personality(pers.as_value()));
  expect_ok(builder.position_at_end(eh_entry));
  let eh_x = expect_value(expect_parameter(eh_direct.param(0usize)).to_value());
  assert_error(
    expect_error(builder.build_invoke_with_values(
      void_fn.as_value(),
      &no_values[..],
      eh_then,
      eh_then,
      "",
    )),
    ErrorKind::InvalidArgument,
    "invoke then and catch destinations must be different",
  );
  assert_error(
    expect_error(builder.build_invoke_with_values(
      void_fn.as_value(),
      &no_values[..],
      eh_then,
      callbr_default,
      "",
    )),
    ErrorKind::InvalidArgument,
    "branch destination must be in the same function",
  );
  assert_error(
    expect_error(builder.build_invoke_with_values(
      void_fn.as_value(),
      &no_values[..],
      eh_then,
      eh_catch,
      "named",
    )),
    ErrorKind::InvalidArgument,
    "void call cannot have a name",
  );
  let invoked = expect_value(builder.build_invoke_with_values(
    callee.as_value(),
    &[eh_x][..],
    eh_then,
    eh_catch,
    "invoked",
  ));
  assert!(expect_value(invoked.opcode()) == Opcode::Invoke);
  expect_ok(builder.position_at_end(eh_then));
  expect_value(builder.build_ret_void());
  expect_ok(builder.position_at_end(eh_catch));
  let landingpad = expect_value(builder.build_landingpad(
    landingpad_type,
    true,
    &no_clauses[..],
    "lp",
  ));
  expect_value(builder.build_resume(landingpad));

  let indirect_params = [ptr_type, i32_type];
  let indirect_type = expect_type(
    context.function_type(void_type, &indirect_params[..], false),
  );
  let eh_indirect = expect_function(
    module.add_function("eh_indirect", indirect_type),
  );
  let ind_entry = expect_block(eh_indirect.append_basic_block("entry"));
  let ind_then = expect_block(eh_indirect.append_basic_block("then"));
  let ind_catch = expect_block(eh_indirect.append_basic_block("catch"));
  expect_ok(eh_indirect.set_personality(pers.as_value()));
  expect_ok(builder.position_at_end(ind_entry));
  let ind_ptr = expect_value(
    expect_parameter(eh_indirect.param(0usize)).to_value(),
  );
  let ind_x = expect_value(
    expect_parameter(eh_indirect.param(1usize)).to_value(),
  );
  let ind_invoke = expect_value(builder.build_indirect_invoke(
    callee_type,
    ind_ptr,
    &[ind_x][..],
    ind_then,
    ind_catch,
    "indinv",
  ));
  assert!(expect_value(ind_invoke.opcode()) == Opcode::Invoke);
  expect_ok(builder.position_at_end(ind_then));
  expect_value(builder.build_ret_void());
  expect_ok(builder.position_at_end(ind_catch));
  let ind_landingpad = expect_value(builder.build_landingpad(
    landingpad_type,
    true,
    &no_clauses[..],
    "indlp",
  ));
  expect_value(builder.build_resume(ind_landingpad));

  let text = expect_ir(&module);
  assert!(text.contains("call i32 @callee(i32 %1)"));
  assert!(text.contains("call void @void_fn()"));
  assert!(text.contains("call i32 (i32, ...) @vararg"));
  assert!(text.contains("call i32 %0(i32 %1)"));
  assert!(text.contains("callbr void asm"));
  assert!(text.contains("invoke i32 @callee"));
  assert!(text.contains("invoke i32 %"));
  assert!(text.contains("landingpad { ptr, i32 }"));
}
