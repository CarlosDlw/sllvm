// Unit tests for the private basic-block editing, instruction iteration,
// terminator successor, and external-use FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func block_edit_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw block operation must fail"),
    Result::Err(error) => error,
  }
}

func block_edit_expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the raw block operation must succeed"),
  }
}

func block_edit_expect_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("unexpected raw block error kind");
  }
}

func block_edit_expect_message(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("unexpected raw block error kind");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("unexpected raw block error message");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

func block_edit_expect_raw(
  result: Result<LLVMValueRef, Error>,
  expected: LLVMValueRef,
) {
  match result {
    Result::Ok(value) => {
      if (value as usize) != (expected as usize) {
        panic("unexpected raw block handle");
      }
    }
    Result::Err(_) => panic("the raw handle query must succeed"),
  }
}

func block_edit_expect_some_raw(
  result: Result<Option<LLVMValueRef>, Error>,
  expected: LLVMValueRef,
) {
  match result {
    Result::Ok(Option::Some(value)) => {
      if (value as usize) != (expected as usize) {
        panic("unexpected raw block handle");
      }
    }
    Result::Ok(Option::None) => panic("the expected raw block handle must be present"),
    Result::Err(_) => panic("the raw handle query must succeed"),
  }
}

func block_edit_make_function(
  context: LLVMContextRef,
  module: LLVMModuleRef,
  name: *str,
) -> LLVMValueRef {
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i32 creation must succeed"),
  };
  let mut params: Vec<LLVMTypeRef> = Vec::<LLVMTypeRef>::new();
  params.push(i32_type);
  let function_type = match raw_function_type(
    i32_type,
    params.as_mut_ptr(),
    1u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  match raw_add_function(module, context, name, function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

@test
func raw_block_editing_wrappers_validate_handles_order_and_names() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-block-editing") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let function = block_edit_make_function(context, module, "edit_fn");
  let null_context = 0usize as LLVMContextRef;
  let null_function = 0usize as LLVMValueRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  let first = match raw_append_basic_block(context, function, "first") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("first block creation must succeed"),
  };
  let second = match raw_append_basic_block(context, function, "second") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("second block creation must succeed"),
  };
  let third = match raw_append_basic_block(context, function, "third") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("third block creation must succeed"),
  };
  assert(raw_basic_block_count(function) == 3usize);
  assert(raw_basic_block_count(null_function) == 0usize);
  assert((raw_first_basic_block(function) as usize) == (first as usize));
  assert(raw_basic_block_at(null_function, 0usize).is_null());
  assert(raw_next_basic_block(null_block).is_null());
  assert(raw_previous_basic_block(null_block).is_null());
  block_edit_expect_kind(
    block_edit_expect_error(raw_block_parent_function(null_block)),
    ErrorKind::NullHandle,
  );

  let before_second = match raw_insert_basic_block_before(
    context,
    second,
    "before_second",
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("insert before must succeed"),
  };
  let after_first = match raw_insert_basic_block_after(context, first, "after_first") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("insert after must succeed"),
  };
  assert(raw_basic_block_count(function) == 5usize);
  assert((raw_next_basic_block(first) as usize) == (after_first as usize));
  assert((raw_next_basic_block(after_first) as usize) == (before_second as usize));
  assert((raw_next_basic_block(before_second) as usize) == (second as usize));
  assert((raw_next_basic_block(second) as usize) == (third as usize));
  assert(
    (raw_previous_basic_block(before_second) as usize) == (after_first as usize),
  );

  block_edit_expect_ok(raw_move_basic_block_before(third, first));
  assert((raw_first_basic_block(function) as usize) == (third as usize));
  assert((raw_next_basic_block(third) as usize) == (first as usize));
  assert((raw_last_basic_block(function) as usize) == (second as usize));
  block_edit_expect_ok(raw_move_basic_block_after(third, second));
  assert((raw_first_basic_block(function) as usize) == (first as usize));
  assert((raw_next_basic_block(second) as usize) == (third as usize));
  assert(raw_next_basic_block(third).is_null());
  assert((raw_last_basic_block(function) as usize) == (third as usize));

  block_edit_expect_kind(
    block_edit_expect_error(raw_append_basic_block(null_context, function, "x")),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_append_basic_block(context, null_function, "x")),
    ErrorKind::NullHandle,
  );
  block_edit_expect_message(
    block_edit_expect_error(raw_append_basic_block(context, function, "bad\u{0}block")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_insert_basic_block_before(null_context, second, "x")),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_insert_basic_block_before(context, null_block, "x")),
    ErrorKind::NullHandle,
  );
  block_edit_expect_message(
    block_edit_expect_error(raw_insert_basic_block_before(context, second, "bad\u{0}block")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_insert_basic_block_after(null_context, first, "x")),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_insert_basic_block_after(context, null_block, "x")),
    ErrorKind::NullHandle,
  );
  block_edit_expect_message(
    block_edit_expect_error(raw_insert_basic_block_after(context, first, "bad\u{0}block")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_move_basic_block_before(null_block, first)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_move_basic_block_before(first, null_block)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_move_basic_block_after(null_block, first)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_move_basic_block_after(first, null_block)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_block_parent_function(null_block)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_block_value(null_block)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_set_basic_block_name(first, "bad\u{0}name")),
    ErrorKind::NulInString,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_delete_basic_block(null_block)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_block_terminator(null_block)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_block_has_external_uses(null_block)),
    ErrorKind::NullHandle,
  );

  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_block_external_uses_instructions_and_successors_are_validated() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-block-uses") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let function = block_edit_make_function(context, module, "use_fn");
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i32 creation must succeed"),
  };
  let first = match raw_append_basic_block(context, function, "first") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("first block creation must succeed"),
  };
  let second = match raw_append_basic_block(context, function, "second") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("second block creation must succeed"),
  };
  let unused = match raw_append_basic_block(context, function, "unused") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("unused block creation must succeed"),
  };
  let parameter = match raw_function_param(function, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter read must succeed"),
  };
  let one = match raw_int_constant(i32_type, 1u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };
  let builder = match raw_create_builder(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  block_edit_expect_ok(raw_position_builder_at_end(builder, first));
  let sum = match raw_build_add(builder, parameter, one, "sum") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("add creation must succeed"),
  };
  let branch = match raw_build_br(builder, second) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("branch creation must succeed"),
  };
  block_edit_expect_ok(raw_position_builder_at_end(builder, second));
  let ret = match raw_build_ret(builder, sum) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("ret creation must succeed"),
  };
  raw_dispose_builder(builder);

  assert(raw_value_is_instruction(sum));
  assert(!raw_value_is_instruction(parameter));
  match raw_block_has_external_uses(first) {
    Result::Ok(value) => assert(value),
    Result::Err(_) => panic("external-use query must succeed"),
  }
  match raw_block_has_external_uses(second) {
    Result::Ok(value) => assert(value),
    Result::Err(_) => panic("external-use query must succeed"),
  }
  match raw_block_has_external_uses(unused) {
    Result::Ok(value) => assert(!value),
    Result::Err(_) => panic("external-use query must succeed"),
  }

  assert(raw_block_has_terminator(first));
  assert(raw_block_has_terminator(second));
  assert(!raw_block_has_terminator(unused));
  assert(!raw_block_has_terminator(0usize as LLVMBasicBlockRef));
  block_edit_expect_some_raw(raw_block_terminator(first), branch);
  block_edit_expect_some_raw(raw_block_terminator(second), ret);
  match raw_block_terminator(unused) {
    Result::Ok(Option::None) => {}
    _ => panic("unused block must have no terminator"),
  }

  assert(raw_instruction_count(first) == 2usize);
  assert(raw_instruction_count(second) == 1usize);
  assert(raw_instruction_count(unused) == 0usize);
  assert(raw_instruction_count(0usize as LLVMBasicBlockRef) == 0usize);
  block_edit_expect_raw(Result::Ok(raw_first_instruction(first)), sum);
  block_edit_expect_raw(Result::Ok(raw_last_instruction(first)), branch);
  block_edit_expect_raw(Result::Ok(raw_instruction_at(first, 0usize)), sum);
  block_edit_expect_raw(Result::Ok(raw_instruction_at(first, 1usize)), branch);
  assert(raw_instruction_at(first, 2usize).is_null());
  assert(raw_instruction_at(unused, 0usize).is_null());
  assert(raw_instruction_at(0usize as LLVMBasicBlockRef, 0usize).is_null());
  assert(raw_first_instruction(unused).is_null());
  assert(raw_last_instruction(unused).is_null());
  block_edit_expect_raw(Result::Ok(raw_next_instruction(sum)), branch);
  assert(raw_next_instruction(branch).is_null());
  block_edit_expect_raw(Result::Ok(raw_previous_instruction(branch)), sum);
  assert(raw_previous_instruction(sum).is_null());
  assert(raw_next_instruction(0usize as LLVMValueRef).is_null());
  assert(raw_previous_instruction(0usize as LLVMValueRef).is_null());

  let null_value = 0usize as LLVMValueRef;
  match raw_terminator_successor_count(branch) {
    Result::Ok(count) => assert_eq!(count, 1usize),
    Result::Err(_) => panic("successor count must succeed"),
  }
  match raw_terminator_successor(branch, 0usize) {
    Result::Ok(successor) => {
      assert((successor as usize) == (second as usize));
    }
    Result::Err(_) => panic("first successor must be returned"),
  }
  block_edit_expect_message(
    block_edit_expect_error(raw_terminator_successor(branch, 1usize)),
    ErrorKind::InvalidArgument,
    "successor index is out of bounds",
  );
  match raw_terminator_successor_count(ret) {
    Result::Ok(count) => assert_eq!(count, 0usize),
    Result::Err(_) => panic("return successor count must succeed"),
  }
  block_edit_expect_message(
    block_edit_expect_error(raw_terminator_successor(ret, 0usize)),
    ErrorKind::InvalidArgument,
    "successor index is out of bounds",
  );
  block_edit_expect_message(
    block_edit_expect_error(raw_terminator_successor_count(sum)),
    ErrorKind::InvalidArgument,
    "value is not a terminator",
  );
  block_edit_expect_message(
    block_edit_expect_error(raw_terminator_successor_count(parameter)),
    ErrorKind::InvalidArgument,
    "value is not an instruction",
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_terminator_successor_count(null_value)),
    ErrorKind::NullHandle,
  );
  block_edit_expect_kind(
    block_edit_expect_error(raw_terminator_successor(null_value, 0usize)),
    ErrorKind::NullHandle,
  );

  block_edit_expect_ok(raw_delete_basic_block(unused));
  assert(raw_basic_block_count(function) == 2usize);

  raw_dispose_module(module);
  raw_dispose_context(context);
}
