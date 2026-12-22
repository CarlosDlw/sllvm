// Unit tests for the private basic-block FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func raw_expect_block_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw block operation must fail"),
    Result::Err(error) => error,
  }
}

func raw_create_block_test_function(
  module: LLVMModuleRef,
  context: LLVMContextRef,
) -> LLVMValueRef {
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let mut empty_params: Vec<LLVMTypeRef> = Vec::<LLVMTypeRef>::new();
  let function_type = match raw_function_type(
    i32_type,
    empty_params.as_mut_ptr(),
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  match raw_add_function(module, context, "block-fn", function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

@test
func raw_basic_blocks_append_name_and_lookup() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-blocks") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let function = raw_create_block_test_function(module, context);
  assert(raw_basic_block_count(function) == 0usize);
  assert(raw_first_basic_block(function).is_null());
  assert(raw_basic_block_at(function, 0usize).is_null());
  let entry = match raw_append_basic_block(context, function, "entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("entry block creation must succeed"),
  };
  assert(!raw_function_is_declaration(function));
  assert(raw_basic_block_count(function) == 1usize);
  let entry_name = match raw_basic_block_name(entry) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("entry block name read must succeed"),
  };
  assert(entry_name.as_str() == "entry");
  match raw_set_basic_block_name(entry, "renamed") {
    Result::Ok(_) => {}
    Result::Err(_) => panic("block rename must succeed"),
  }
  let renamed = match raw_basic_block_name(entry) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("renamed block name read must succeed"),
  };
  assert(renamed.as_str() == "renamed");
  let loop_block = match raw_append_basic_block(context, function, "loop") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("loop block creation must succeed"),
  };
  assert(raw_basic_block_count(function) == 2usize);
  let first = raw_first_basic_block(function);
  assert((first as usize) == (entry as usize));
  let next = raw_next_basic_block(first);
  assert((next as usize) == (loop_block as usize));
  assert(raw_next_basic_block(loop_block).is_null());
  let at_one = raw_basic_block_at(function, 1usize);
  assert((at_one as usize) == (loop_block as usize));
  assert(raw_basic_block_at(function, 2usize).is_null());
  match raw_find_basic_block(function, "loop") {
    Result::Ok(Option::Some(found)) => {
      assert((found as usize) == (loop_block as usize));
    }
    Result::Ok(Option::None) => panic("loop block must be found"),
    Result::Err(_) => panic("block lookup must succeed"),
  }
  match raw_find_basic_block(function, "missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing block must not be found"),
    Result::Err(_) => panic("missing block lookup must not fail"),
  }
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_basic_block_invalid_inputs_return_typed_errors() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-block-errors") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let function = raw_create_block_test_function(module, context);
  let nul_append = raw_expect_block_error(raw_append_basic_block(
    context,
    function,
    "bad\u{0}name",
  ));
  let nul_append_kind = nul_append.kind();
  assert(nul_append_kind == ErrorKind::NulInString);
  let block = match raw_append_basic_block(context, function, "entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("entry block creation must succeed"),
  };
  match raw_find_basic_block(function, "bad\u{0}name") {
    Result::Ok(_) => panic("NUL lookup name must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
    }
  }
  match raw_set_basic_block_name(block, "bad\u{0}name") {
    Result::Ok(_) => panic("NUL block name must fail"),
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::NulInString);
    }
  }
  let null_block = 0usize as LLVMBasicBlockRef;
  let null_block_name = raw_expect_block_error(raw_basic_block_name(null_block));
  let null_block_name_kind = null_block_name.kind();
  assert(null_block_name_kind == ErrorKind::NullHandle);
  let null_block_set = raw_expect_block_error(raw_set_basic_block_name(
    null_block,
    "x",
  ));
  let null_block_set_kind = null_block_set.kind();
  assert(null_block_set_kind == ErrorKind::NullHandle);
  let null_context = raw_expect_block_error(raw_append_basic_block(
    0usize as LLVMContextRef,
    function,
    "x",
  ));
  let null_context_kind = null_context.kind();
  assert(null_context_kind == ErrorKind::NullHandle);
  let null_find = raw_expect_block_error(raw_find_basic_block(
    0usize as LLVMValueRef,
    "x",
  ));
  let null_find_kind = null_find.kind();
  assert(null_find_kind == ErrorKind::NullHandle);
  raw_dispose_module(module);
  raw_dispose_context(context);
}
