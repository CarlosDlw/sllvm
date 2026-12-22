// Integration tests for basic-block editing and queries: insertion, movement,
// deletion rules, stale handles, terminators, predecessors, and instruction
// iteration.

use sllvm::BasicBlock;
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

func expect_block<'m, 'ctx>(
  result: Result<BasicBlock<'m, 'ctx>, Error>,
) -> BasicBlock<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block construction must succeed"),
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

func expect_error_label<T>(result: Result<T, Error>, label: *str) -> Error {
  match result {
    Result::Ok(_) => panic(label),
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
func blocks_insert_move_and_iterate_neighbors() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "block-neighbors"));
  let void_type = expect_type(context.void_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(void_type, &params[..], false),
  );
  let function = expect_function(module.add_function("flow", function_type));
  let second = expect_function(module.add_function("other", function_type));
  let a = expect_block(function.append_basic_block("a"));
  let c = expect_block(function.append_basic_block("c"));
  let b = expect_block(function.insert_basic_block_before(c, "b"));
  let d = expect_block(function.insert_basic_block_after(a, "d"));
  let e = expect_block(function.insert_basic_block_after(c, "e"));

  assert_eq!(function.basic_block_count(), 5usize);
  match function.entry_block() {
    Option::Some(value) => assert(value.is_same(a)),
    Option::None => panic("entry block must exist"),
  }
  match function.last_basic_block() {
    Option::Some(value) => assert(value.is_same(e)),
    Option::None => panic("last block must exist"),
  }
  match function.basic_block_at(1usize) {
    Option::Some(value) => assert(value.is_same(d)),
    Option::None => panic("basic_block_at(1) must exist"),
  }
  match function.basic_block_at(5usize) {
    Option::None => {}
    Option::Some(_) => panic("out-of-range basic_block_at must be absent"),
  }
  match function.named_basic_block("b") {
    Result::Ok(Option::Some(value)) => assert(value.is_same(b)),
    Result::Ok(Option::None) => panic("named_basic_block must find b"),
    Result::Err(_) => panic("named_basic_block must succeed"),
  }
  match function.named_basic_block("missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing block must be absent"),
    Result::Err(_) => panic("named_basic_block must succeed"),
  }

  match a.next_block() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(d)),
    _ => panic("a.next_block must be d"),
  }
  match a.previous_block() {
    Result::Ok(Option::None) => {}
    _ => panic("a must have no previous block"),
  }
  match d.previous_block() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(a)),
    _ => panic("d.previous_block must be a"),
  }
  match d.next_block() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(b)),
    _ => panic("d.next_block must be b"),
  }
  match e.next_block() {
    Result::Ok(Option::None) => {}
    _ => panic("e must have no next block"),
  }
  match b.function() {
    Result::Ok(value) => assert(value.is_same(function)),
    Result::Err(_) => panic("block.function must succeed"),
  }

  expect_ok(function.move_basic_block_before(e, d));
  match function.basic_block_at(1usize) {
    Option::Some(value) => assert(value.is_same(e)),
    Option::None => panic("move_before must reorder blocks"),
  }
  match function.basic_block_at(4usize) {
    Option::Some(value) => assert(value.is_same(c)),
    Option::None => panic("move_before must move e out of the tail"),
  }
  expect_ok(function.move_basic_block_after(a, c));
  match function.entry_block() {
    Option::Some(value) => assert(value.is_same(e)),
    Option::None => panic("move_after must update the entry block"),
  }
  match function.last_basic_block() {
    Option::Some(value) => assert(value.is_same(a)),
    Option::None => panic("move_after must update the last block"),
  }
  match a.previous_block() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(c)),
    _ => panic("a.previous_block must be c after the move"),
  }
  match a.next_block() {
    Result::Ok(Option::None) => {}
    _ => panic("a must end the list after the move"),
  }
  expect_ok(function.move_basic_block_before(e, e));
  expect_ok(function.move_basic_block_after(e, e));

  let foreign_block = expect_block(second.append_basic_block("foreign"));
  assert_error(
    expect_error(function.insert_basic_block_before(foreign_block, "x")),
    ErrorKind::InvalidArgument,
    "basic block does not belong to function",
  );
  assert_error(
    expect_error(function.move_basic_block_before(foreign_block, d)),
    ErrorKind::InvalidArgument,
    "basic block does not belong to function",
  );
  assert_error(
    expect_error(function.insert_basic_block_after(a, "bad\u{0}block")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );

  let other_context = expect_context(Context::new());
  let other_module = expect_module(Module::new(&other_context, "block-other"));
  let other_void = expect_type(other_context.void_type());
  let other_type = expect_type(
    other_context.function_type(other_void, &params[..], false),
  );
  let other_function = expect_function(other_module.add_function("other", other_type));
  let foreign_module_block = expect_block(other_function.append_basic_block("entry"));
  assert_error(
    expect_error(function.insert_basic_block_before(foreign_module_block, "x")),
    ErrorKind::WrongOwner,
    "basic block belongs to a different LLVM module",
  );
  assert_error(
    expect_error(function.move_basic_block_after(foreign_module_block, a)),
    ErrorKind::WrongOwner,
    "basic block belongs to a different LLVM module",
  );
}

