// Integration tests for instruction inspection, navigation, PHI-adjacent
// editing, replacement, erasure, and tail-call kinds.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Module;
use sllvm::Opcode;
use sllvm::Parameter;
use sllvm::TailCallKind;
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
func instruction_utilities_inspect_edit_and_verify_ir() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "instruction-utils"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let target_params = [i32_type];
  let target_type = expect_type(
    context.function_type(i32_type, &target_params[..], false),
  );
  let target = expect_function(module.add_function("target", target_type));
  let params = [i32_type];
  let main_type = expect_type(
    context.function_type(void_type, &params[..], false),
  );
  let main = expect_function(module.add_function("main", main_type));
  let entry = expect_block(main.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  let x = expect_value(expect_parameter(main.param(0usize)).as_int_value());
  let x_value = expect_value(x.to_value());
  let one = expect_value(builder.int_constant(i32_type, 1));
  let wide = expect_value(builder.int_constant(i64_type, 9));
  let wide_value = expect_value(wide.to_value());
  let slot = expect_value(builder.build_alloca(i32_type, "slot"));

  let call_one = expect_value(
    builder.build_call_with_values(target.as_value(), &[x_value][..], "c1"),
  );
  assert!(expect_value(call_one.opcode()) == Opcode::Call);
  let parent = expect_value(call_one.parent_block());
  assert_eq!(expect_string(parent.name()).as_str(), "entry");
  assert!(!expect_value(call_one.is_terminator()));
  assert!(expect_value(call_one.tail_call_kind()) == TailCallKind::None);
  expect_ok(call_one.set_tail_call_kind(TailCallKind::Tail));
  assert!(expect_value(call_one.tail_call_kind()) == TailCallKind::Tail);
  assert_error(
    expect_error(call_one.set_tail_call_kind(TailCallKind::Unknown(9u32))),
    ErrorKind::InvalidArgument,
    "unknown tail call kind",
  );

  let call_one_value = expect_value(call_one.to_value());
  let store_one = expect_value(builder.build_store(call_one_value, slot));
  assert!(expect_value(store_one.opcode()) == Opcode::Store);
  let call_two = expect_value(
    builder.build_call_with_values(target.as_value(), &[x_value][..], "c2"),
  );
  expect_ok(call_two.set_tail_call_kind(TailCallKind::NoTail));
  assert!(expect_value(call_two.tail_call_kind()) == TailCallKind::NoTail);

  let after_call_one = expect_value(call_one.next_instruction());
  match after_call_one {
    Option::Some(instruction) => assert!(instruction.is_same(store_one)),
    Option::None => panic("call one must be followed by the store"),
  }
  let before_store = expect_value(store_one.previous_instruction());
  match before_store {
    Option::Some(instruction) => assert!(instruction.is_same(call_one)),
    Option::None => panic("store must follow call one"),
  }
  let after_store = expect_value(store_one.next_instruction());
  match after_store {
    Option::Some(instruction) => assert!(instruction.is_same(call_two)),
    Option::None => panic("store must be followed by call two"),
  }
  assert_error(
    expect_error(store_one.tail_call_kind()),
    ErrorKind::InvalidArgument,
    "instruction is not a call",
  );
  assert_error(
    expect_error(store_one.set_tail_call_kind(TailCallKind::Tail)),
    ErrorKind::InvalidArgument,
    "instruction is not a call",
  );

  let call_two_value = expect_value(call_two.to_value());
  expect_ok(call_one.replace_all_uses_with(call_two_value));
  assert_error(
    expect_error(call_one_value.replace_all_uses_with(wide_value)),
    ErrorKind::InvalidArgument,
    "replacement value type does not match original value type",
  );
  let call_one_again = expect_value(call_one.to_value());
  expect_ok(call_two_value.replace_all_uses_with(call_one_again));

  let add_one = expect_value(builder.build_add(x, one, "add1"));
  let add_two = expect_value(builder.build_add(add_one, one, "add2"));
  let add_two_value = expect_value(add_two.to_value());
  let add_one_value = expect_value(add_one.to_value());
  let add_one_instruction = expect_value(add_one_value.to_instruction_value());
  assert!(expect_value(add_one_instruction.opcode()) == Opcode::Add);
  assert_error(
    expect_error(add_one_instruction.erase_from_parent()),
    ErrorKind::InvalidArgument,
    "instruction is still used",
  );
  let unused = expect_value(builder.build_add(x, one, "unused"));
  let unused_value = expect_value(unused.to_value());
  let unused_instruction = expect_value(unused_value.to_instruction_value());
  expect_ok(unused_instruction.erase_from_parent());
  assert_error(
    expect_error(unused_instruction.opcode()),
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );
  assert_error(
    expect_error(unused.value_type()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );

  let return_instruction = expect_value(builder.build_ret_void());
  assert!(expect_value(return_instruction.is_terminator()));
  assert!(expect_value(return_instruction.opcode()) == Opcode::Ret);
  match expect_value(return_instruction.next_instruction()) {
    Option::Some(_) => panic("terminator must not have a next instruction"),
    Option::None => {}
  }
  match expect_value(return_instruction.previous_instruction()) {
    Option::Some(_) => {}
    Option::None => panic("terminator must have a previous instruction"),
  }


  let text = expect_ir(&module);
  assert!(text.contains("tail call i32 @target"));
  assert!(text.contains("notail call i32 @target"));
  assert!(text.contains("store i32 %c1"));
  assert!(text.contains("add i32 %0, 1"));
  assert!(!text.contains("add i32 %0, 1, !dbg"));
  let kept: [Value; 1] = [add_two_value];
  assert_eq!(kept.len(), 1usize);
}
