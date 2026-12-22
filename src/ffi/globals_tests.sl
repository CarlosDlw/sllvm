// Unit tests for the private global-value, global-object, alias, IFunc, and
// comdat FFI wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func global_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw global operation must fail"),
    Result::Err(error) => error,
  }
}

func global_expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the raw global operation must succeed"),
  }
}

func global_expect_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("unexpected raw error kind");
  }
}

func global_expect_message(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("unexpected raw error kind");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("unexpected raw error message");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

func global_expect_bool(result: Result<bool, Error>, expected: bool) {
  match result {
    Result::Ok(value) => {
      if value != expected {
        panic("unexpected raw boolean value");
      }
    }
    Result::Err(_) => panic("the raw boolean query must succeed"),
  }
}

func global_expect_u32(result: Result<u32, Error>, expected: u32) {
  match result {
    Result::Ok(value) => {
      if value != expected {
        panic("unexpected raw property value");
      }
    }
    Result::Err(_) => panic("the raw property query must succeed"),
  }
}

func global_expect_raw(
  result: Result<LLVMValueRef, Error>,
  expected: LLVMValueRef,
) {
  match result {
    Result::Ok(value) => {
      if (value as usize) != (expected as usize) {
        panic("unexpected raw handle");
      }
    }
    Result::Err(_) => panic("the raw handle query must succeed"),
  }
}

func global_expect_some_raw(
  result: Result<Option<LLVMValueRef>, Error>,
  expected: LLVMValueRef,
) {
  match result {
    Result::Ok(Option::Some(value)) => {
      if (value as usize) != (expected as usize) {
        panic("unexpected raw handle");
      }
    }
    Result::Ok(Option::None) => panic("the expected raw handle must be present"),
    Result::Err(_) => panic("the raw handle query must succeed"),
  }
}

@test
func raw_global_properties_initializers_and_uses_are_validated() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-globals") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let other_context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("second context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i32 creation must succeed"),
  };
  let void_type = match raw_void_type(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void creation must succeed"),
  };
  let pointer_type = match raw_pointer_type(context, 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer creation must succeed"),
  };
  let foreign_i32 = match raw_integer_type(other_context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign i32 creation must succeed"),
  };
  let empty_params: *raw mut LLVMTypeRef = 0usize as *raw mut LLVMTypeRef;
  let function_type = match raw_function_type(
    i32_type,
    empty_params,
    0u32,
    false,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  let null_module = 0usize as LLVMModuleRef;
  let null_type = 0usize as LLVMTypeRef;
  let null_value = 0usize as LLVMValueRef;

  global_expect_kind(
    global_expect_error(raw_add_global(null_module, i32_type, "g", 0u32)),
    ErrorKind::NullHandle,
  );
  global_expect_kind(
    global_expect_error(raw_add_global(module, null_type, "g", 0u32)),
    ErrorKind::NullHandle,
  );
  global_expect_message(
    global_expect_error(raw_add_global(module, void_type, "g", 0u32)),
    ErrorKind::InvalidArgument,
    "type is not a valid global variable type",
  );
  global_expect_message(
    global_expect_error(raw_add_global(module, function_type, "g", 0u32)),
    ErrorKind::InvalidArgument,
    "type is not a valid global variable type",
  );
  global_expect_message(
    global_expect_error(raw_add_global(module, foreign_i32, "g", 0u32)),
    ErrorKind::WrongOwner,
    "type belongs to a different LLVM context",
  );
  global_expect_message(
    global_expect_error(raw_add_global(module, i32_type, "bad\u{0}name", 0u32)),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );

  let global = match raw_add_global(module, i32_type, "g", 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  };
  assert(raw_global_count(module) == 1usize);
  assert(raw_global_count(null_module) == 0usize);
  global_expect_raw(Result::Ok(raw_global_at(module, 0usize)), global);
  assert(raw_global_at(module, 1usize).is_null());
  assert(raw_global_at(null_module, 0usize).is_null());
  global_expect_some_raw(raw_named_global(module, "g"), global);
  global_expect_kind(
    global_expect_error(raw_named_global(null_module, "g")),
    ErrorKind::NullHandle,
  );
  global_expect_kind(
    global_expect_error(raw_named_global(module, "bad\u{0}name")),
    ErrorKind::NulInString,
  );

  global_expect_u32(raw_get_linkage(global), 0u32);
  global_expect_ok(raw_set_linkage(global, 8u32));
  global_expect_u32(raw_get_linkage(global), 8u32);
  global_expect_ok(raw_set_visibility(global, 2u32));
  global_expect_u32(raw_get_visibility(global), 2u32);
  global_expect_ok(raw_set_dll_storage(global, 1u32));
  global_expect_u32(raw_get_dll_storage(global), 1u32);
  global_expect_ok(raw_set_unnamed_address(global, 2u32));
  global_expect_u32(raw_get_unnamed_address(global), 2u32);
  global_expect_ok(raw_set_alignment(global, 8u32));
  global_expect_u32(raw_get_alignment(global), 8u32);
  global_expect_ok(raw_set_section(global, "custom"));
  match raw_get_section(global) {
    Result::Ok(text) => assert_eq!(text.as_str(), "custom"),
    Result::Err(_) => panic("section read must succeed"),
  }
  global_expect_ok(raw_set_section(global, ""));
  match raw_get_section(global) {
    Result::Ok(text) => assert_eq!(text.as_str(), ""),
    Result::Err(_) => panic("section clear must succeed"),
  }
  global_expect_message(
    global_expect_error(raw_set_section(global, "bad\u{0}section")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  global_expect_kind(
    global_expect_error(raw_get_linkage(null_value)),
    ErrorKind::NullHandle,
  );

  let constant = match raw_int_constant(i32_type, 7u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer constant creation must succeed"),
  };
  global_expect_message(
    global_expect_error(raw_get_linkage(constant)),
    ErrorKind::InvalidArgument,
    "value is not a global value",
  );
  global_expect_message(
    global_expect_error(raw_get_comdat(constant)),
    ErrorKind::InvalidArgument,
    "value is not a global object",
  );
  global_expect_bool(raw_global_is_declaration(global), true);
  global_expect_ok(raw_set_initializer(global, constant));
  global_expect_bool(raw_global_is_declaration(global), false);
  global_expect_some_raw(raw_get_initializer(global), constant);
  let foreign_constant = match raw_int_constant(foreign_i32, 1u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign constant creation must succeed"),
  };
  global_expect_message(
    global_expect_error(raw_set_initializer(global, foreign_constant)),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM context",
  );
  global_expect_kind(
    global_expect_error(raw_set_initializer(global, null_value)),
    ErrorKind::NullHandle,
  );
  global_expect_ok(raw_set_global_constant(global, true));
  global_expect_bool(raw_is_global_constant(global), true);
  global_expect_ok(raw_set_global_constant(global, false));
  global_expect_bool(raw_is_global_constant(global), false);
  global_expect_bool(raw_is_thread_local(global), false);
  global_expect_ok(raw_set_thread_local_mode(global, 1u32));
  global_expect_bool(raw_is_thread_local(global), true);
  global_expect_u32(raw_get_thread_local_mode(global), 1u32);
  global_expect_ok(raw_set_thread_local_mode(global, 0u32));
  global_expect_bool(raw_is_thread_local(global), false);
  global_expect_bool(raw_is_externally_initialized(global), false);
  global_expect_ok(raw_set_externally_initialized(global, true));
  global_expect_bool(raw_is_externally_initialized(global), true);
  match raw_global_value_type(global) {
    Result::Ok(value) => assert((value as usize) == (i32_type as usize)),
    Result::Err(_) => panic("global type read must succeed"),
  }

  let holder = match raw_add_global(module, pointer_type, "holder", 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer global creation must succeed"),
  };
  global_expect_bool(raw_value_has_uses(holder), false);
  global_expect_ok(raw_set_initializer(holder, global));
  global_expect_bool(raw_value_has_uses(global), true);
  global_expect_message(
    global_expect_error(raw_delete_global(global)),
    ErrorKind::InvalidArgument,
    "global variable is still used",
  );
  global_expect_ok(raw_clear_initializer(holder));
  global_expect_bool(raw_value_has_uses(global), false);
  global_expect_ok(raw_delete_global(global));
  global_expect_ok(raw_delete_global(holder));

  let comdat = match raw_get_or_insert_comdat(module, "group") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("comdat creation must succeed"),
  };
  global_expect_u32(raw_get_comdat_selection_kind(comdat), 0u32);
  global_expect_ok(raw_set_comdat_selection_kind(comdat, 1u32));
  global_expect_u32(raw_get_comdat_selection_kind(comdat), 1u32);
  global_expect_kind(
    global_expect_error(raw_get_comdat_selection_kind(0usize as LLVMComdatRef)),
    ErrorKind::NullHandle,
  );
  let grouped = match raw_add_global(module, i32_type, "grouped", 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("grouped global creation must succeed"),
  };
  match raw_get_comdat(grouped) {
    Result::Ok(Option::None) => {}
    _ => panic("new global must have no comdat"),
  }
  global_expect_ok(raw_set_comdat(grouped, comdat));
  match raw_get_comdat(grouped) {
    Result::Ok(Option::Some(value)) => assert((value as usize) == (comdat as usize)),
    _ => panic("attached comdat must be returned"),
  }
  global_expect_ok(raw_clear_comdat(grouped));
  match raw_get_comdat(grouped) {
    Result::Ok(Option::None) => {}
    _ => panic("cleared comdat must be absent"),
  }
  global_expect_kind(
    global_expect_error(raw_set_comdat(grouped, 0usize as LLVMComdatRef)),
    ErrorKind::NullHandle,
  );
  global_expect_kind(
    global_expect_error(raw_get_or_insert_comdat(null_module, "group")),
    ErrorKind::NullHandle,
  );
  global_expect_kind(
    global_expect_error(raw_get_or_insert_comdat(module, "bad\u{0}comdat")),
    ErrorKind::NulInString,
  );
  global_expect_kind(
    global_expect_error(raw_set_linkage(null_value, 0u32)),
    ErrorKind::NullHandle,
  );

  raw_dispose_module(module);
  raw_dispose_context(context);
  raw_dispose_context(other_context);
}

@test
func raw_aliases_ifuncs_and_index_validation_cover_error_paths() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-global-targets") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let other_module = match raw_create_module(context, "raw-global-other") {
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
  let null_module = 0usize as LLVMModuleRef;
  let target = match raw_add_global(module, i32_type, "target", 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global target creation must succeed"),
  };
  let foreign_target = match raw_add_global(other_module, i32_type, "foreign", 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign target creation must succeed"),
  };
  let constant = match raw_int_constant(i32_type, 1u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };

  assert(raw_alias_count(module) == 0usize);
  assert(raw_alias_count(null_module) == 0usize);
  assert(raw_alias_at(module, 0usize).is_null());
  assert(raw_alias_at(null_module, 0usize).is_null());
  let alias = match raw_add_alias(module, i32_type, 0u32, target, "alias") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("alias creation must succeed"),
  };
  assert(raw_alias_count(module) == 1usize);
  assert((raw_alias_at(module, 0usize) as usize) == (alias as usize));
  assert(raw_alias_at(module, 1usize).is_null());
  global_expect_some_raw(raw_named_alias(module, "alias"), alias);
  match raw_named_alias(module, "missing") {
    Result::Ok(Option::None) => {}
    _ => panic("missing alias must be absent"),
  }
  global_expect_kind(
    global_expect_error(raw_named_alias(null_module, "alias")),
    ErrorKind::NullHandle,
  );
  global_expect_kind(
    global_expect_error(raw_named_alias(module, "bad\u{0}alias")),
    ErrorKind::NulInString,
  );
  global_expect_kind(
    global_expect_error(raw_add_alias(module, i32_type, 0u32, target, "bad\u{0}alias")),
    ErrorKind::NulInString,
  );
  global_expect_message(
    global_expect_error(raw_add_alias(module, i32_type, 0u32, constant, "bad")),
    ErrorKind::InvalidArgument,
    "alias target must be a pointer",
  );
  global_expect_message(
    global_expect_error(raw_add_alias(module, i32_type, 1u32, target, "bad_space")),
    ErrorKind::InvalidArgument,
    "alias target must be a pointer in the alias address space",
  );
  global_expect_message(
    global_expect_error(raw_add_alias(module, i32_type, 0u32, foreign_target, "bad_owner")),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  global_expect_some_raw(raw_alias_aliasee(alias), target);
  global_expect_ok(raw_set_alias_aliasee(alias, target));
  global_expect_message(
    global_expect_error(raw_alias_aliasee(target)),
    ErrorKind::InvalidArgument,
    "value is not a global alias",
  );
  global_expect_kind(
    global_expect_error(raw_alias_aliasee(0usize as LLVMValueRef)),
    ErrorKind::NullHandle,
  );

  let empty_params: *raw mut LLVMTypeRef = 0usize as *raw mut LLVMTypeRef;
  let ifunc_type = match raw_function_type(i32_type, empty_params, 0u32, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("ifunc type creation must succeed"),
  };
  let resolver_type = match raw_function_type(pointer_type, empty_params, 0u32, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("resolver type creation must succeed"),
  };
  let bad_resolver_type = match raw_function_type(i32_type, empty_params, 0u32, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("bad resolver type creation must succeed"),
  };
  let resolver = match raw_add_function(module, context, "resolver", resolver_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("resolver creation must succeed"),
  };
  let bad_resolver = match raw_add_function(module, context, "bad_resolver", bad_resolver_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("bad resolver creation must succeed"),
  };
  let foreign_resolver = match raw_add_function(
    other_module,
    context,
    "foreign_resolver",
    resolver_type,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign resolver creation must succeed"),
  };

  assert(raw_ifunc_count(module) == 0usize);
  assert(raw_ifunc_count(null_module) == 0usize);
  assert(raw_ifunc_at(module, 0usize).is_null());
  assert(raw_ifunc_at(null_module, 0usize).is_null());
  global_expect_message(
    global_expect_error(raw_add_ifunc(module, "bad", ifunc_type, 0u32, target)),
    ErrorKind::InvalidArgument,
    "ifunc resolver must be a function",
  );
  global_expect_message(
    global_expect_error(raw_add_ifunc(module, "bad", ifunc_type, 0u32, bad_resolver)),
    ErrorKind::InvalidArgument,
    "ifunc resolver must return a pointer",
  );
  global_expect_message(
    global_expect_error(raw_add_ifunc(module, "bad", ifunc_type, 1u32, resolver)),
    ErrorKind::InvalidArgument,
    "ifunc resolver return type address space does not match the ifunc",
  );
  global_expect_message(
    global_expect_error(raw_add_ifunc(module, "bad", ifunc_type, 0u32, foreign_resolver)),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  global_expect_message(
    global_expect_error(raw_add_ifunc(module, "bad\u{0}ifunc", ifunc_type, 0u32, resolver)),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  let ifunc = match raw_add_ifunc(module, "ifunc", ifunc_type, 0u32, resolver) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("ifunc creation must succeed"),
  };
  assert(raw_ifunc_count(module) == 1usize);
  assert((raw_ifunc_at(module, 0usize) as usize) == (ifunc as usize));
  assert(raw_ifunc_at(module, 1usize).is_null());
  global_expect_some_raw(raw_named_ifunc(module, "ifunc"), ifunc);
  match raw_named_ifunc(module, "missing") {
    Result::Ok(Option::None) => {}
    _ => panic("missing ifunc must be absent"),
  }
  global_expect_kind(
    global_expect_error(raw_named_ifunc(null_module, "ifunc")),
    ErrorKind::NullHandle,
  );
  global_expect_kind(
    global_expect_error(raw_named_ifunc(module, "bad\u{0}ifunc")),
    ErrorKind::NulInString,
  );
  global_expect_raw(raw_ifunc_resolver(ifunc), resolver);
  global_expect_ok(raw_set_ifunc_resolver(ifunc, resolver));
  global_expect_message(
    global_expect_error(raw_ifunc_resolver(target)),
    ErrorKind::InvalidArgument,
    "value is not a global ifunc",
  );
  global_expect_message(
    global_expect_error(raw_set_ifunc_resolver(ifunc, bad_resolver)),
    ErrorKind::InvalidArgument,
    "ifunc resolver must return a pointer",
  );
  global_expect_ok(raw_erase_ifunc(ifunc));
  assert(raw_ifunc_count(module) == 0usize);
  global_expect_message(
    global_expect_error(raw_erase_ifunc(target)),
    ErrorKind::InvalidArgument,
    "value is not a global ifunc",
  );

  raw_dispose_module(other_module);
  raw_dispose_module(module);
  raw_dispose_context(context);
}
