// Unit tests for the private function-property FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func function_prop_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw function-property operation must fail"),
    Result::Err(error) => error,
  }
}

func function_prop_expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the raw function-property operation must succeed"),
  }
}

func function_prop_expect_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("unexpected raw function-property error kind");
  }
}

func function_prop_expect_message(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("unexpected raw function-property error kind");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("unexpected raw function-property error message");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

func function_prop_make_type(
  context: LLVMContextRef,
  return_type: LLVMTypeRef,
) -> LLVMTypeRef {
  let empty_params: *raw mut LLVMTypeRef = 0usize as *raw mut LLVMTypeRef;
  match raw_function_type(return_type, empty_params, 0u32, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  }
}

@test
func raw_function_properties_cover_calling_convention_gc_and_personality() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-function-properties") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let other_context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("second context creation must succeed"),
  };
  let other_module = match raw_create_module(other_context, "raw-function-other") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("second module creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i32 creation must succeed"),
  };
  let pointer_type = match raw_pointer_type(context, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer creation must succeed"),
  };
  let foreign_pointer = match raw_pointer_type(other_context, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign pointer creation must succeed"),
  };
  let main_type = function_prop_make_type(context, i32_type);
  let personality_type = function_prop_make_type(context, pointer_type);
  let foreign_personality_type = function_prop_make_type(other_context, foreign_pointer);
  let function = match raw_add_function(module, context, "main_fn", main_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("main function creation must succeed"),
  };
  match raw_append_basic_block(context, function, "entry") {
    Result::Ok(_) => {}
    Result::Err(_) => panic("entry block creation must succeed"),
  }
  let declaration = match raw_add_function(module, context, "decl_fn", main_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("declaration creation must succeed"),
  };
  let personality = match raw_add_function(
    module,
    context,
    "personality_fn",
    personality_type,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("personality function creation must succeed"),
  };
  let foreign_personality = match raw_add_function(
    other_module,
    other_context,
    "foreign_personality",
    foreign_personality_type,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign personality creation must succeed"),
  };
  let constant = match raw_int_constant(i32_type, 1u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };
  let null_function = 0usize as LLVMValueRef;

  match raw_get_calling_convention(function) {
    Result::Ok(code) => assert_eq!(code, 0u32),
    Result::Err(_) => panic("calling convention read must succeed"),
  }
  function_prop_expect_ok(raw_set_calling_convention(function, 8u32));
  match raw_get_calling_convention(function) {
    Result::Ok(code) => assert_eq!(code, 8u32),
    Result::Err(_) => panic("calling convention read must succeed"),
  }
  function_prop_expect_message(
    function_prop_expect_error(raw_get_calling_convention(constant)),
    ErrorKind::InvalidArgument,
    "value is not a function",
  );
  function_prop_expect_kind(
    function_prop_expect_error(raw_set_calling_convention(null_function, 0u32)),
    ErrorKind::NullHandle,
  );
  function_prop_expect_message(
    function_prop_expect_error(raw_set_calling_convention(constant, 0u32)),
    ErrorKind::InvalidArgument,
    "value is not a function",
  );

  match raw_get_gc_name(function) {
    Result::Ok(text) => assert_eq!(text.as_str(), ""),
    Result::Err(_) => panic("GC name read must succeed"),
  }
  function_prop_expect_ok(raw_set_gc_name(function, "shadow-stack"));
  match raw_get_gc_name(function) {
    Result::Ok(text) => assert_eq!(text.as_str(), "shadow-stack"),
    Result::Err(_) => panic("GC name read must succeed"),
  }
  function_prop_expect_ok(raw_set_gc_name(function, ""));
  match raw_get_gc_name(function) {
    Result::Ok(text) => assert_eq!(text.as_str(), ""),
    Result::Err(_) => panic("GC name clear must succeed"),
  }
  function_prop_expect_message(
    function_prop_expect_error(raw_set_gc_name(function, "bad\u{0}gc")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  function_prop_expect_kind(
    function_prop_expect_error(raw_get_gc_name(null_function)),
    ErrorKind::NullHandle,
  );
  function_prop_expect_message(
    function_prop_expect_error(raw_get_gc_name(constant)),
    ErrorKind::InvalidArgument,
    "value is not a function",
  );

  match raw_has_personality(function) {
    Result::Ok(value) => assert(!value),
    Result::Err(_) => panic("personality presence read must succeed"),
  }
  match raw_get_personality(function) {
    Result::Ok(Option::None) => {}
    _ => panic("new function must have no personality"),
  }
  function_prop_expect_ok(raw_set_personality(function, personality));
  match raw_has_personality(function) {
    Result::Ok(value) => assert(value),
    Result::Err(_) => panic("personality presence read must succeed"),
  }
  match raw_get_personality(function) {
    Result::Ok(Option::Some(value)) => {
      assert((value as usize) == (personality as usize));
    }
    _ => panic("personality must be returned"),
  }
  function_prop_expect_ok(raw_clear_personality(function));
  match raw_has_personality(function) {
    Result::Ok(value) => assert(!value),
    Result::Err(_) => panic("personality presence read must succeed"),
  }
  match raw_get_personality(function) {
    Result::Ok(Option::None) => {}
    _ => panic("cleared personality must be absent"),
  }
  function_prop_expect_message(
    function_prop_expect_error(raw_set_personality(declaration, personality)),
    ErrorKind::InvalidArgument,
    "function declaration cannot have a personality",
  );
  function_prop_expect_message(
    function_prop_expect_error(raw_set_personality(function, constant)),
    ErrorKind::InvalidArgument,
    "value is not a function",
  );
  function_prop_expect_kind(
    function_prop_expect_error(raw_set_personality(function, null_function)),
    ErrorKind::NullHandle,
  );
  function_prop_expect_message(
    function_prop_expect_error(raw_set_personality(function, foreign_personality)),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM context",
  );
  function_prop_expect_kind(
    function_prop_expect_error(raw_set_personality(null_function, personality)),
    ErrorKind::NullHandle,
  );
  function_prop_expect_kind(
    function_prop_expect_error(raw_has_personality(null_function)),
    ErrorKind::NullHandle,
  );
  function_prop_expect_kind(
    function_prop_expect_error(raw_get_personality(null_function)),
    ErrorKind::NullHandle,
  );
  function_prop_expect_kind(
    function_prop_expect_error(raw_clear_personality(null_function)),
    ErrorKind::NullHandle,
  );

  raw_dispose_module(other_module);
  raw_dispose_module(module);
  raw_dispose_context(other_context);
  raw_dispose_context(context);
}
