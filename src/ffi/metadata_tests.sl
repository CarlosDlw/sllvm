// Unit tests for the private metadata, named metadata, module flag, and
// attachment FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func md_test_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw metadata operation must fail"),
    Result::Err(error) => error,
  }
}

func md_test_context() -> LLVMContextRef {
  match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func md_test_module(context: LLVMContextRef, name: *str) -> LLVMModuleRef {
  match raw_create_module(context, name) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  }
}

func md_test_i32(context: LLVMContextRef) -> LLVMTypeRef {
  match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  }
}

func md_test_function(
  module: LLVMModuleRef,
  context: LLVMContextRef,
  name: *str,
) -> LLVMValueRef {
  let i32_type = md_test_i32(context);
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
  match raw_add_function(module, context, name, function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  }
}

func md_test_ret(
  context: LLVMContextRef,
  function: LLVMValueRef,
) -> LLVMValueRef {
  let entry = match raw_append_basic_block(context, function, "entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let builder = match raw_create_builder(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  match raw_position_builder_at_end(builder, entry) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("builder positioning must succeed"),
  };
  let i32_type = md_test_i32(context);
  let zero = match raw_int_constant(i32_type, 0u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };
  let ret = match raw_build_ret(builder, zero) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("return construction must succeed"),
  };
  raw_dispose_builder(builder);
  ret
}

func md_test_node(context: LLVMContextRef) -> LLVMMetadataRef {
  let text = match raw_md_string(context, "node-text") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  let mut operands = Vec::<LLVMMetadataRef>::new();
  operands.push(text);
  match raw_md_node(context, operands.as_mut_ptr(), 1usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata node creation must succeed"),
  }
}

@test
func raw_metadata_kind_ids_and_kinds_validate_inputs() {
  let context = md_test_context();
  let null_context = 0usize as LLVMContextRef;
  let null_error = md_test_expect_error(raw_metadata_kind_id(null_context, "tbaa"));
  assert(null_error.kind() == ErrorKind::NullHandle);
  let empty_error = md_test_expect_error(raw_metadata_kind_id(context, ""));
  assert(empty_error.kind() == ErrorKind::InvalidArgument);
  let bang_error = md_test_expect_error(raw_metadata_kind_id(context, "!tbaa"));
  assert(bang_error.kind() == ErrorKind::InvalidArgument);
  let nul_error = md_test_expect_error(raw_metadata_kind_id(context, "ta\u{0}ba"));
  assert(nul_error.kind() == ErrorKind::NulInString);
  let first = match raw_metadata_kind_id(context, "tbaa") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("kind id lookup must succeed"),
  };
  let second = match raw_metadata_kind_id(context, "tbaa") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("kind id lookup must succeed"),
  };
  assert(first == second);

  let string = match raw_md_string(context, "kind") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  assert(raw_metadata_kind(string) == 0u32);
  assert(!metadata_kind_is_mdnode(raw_metadata_kind(string)));
  let node = md_test_node(context);
  assert(raw_metadata_kind(node) == 4u32);
  assert(metadata_kind_is_mdnode(raw_metadata_kind(node)));
  assert(metadata_kind_is_mdnode(5u32));
  assert(metadata_kind_is_mdnode(37u32));
  assert(!metadata_kind_is_mdnode(38u32));
  raw_dispose_context(context);
}

