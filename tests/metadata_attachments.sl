// Integration tests for instruction, function, global, and generic value
// metadata attachments.

use sllvm::Builder;
use sllvm::ConstantValue;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::GlobalVariable;
use sllvm::InstructionValue;
use sllvm::IntValue;
use sllvm::Metadata;
use sllvm::Module;
use sllvm::Type;
use sllvm::Value;

func expect_context() -> Context {
  match Context::new() {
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

func expect_const<'ctx>(result: Result<ConstantValue<'ctx>, Error>) -> ConstantValue<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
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

func expect_global<'m, 'ctx>(
  result: Result<GlobalVariable<'m, 'ctx>, Error>,
) -> GlobalVariable<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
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

func expect_int<'m, 'ctx>(result: Result<IntValue<'m, 'ctx>, Error>) -> IntValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer creation must succeed"),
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

func expect_metadata<'ctx>(result: Result<Metadata<'ctx>, Error>) -> Metadata<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata creation must succeed"),
  }
}

func expect_value<'m, 'ctx>(result: Result<Value<'m, 'ctx>, Error>) -> Value<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("value conversion must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("operation must fail"),
    Result::Err(error) => error,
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
func attachments_on_instructions_functions_globals_and_values_work() {
  let ctx = expect_context();
  let mut module = expect_module(Module::new(&ctx, "attachments"));
  let i32_type = expect_type(ctx.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(ctx.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("f", function_type));
  let entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut builder = expect_builder(Builder::new(&module));
  builder.position_at_end(entry).unwrap();
  let zero = expect_int(builder.int_constant(i32_type, 0));
  let ret = expect_instruction(builder.build_ret(zero));

  let global = expect_global(module.add_global("g", i32_type));
  let global_value = expect_value(global.to_value());
  let function_value = expect_value(function.to_value());
  let instruction_value = expect_value(ret.to_value());

  let left = expect_metadata(ctx.md_string("left"));
  let right = expect_metadata(ctx.md_string("right"));
  let operands = [left, right];
  let node = expect_metadata(ctx.md_tuple(&operands[..]));
  let other_operands = [right];
  let other = expect_metadata(ctx.md_tuple(&other_operands[..]));

  assert(instruction_value.metadata("tbaa").unwrap().is_none());
  instruction_value.set_metadata("tbaa", node).unwrap();
  assert(instruction_value.metadata("tbaa").unwrap().unwrap().is_same(node));
  assert(ret.metadata("tbaa").unwrap().unwrap().is_same(node));
  instruction_value.set_metadata("tbaa", other).unwrap();
  assert(instruction_value.metadata("tbaa").unwrap().unwrap().is_same(other));
  instruction_value.erase_metadata("tbaa").unwrap();
  assert(instruction_value.metadata("tbaa").unwrap().is_none());
  instruction_value.erase_metadata("tbaa").unwrap();
  ret.set_metadata("range", node).unwrap();
  assert(ret.metadata("range").unwrap().unwrap().is_same(node));
  ret.erase_metadata("range").unwrap();
  assert(ret.metadata("range").unwrap().is_none());

  assert(function_value.metadata("sllvm.fn").unwrap().is_none());
  function_value.set_metadata("sllvm.fn", node).unwrap();
  assert(function.metadata("sllvm.fn").unwrap().unwrap().is_same(node));
  assert(function_value.metadata("sllvm.fn").unwrap().unwrap().is_same(node));
  function.set_metadata("sllvm.fn", other).unwrap();
  assert(function.metadata("sllvm.fn").unwrap().unwrap().is_same(other));
  function.erase_metadata("sllvm.fn").unwrap();
  assert(function.metadata("sllvm.fn").unwrap().is_none());

  assert(global_value.metadata("sllvm.global").unwrap().is_none());
  global_value.set_metadata("sllvm.global", node).unwrap();
  assert(global.metadata("sllvm.global").unwrap().unwrap().is_same(node));
  assert(global_value.metadata("sllvm.global").unwrap().unwrap().is_same(node));
  global.set_metadata("sllvm.global", other).unwrap();
  assert(global.metadata("sllvm.global").unwrap().unwrap().is_same(other));
  global.erase_metadata("sllvm.global").unwrap();
  assert(global.metadata("sllvm.global").unwrap().is_none());

  function.set_metadata("sllvm.keep", node).unwrap();
  global.set_metadata("sllvm.keep", node).unwrap();
  ret.set_metadata("sllvm.keep", node).unwrap();
  module.verify().unwrap();
  let printed = module.print_to_string().unwrap();
  assert(printed.contains("!sllvm.keep"));
}

@test
func attachments_validate_kinds_context_and_value_categories() {
  let ctx = expect_context();
  let other_ctx = expect_context();
  let module = expect_module(Module::new(&ctx, "attachment-errors"));
  let other_module = expect_module(Module::new(&other_ctx, "other"));
  let i32_type = expect_type(ctx.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(ctx.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("f", function_type));
  let global = expect_global(module.add_global("g", i32_type));
  let constant = expect_const(ctx.const_int(i32_type, 7u64, false));
  let constant_value = expect_value(constant.to_value(&module));
  let other_i32_type = expect_type(other_ctx.int32_type());
  let foreign_global = expect_global(other_module.add_global("fg", other_i32_type));
  let foreign_value = expect_value(foreign_global.to_value());

  let text = expect_metadata(ctx.md_string("text"));
  let operands = [text];
  let node = expect_metadata(ctx.md_tuple(&operands[..]));
  let foreign_text = expect_metadata(other_ctx.md_string("foreign"));
  let foreign_operands = [foreign_text];
  let foreign_node = expect_metadata(other_ctx.md_tuple(&foreign_operands[..]));

  let unsupported = expect_error(constant_value.metadata("tbaa"));
  assert_invalid(unsupported, "value does not support metadata attachments");
  let unsupported_set = expect_error(constant_value.set_metadata("tbaa", node));
  assert_invalid(unsupported_set, "value does not support metadata attachments");
  let unsupported_erase = expect_error(constant_value.erase_metadata("tbaa"));
  assert_invalid(unsupported_erase, "value does not support metadata attachments");

  let empty = expect_error(function.metadata(""));
  assert_invalid(empty, "metadata kind name must not be empty");
  let bang = expect_error(function.metadata("!tbaa"));
  assert_invalid(bang, "metadata kind name must not start with '!'");
  let nul = expect_error(function.metadata("tb\u{0}aa"));
  assert(nul.kind() == ErrorKind::NulInString);

  let wrong_context = expect_error(function.set_metadata("tbaa", foreign_node));
  assert(wrong_context.kind() == ErrorKind::WrongOwner);
  let non_node = expect_error(function.set_metadata("tbaa", text));
  assert_invalid(non_node, "metadata attachment value must be an MDNode");
  let global_non_node = expect_error(global.set_metadata("tbaa", text));
  assert_invalid(global_non_node, "metadata attachment value must be an MDNode");
  let foreign_value_error = expect_error(foreign_value.metadata("!bad"));
  assert_invalid(foreign_value_error, "metadata kind name must not start with '!'");

  function.set_metadata("sllvm.attachment", node).unwrap();
  assert(function.metadata("sllvm.attachment").unwrap().unwrap().is_same(node));
}