@test
func blocks_query_instructions_terminators_and_predecessors() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "block-flow"));
  let void_type = expect_type(context.void_type());
  let i1_type = expect_type(context.int1_type());
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 1] = [i32_type];
  let function_type = expect_type(
    context.function_type(i32_type, &params[..], false),
  );
  let function = expect_function(module.add_function("flow", function_type));
  let parameter = match function.param(0usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter lookup must succeed"),
  };
  let parameter_value = expect_value(parameter.as_int_value());
  let entry = expect_block(function.append_basic_block("entry"));
  let then_block = expect_block(function.append_basic_block("then"));
  let else_block = expect_block(function.append_basic_block("else"));
  let merge = expect_block(function.append_basic_block("merge"));

  let mut builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(builder.position_at_end(entry));
  let condition = expect_value(builder.int_constant(i1_type, 1i64));
  let entry_branch = expect_value(builder.build_condbr(condition, then_block, else_block));
  expect_ok(builder.position_at_end(then_block));
  let one = expect_value(builder.int_constant(i32_type, 1i64));
  let sum = expect_value(builder.build_add(parameter_value, one, "sum"));
  let then_branch = expect_value(builder.build_br(merge));
  expect_ok(builder.position_at_end(else_block));
  let else_branch = expect_value(builder.build_br(merge));
  expect_ok(builder.position_at_end(merge));
  let zero = expect_value(builder.int_constant(i32_type, 0i64));
  let merge_ret = expect_value(builder.build_ret(zero));
  drop(builder);

  match entry.terminator() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(entry_branch)),
    Result::Ok(Option::None) => panic("entry must have a terminator"),
    Result::Err(_) => panic("terminator query must succeed"),
  }
  match merge.terminator() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(merge_ret)),
    Result::Ok(Option::None) => panic("merge must have a terminator"),
    Result::Err(_) => panic("terminator query must succeed"),
  }
  assert(expect_string(expect_value(entry_branch.to_value()).print_to_string()).as_str().contains("br i1"));

  assert_eq!(expect_value(entry.instruction_count()), 1usize);
  assert_eq!(expect_value(then_block.instruction_count()), 2usize);
  match entry.first_instruction() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(entry_branch)),
    _ => panic("entry.first_instruction must be the branch"),
  }
  match entry.last_instruction() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(entry_branch)),
    _ => panic("entry.last_instruction must be the branch"),
  }
  match then_block.first_instruction() {
    Result::Ok(Option::Some(value)) => {
      assert_eq!(expect_string(value.name()).as_str(), "sum");
      let instruction_value = expect_value(value.to_value());
      assert(expect_value(instruction_value.kind()) == ValueKind::Instruction);
    }
    _ => panic("then.first_instruction must be the add"),
  }
  match then_block.last_instruction() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(then_branch)),
    _ => panic("then.last_instruction must be the branch"),
  }
  match then_block.instruction_at(0usize) {
    Result::Ok(Option::Some(value)) => assert_eq!(expect_string(value.name()).as_str(), "sum"),
    _ => panic("then.instruction_at(0) must be the add"),
  }
  match then_block.instruction_at(1usize) {
    Result::Ok(Option::Some(value)) => assert(value.is_same(then_branch)),
    _ => panic("then.instruction_at(1) must be the branch"),
  }
  match then_block.instruction_at(2usize) {
    Result::Ok(Option::None) => {}
    _ => panic("out-of-range instruction_at must be absent"),
  }
  match else_block.first_instruction() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(else_branch)),
    _ => panic("else.first_instruction must be the branch"),
  }

  assert_eq!(expect_value(merge.predecessor_count()), 2usize);
  assert_eq!(expect_value(then_block.predecessor_count()), 1usize);
  assert_eq!(expect_value(else_block.predecessor_count()), 1usize);
  assert_eq!(expect_value(entry.predecessor_count()), 0usize);
  match merge.predecessor_at(0usize) {
    Result::Ok(Option::Some(value)) => assert(value.is_same(then_block)),
    _ => panic("first predecessor must be then"),
  }
  match merge.predecessor_at(1usize) {
    Result::Ok(Option::Some(value)) => assert(value.is_same(else_block)),
    _ => panic("second predecessor must be else"),
  }
  match merge.predecessor_at(2usize) {
    Result::Ok(Option::None) => {}
    _ => panic("out-of-range predecessor must be absent"),
  }
  match entry.predecessor_at(0usize) {
    Result::Ok(Option::None) => {}
    _ => panic("entry must have no predecessor"),
  }
  assert(expect_ir(&module).as_str().contains("br i1 true"));
}