@test
func raw_named_metadata_wrappers_work_and_validate() {
  let context = md_test_context();
  let module = md_test_module(context, "raw-named");
  let other_module = md_test_module(context, "raw-named-other");
  let null_module = 0usize as LLVMModuleRef;
  assert(md_test_expect_error(raw_named_metadata(null_module, "a")).kind() == ErrorKind::NullHandle);
  assert(md_test_expect_error(raw_named_metadata(module, "")).kind() == ErrorKind::InvalidArgument);
  assert(md_test_expect_error(raw_named_metadata(module, "!a")).kind() == ErrorKind::InvalidArgument);
  assert(md_test_expect_error(raw_named_metadata(module, "a\u{0}b")).kind() == ErrorKind::NulInString);
  assert(md_test_expect_error(raw_named_metadata_first(null_module)).kind() == ErrorKind::NullHandle);
  assert(md_test_expect_error(raw_named_metadata_last(null_module)).kind() == ErrorKind::NullHandle);
  match raw_named_metadata(module, "missing") {
    Result::Ok(Option::None) => {}
    _ => panic("missing named metadata must be absent"),
  }
  let first = match raw_named_metadata_or_insert(module, "first") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("named metadata insertion must succeed"),
  };
  let duplicate = match raw_named_metadata_or_insert(module, "first") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("named metadata insertion must succeed"),
  };
  assert((first as usize) == (duplicate as usize));
  let name = match raw_named_metadata_name(first) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("named metadata name read must succeed"),
  };
  assert(name.as_str() == "first");
  assert(raw_named_metadata_node_operand_count(module, first).unwrap() == 0usize);
  assert(raw_named_metadata_node_operands(module, first).unwrap().len() == 0usize);
  match raw_named_metadata_operands(module, "missing") {
    Result::Ok(Option::None) => {}
    _ => panic("missing named metadata operands must be absent"),
  }
  let string = match raw_md_string(context, "text") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  let node = md_test_node(context);
  let non_node = md_test_expect_error(raw_named_metadata_add_operand(module, "first", string));
  assert(non_node.kind() == ErrorKind::InvalidArgument);
  match raw_named_metadata_node_add_operand(module, first, string) {
    Result::Ok(_) => panic("a string cannot be a named metadata operand"),
    Result::Err(error) => assert(error.kind() == ErrorKind::InvalidArgument),
  }
  match raw_named_metadata_add_operand(module, "first", node) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("named metadata operand append must succeed"),
  }
  assert(raw_named_metadata_node_operand_count(module, first).unwrap() == 1usize);
  assert(raw_named_metadata_node_operands(module, first).unwrap().len() == 1usize);
  match raw_named_metadata_operands(module, "first") {
    Result::Ok(Option::Some(items)) => assert(items.len() == 1usize),
    _ => panic("existing named metadata operands must be returned"),
  }
  match raw_named_metadata_node_add_operand(module, first, node) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("named metadata node append must succeed"),
  }
  assert(raw_named_metadata_node_operand_count(module, first).unwrap() == 2usize);
  match raw_named_metadata_add_operand(module, "created", node) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("named metadata auto-insertion must succeed"),
  }
  match raw_named_metadata(module, "created") {
    Result::Ok(Option::Some(created)) => {
      assert(raw_named_metadata_node_operand_count(module, created).unwrap() == 1usize);
    }
    _ => panic("auto-inserted named metadata must exist"),
  }
  let first_node = match raw_named_metadata_first(module) {
    Result::Ok(Option::Some(value)) => value,
    _ => panic("first named metadata must exist"),
  };
  let previous = match raw_named_metadata_previous(first_node) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("previous named metadata query must succeed"),
  };
  assert(previous.is_none());
  let next = match raw_named_metadata_next(first_node) {
    Result::Ok(Option::Some(value)) => value,
    _ => panic("second named metadata must exist"),
  };
  let next_again = match raw_named_metadata_next(next) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("next named metadata query must succeed"),
  };
  assert(next_again.is_none());
  let last = match raw_named_metadata_last(module) {
    Result::Ok(Option::Some(value)) => value,
    _ => panic("last named metadata must exist"),
  };
  assert((last as usize) == (next as usize));
  let mismatched = md_test_expect_error(raw_named_metadata_node_operand_count(
    other_module,
    first,
  ));
  assert(mismatched.kind() == ErrorKind::InvalidArgument);
  assert(md_test_expect_error(raw_named_metadata_name(0usize as LLVMNamedMDNodeRef)).kind() == ErrorKind::NullHandle);
  raw_dispose_module(other_module);
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_module_flag_wrappers_copy_entries_and_validate() {
  let context = md_test_context();
  let module = md_test_module(context, "raw-flags");
  let null_module = 0usize as LLVMModuleRef;
  assert(md_test_expect_error(raw_module_flags(null_module)).kind() == ErrorKind::NullHandle);
  assert(md_test_expect_error(raw_module_flag(null_module, "key")).kind() == ErrorKind::NullHandle);
  assert(raw_module_flags(module).unwrap().len() == 0usize);
  match raw_module_flag(module, "missing") {
    Result::Ok(Option::None) => {}
    _ => panic("missing module flag must be absent"),
  }
  let text = match raw_md_string(context, "flag-value") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  let node = md_test_node(context);
  let empty = md_test_expect_error(raw_add_module_flag(module, 3u32, "", text));
  assert(empty.kind() == ErrorKind::InvalidArgument);
  let bang_key = md_test_expect_error(raw_add_module_flag(module, 3u32, "!key", text));
  assert(bang_key.kind() == ErrorKind::InvalidArgument);
  let nul_key = md_test_expect_error(raw_add_module_flag(module, 3u32, "a\u{0}b", text));
  assert(nul_key.kind() == ErrorKind::NulInString);
  let bad_behavior = md_test_expect_error(raw_add_module_flag(module, 6u32, "key", text));
  assert(bad_behavior.kind() == ErrorKind::InvalidArgument);
  let null_value = md_test_expect_error(raw_add_module_flag(
    module,
    3u32,
    "key",
    0usize as LLVMMetadataRef,
  ));
  assert(null_value.kind() == ErrorKind::NullHandle);
  let append_string = md_test_expect_error(raw_add_module_flag(module, 4u32, "append", text));
  assert(append_string.kind() == ErrorKind::InvalidArgument);
  assert(raw_add_module_flag(module, 3u32, "override", text).is_ok());
  assert(raw_add_module_flag(module, 4u32, "append", node).is_ok());
  let flags = match raw_module_flags(module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module flag copying must succeed"),
  };
  assert(flags.len() == 2usize);
  assert(flags[0].behavior == 3u32);
  assert(flags[0].key.as_str() == "override");
  assert(raw_metadata_kind(flags[0].value) == 0u32);
  assert(flags[1].behavior == 4u32);
  assert(flags[1].key.as_str() == "append");
  assert(raw_metadata_kind(flags[1].value) == 4u32);
  match raw_module_flag(module, "override") {
    Result::Ok(Option::Some(value)) => assert(raw_metadata_kind(value) == 0u32),
    _ => panic("override flag query must succeed"),
  }
  match raw_module_flag(module, "append") {
    Result::Ok(Option::Some(value)) => assert(raw_metadata_kind(value) == 4u32),
    _ => panic("append flag query must succeed"),
  }
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_attachment_wrappers_work_and_validate() {
  let context = md_test_context();
  let module = md_test_module(context, "raw-attachments");
  let other_module = md_test_module(context, "raw-attachments-other");
  let function = md_test_function(module, context, "f");
  let ret = md_test_ret(context, function);
  let i32_type = md_test_i32(context);
  let global = match raw_add_global(module, i32_type, "g", 0u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  };
  let other_function = md_test_function(other_module, context, "g");
  let string = match raw_md_string(context, "attachment-text") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("metadata string creation must succeed"),
  };
  let node = md_test_node(context);
  let kind = match raw_metadata_kind_id(context, "sllvm.attach") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("kind id lookup must succeed"),
  };

  let null_instruction_set = md_test_expect_error(raw_instruction_set_metadata(
    context,
    0usize as LLVMValueRef,
    kind,
    node,
  ));
  assert(null_instruction_set.kind() == ErrorKind::NullHandle);
  let wrong_kind_set = md_test_expect_error(raw_instruction_set_metadata(
    context,
    function,
    kind,
    node,
  ));
  assert(wrong_kind_set.kind() == ErrorKind::InvalidArgument);
  let non_node_set = md_test_expect_error(raw_instruction_set_metadata(
    context,
    ret,
    kind,
    string,
  ));
  assert(non_node_set.kind() == ErrorKind::InvalidArgument);
  let null_set = md_test_expect_error(raw_instruction_set_metadata(
    context,
    ret,
    kind,
    0usize as LLVMMetadataRef,
  ));
  assert(null_set.kind() == ErrorKind::NullHandle);
  let null_context_set = md_test_expect_error(raw_instruction_set_metadata(
    0usize as LLVMContextRef,
    ret,
    kind,
    node,
  ));
  assert(null_context_set.kind() == ErrorKind::NullHandle);
  match raw_instruction_metadata(ret, kind) {
    Result::Ok(Option::None) => {}
    _ => panic("missing instruction attachment must be absent"),
  }
  assert(raw_instruction_metadata_entries(ret).unwrap().len() == 0usize);
  assert(raw_instruction_set_metadata(context, ret, kind, node).is_ok());
  match raw_instruction_metadata(ret, kind) {
    Result::Ok(Option::Some(value)) => assert((value as usize) == (node as usize)),
    _ => panic("instruction attachment must be readable"),
  }
  let instruction_entries = match raw_instruction_metadata_entries(ret) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("instruction attachment copying must succeed"),
  };
  assert(instruction_entries.len() == 1usize);
  assert(instruction_entries[0].kind == kind);
  assert((instruction_entries[0].metadata as usize) == (node as usize));
  assert(raw_instruction_erase_metadata(ret, kind).is_ok());
  match raw_instruction_metadata(ret, kind) {
    Result::Ok(Option::None) => {}
    _ => panic("erased instruction attachment must be absent"),
  }
  assert(md_test_expect_error(raw_instruction_metadata(function, kind)).kind() == ErrorKind::InvalidArgument);
  assert(md_test_expect_error(raw_instruction_metadata_entries(function)).kind() == ErrorKind::InvalidArgument);

  match raw_global_metadata(global, kind) {
    Result::Ok(Option::None) => {}
    _ => panic("missing global attachment must be absent"),
  }
  let non_node_global = md_test_expect_error(raw_global_set_metadata(global, kind, string));
  assert(non_node_global.kind() == ErrorKind::InvalidArgument);
  let null_global_set = md_test_expect_error(raw_global_set_metadata(
    global,
    kind,
    0usize as LLVMMetadataRef,
  ));
  assert(null_global_set.kind() == ErrorKind::NullHandle);
  let wrong_global = md_test_expect_error(raw_global_set_metadata(ret, kind, node));
  assert(wrong_global.kind() == ErrorKind::InvalidArgument);
  assert(raw_global_set_metadata(global, kind, node).is_ok());
  match raw_global_metadata(global, kind) {
    Result::Ok(Option::Some(value)) => assert((value as usize) == (node as usize)),
    _ => panic("global attachment must be readable"),
  }
  let global_entries = match raw_global_metadata_entries(global) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global attachment copying must succeed"),
  };
  assert(global_entries.len() == 1usize);
  assert(global_entries[0].kind == kind);
  assert((global_entries[0].metadata as usize) == (node as usize));
  assert(raw_global_erase_metadata(global, kind).is_ok());
  match raw_global_metadata(global, kind) {
    Result::Ok(Option::None) => {}
    _ => panic("erased global attachment must be absent"),
  }
  assert(md_test_expect_error(raw_global_set_metadata(ret, kind, node)).kind() == ErrorKind::InvalidArgument);
  assert(md_test_expect_error(raw_global_metadata_entries(0usize as LLVMValueRef)).kind() == ErrorKind::NullHandle);
  raw_dispose_module(other_module);
  raw_dispose_module(module);
  raw_dispose_context(context);
}