@test
func blocks_reject_external_uses_and_block_addresses() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "block-uses"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let no_params: [Type; 0] = [];

  let void_type_function = expect_type(
    context.function_type(void_type, &no_params[..], false),
  );
  let flow = expect_function(module.add_function("flow", void_type_function));
  let entry = expect_block(flow.append_basic_block("entry"));
  let target = expect_block(flow.append_basic_block("target"));
  let mut builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(builder.position_at_end(entry));
  match builder.build_br(target) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("branch must succeed"),
  }
  expect_ok(builder.position_at_end(target));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  drop(builder);
  assert_error(
    expect_error_label(flow.delete_basic_block(target), "flow target"),
    ErrorKind::InvalidArgument,
    "basic block is still used",
  );
  assert_eq!(expect_string(target.name()).as_str(), "target");
  assert(expect_ir(&module).as_str().contains("br label %target"));

  expect_ok(flow.delete_basic_block(entry));
  assert_eq!(flow.basic_block_count(), 1usize);
  match flow.entry_block() {
    Option::Some(value) => assert_eq!(expect_string(value.name()).as_str(), "target"),
    Option::None => panic("target must become the entry block"),
  }
  assert(expect_ir(&module).as_str().contains("ret void"));

  let value_params: [Type; 1] = [i32_type];
  let returns_i32 = expect_type(
    context.function_type(i32_type, &value_params[..], false),
  );
  let value_function = expect_function(module.add_function("value_flow", returns_i32));
  let value_parameter = match value_function.param(0usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter lookup must succeed"),
  };
  let value_parameter_int = expect_value(value_parameter.as_int_value());
  let first = expect_block(value_function.append_basic_block("first"));
  let second = expect_block(value_function.append_basic_block("second"));
  let mut value_builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(value_builder.position_at_end(first));
  let one = expect_value(value_builder.int_constant(i32_type, 1i64));
  let sum = expect_value(value_builder.build_add(value_parameter_int, one, "sum"));
  match value_builder.build_br(second) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("branch must succeed"),
  }
  expect_ok(value_builder.position_at_end(second));
  match value_builder.build_ret(sum) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret must succeed"),
  }
  drop(value_builder);
  assert_error(
    expect_error_label(value_function.delete_basic_block(first), "value first"),
    ErrorKind::InvalidArgument,
    "basic block is still used",
  );
  assert_error(
    expect_error_label(value_function.delete_basic_block(second), "value second"),
    ErrorKind::InvalidArgument,
    "basic block is still used",
  );
  assert(expect_ir(&module).as_str().contains("ret i32 %sum"));

  let block_address_function = expect_function(
    module.add_function("address_owner", void_type_function),
  );
  let pinned = expect_block(block_address_function.append_basic_block("pinned"));
  let other = expect_block(block_address_function.append_basic_block("other"));
  let mut pin_builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(pin_builder.position_at_end(pinned));
  match pin_builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  expect_ok(pin_builder.position_at_end(other));
  match pin_builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  drop(pin_builder);
  match block_address_function.block_address(pinned) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("block address creation must succeed"),
  }
  assert_error(
    expect_error_label(block_address_function.delete_basic_block(pinned), "address pinned"),
    ErrorKind::InvalidArgument,
    "basic block has a block address",
  );
  assert_eq!(expect_string(pinned.name()).as_str(), "pinned");
  expect_ok(block_address_function.delete_basic_block(other));
  assert_eq!(block_address_function.basic_block_count(), 1usize);
}

@test
func block_deletion_invalidates_instructions_and_builder_positions() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "block-stale"));
  let i32_type = expect_type(context.int32_type());
  let no_params: [Type; 0] = [];
  let stale_params: [Type; 1] = [i32_type];
  let function_type = expect_type(
    context.function_type(i32_type, &stale_params[..], false),
  );
  let function = expect_function(module.add_function("stale", function_type));
  let stale_parameter = match function.param(0usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter lookup must succeed"),
  };
  let stale_parameter_int = expect_value(stale_parameter.as_int_value());
  let kept = expect_block(function.append_basic_block("kept"));
  let doomed = expect_block(function.append_basic_block("doomed"));

  let mut builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(builder.position_at_end(kept));
  let zero = expect_value(builder.int_constant(i32_type, 0i64));
  match builder.build_ret(zero) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret must succeed"),
  }
  expect_ok(builder.position_at_end(doomed));
  let one = expect_value(builder.int_constant(i32_type, 1i64));
  let doomed_sum = expect_value(builder.build_add(stale_parameter_int, one, "doomed_sum"));
  let doomed_ret = expect_value(builder.build_ret(doomed_sum));
  let doomed_value = expect_value(doomed_sum.to_value());

  let mut before_builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(before_builder.position_before(doomed_ret));
  assert(expect_ir(&module).as_str().contains("doomed:"));

  expect_ok(function.delete_basic_block(doomed));
  assert_eq!(function.basic_block_count(), 1usize);

  assert_error(
    expect_error_label(doomed.name(), "doomed name"),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert_error(
    expect_error_label(doomed.to_value(), "doomed to_value"),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert_error(
    expect_error_label(function.delete_basic_block(doomed), "doomed delete"),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert_error(
    expect_error_label(function.insert_basic_block_before(doomed, "x"), "doomed insert"),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert_error(
    expect_error_label(doomed_ret.name(), "ret name"),
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );
  assert_error(
    expect_error_label(doomed_ret.to_value(), "ret to_value"),
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );
  assert_error(
    expect_error_label(doomed_sum.value_type(), "sum type"),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error_label(doomed_value.kind(), "doomed value kind"),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error_label(builder.insertion_block(), "builder block"),
    ErrorKind::InvalidArgument,
    "builder insertion position is no longer valid",
  );
  assert_error(
    expect_error_label(builder.build_ret_void(), "builder ret"),
    ErrorKind::InvalidArgument,
    "builder insertion position is no longer valid",
  );
  assert_error(
    expect_error_label(before_builder.build_ret_void(), "before builder ret"),
    ErrorKind::InvalidArgument,
    "builder insertion position is no longer valid",
  );
  expect_ok(builder.clear_insertion_point());
  match builder.insertion_block() {
    Result::Ok(Option::None) => {}
    _ => panic("cleared builder must report no position"),
  }
  assert_error(
    expect_error_label(builder.position_at_end(doomed), "builder position doomed"),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert_error(
    expect_error_label(before_builder.position_before(doomed_ret), "before position doomed ret"),
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );

  assert_error(
    expect_error_label(kept.name(), "kept name"),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  let fresh_kept = match function.entry_block() {
    Option::Some(value) => value,
    Option::None => panic("kept block must remain reachable"),
  };
  assert_eq!(expect_string(fresh_kept.name()).as_str(), "kept");
  let fresh = expect_block(function.append_basic_block("fresh"));
  expect_ok(builder.position_at_end(fresh));
  match builder.insertion_block() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(fresh)),
    _ => panic("repositioned builder must expose its block"),
  }
  match builder.build_ret(zero) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("fresh block ret must succeed"),
  }
  assert(expect_ir(&module).as_str().contains("fresh:"));
  assert(expect_ir(&module).as_str().contains("kept:"));

  let loop_function = expect_function(
    module.add_function(
      "loop",
      expect_type(context.function_type(i32_type, &no_params[..], false)),
    ),
  );
  let loop_block = expect_block(loop_function.append_basic_block("loop"));
  let mut loop_builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(loop_builder.position_at_end(loop_block));
  match loop_builder.build_br(loop_block) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("self branch must succeed"),
  }
  drop(loop_builder);
  expect_ok(loop_function.delete_basic_block(loop_block));
  assert_eq!(loop_function.basic_block_count(), 0usize);
  assert(loop_function.is_declaration());
  assert_error(
    expect_error(loop_block.name()),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert(expect_ir(&module).as_str().contains("declare i32 @loop()"));
}
