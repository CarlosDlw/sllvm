// Unit tests for the private builder, signature, and block-parent FFI layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func raw_expect_builder_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw builder operation must fail"),
    Result::Err(error) => error,
  }
}

func raw_expect_usize(result: Result<usize, Error>) -> usize {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the raw count query must succeed"),
  }
}

func raw_expect_bool(result: Result<bool, Error>) -> bool {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the raw flag query must succeed"),
  }
}

@test
func raw_builder_lifecycle_positions_and_ret_instructions_work() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "raw-builder") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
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
  let function = match raw_add_function(module, context, "answer", function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function creation must succeed"),
  };
  let return_type = match raw_function_return_type(function) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function return type query must succeed"),
  };
  assert((return_type as usize) == (i32_type as usize));
  assert(raw_expect_usize(raw_function_type_param_count(function_type)) == 0usize);
  assert(!raw_expect_bool(raw_function_type_is_vararg(function_type)));
  let param_types = match raw_function_type_param_types(function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function parameter types query must succeed"),
  };
  assert(param_types.len() == 0usize);
  let entry = match raw_append_basic_block(context, function, "entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("entry block creation must succeed"),
  };
  assert(!raw_block_has_terminator(entry));
  match raw_block_parent_function(entry) {
    Result::Ok(parent) => {
      assert((parent as usize) == (function as usize));
    }
    Result::Err(_) => panic("block parent read must succeed"),
  }
  let builder = match raw_create_builder(context) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  assert(raw_builder_insert_block(builder).is_null());
  match raw_clear_insertion_position(builder) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("clearing an empty position must succeed"),
  }
  match raw_position_builder_at_end(builder, entry) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("positioning must succeed"),
  }
  assert((raw_builder_insert_block(builder) as usize) == (entry as usize));
  let forty_two = match raw_int_constant(i32_type, 42u64, false) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant creation must succeed"),
  };
  let nul_add = raw_expect_builder_error(raw_build_add(
    builder,
    forty_two,
    forty_two,
    "bad\u{0}name",
  ));
  let nul_add_kind = nul_add.kind();
  assert(nul_add_kind == ErrorKind::NulInString);
  let ret = match raw_build_ret(builder, forty_two) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("ret construction must succeed"),
  };
  assert(raw_value_is_instruction(ret));
  match raw_instruction_parent(ret) {
    Result::Ok(parent) => {
      assert((parent as usize) == (entry as usize));
    }
    Result::Err(_) => panic("instruction parent read must succeed"),
  }
  assert(raw_block_has_terminator(entry));
  raw_dispose_builder(builder);
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_function_signature_queries_are_validated() {
  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let i32_type = match raw_integer_type(context, 32u32) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer type creation must succeed"),
  };
  let mut params = match Vec::<LLVMTypeRef>::try_with_capacity(1usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter vector allocation must succeed"),
  };
  params.push(i32_type);
  let function_type = match raw_function_type(
    i32_type,
    params.as_mut_ptr(),
    1u32,
    true,
  ) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function type creation must succeed"),
  };
  assert(raw_expect_usize(raw_function_type_param_count(function_type)) == 1usize);
  assert(raw_expect_bool(raw_function_type_is_vararg(function_type)));
  let param_types = match raw_function_type_param_types(function_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function parameter types query must succeed"),
  };
  assert(param_types.len() == 1usize);
  let first_type = match param_types.get(0usize) {
    Option::Some(value) => *value,
    Option::None => panic("the first parameter type must exist"),
  };
  assert((first_type as usize) == (i32_type as usize));
  let null_value = 0usize as LLVMValueRef;
  assert(raw_expect_builder_error(raw_function_return_type(null_value)).kind() == ErrorKind::NullHandle);
  let non_function = raw_expect_builder_error(raw_function_type_param_count(i32_type));
  let non_function_kind = non_function.kind();
  assert(non_function_kind == ErrorKind::InvalidArgument);
  match non_function.message() {
    Option::Some(message) => assert_eq!(message, "type is not a function type"),
    Option::None => panic("the error must carry its message"),
  }
  assert(raw_expect_builder_error(raw_function_type_param_count(0usize as LLVMTypeRef)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_function_type_is_vararg(0usize as LLVMTypeRef)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_function_type_param_types(0usize as LLVMTypeRef)).kind() == ErrorKind::NullHandle);
  assert(raw_block_parent_function(0usize as LLVMBasicBlockRef).is_err());
  raw_dispose_context(context);
}

@test
func raw_builder_null_handles_are_rejected() {
  let null_builder = 0usize as LLVMBuilderRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  let null_value = 0usize as LLVMValueRef;
  let null_type = 0usize as LLVMTypeRef;
  let null_args = 0usize as *raw mut LLVMValueRef;
  let null_context = 0usize as LLVMContextRef;
  assert(raw_builder_insert_block(null_builder).is_null());
  assert(raw_expect_builder_error(raw_create_builder(null_context)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_position_builder_at_end(null_builder, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_position_builder_before(null_builder, null_value)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_clear_insertion_position(null_builder)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_ret_void(null_builder)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_ret(null_builder, null_value)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_br(null_builder, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_cond_br(null_builder, null_value, null_block, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_unreachable(null_builder)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_call(null_builder, null_type, null_value, null_args, 0usize, "call")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_add(null_builder, null_value, null_value, "add")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sub(null_builder, null_value, null_value, "sub")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_mul(null_builder, null_value, null_value, "mul")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sdiv(null_builder, null_value, null_value, "sdiv")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_udiv(null_builder, null_value, null_value, "udiv")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_srem(null_builder, null_value, null_value, "srem")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_urem(null_builder, null_value, null_value, "urem")).kind() == ErrorKind::NullHandle);
  raw_dispose_builder(null_builder);
}

@test
func raw_extended_builder_wrappers_reject_null_handles() {
  let null_builder = 0usize as LLVMBuilderRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  let null_value = 0usize as LLVMValueRef;
  let null_type = 0usize as LLVMTypeRef;
  let null_attr = 0usize as LLVMAttributeRef;
  let null_args = 0usize as *raw mut LLVMValueRef;
  let null_blocks = 0usize as *raw mut LLVMBasicBlockRef;
  assert(raw_expect_builder_error(raw_build_add_flags(null_builder, null_value, null_value, "add", true, false, false)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sub_flags(null_builder, null_value, null_value, "sub", true, false, false)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_mul_flags(null_builder, null_value, null_value, "mul", false, true, false)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sdiv_flags(null_builder, null_value, null_value, "sdiv", false, false, true)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_udiv_flags(null_builder, null_value, null_value, "udiv", false, false, true)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_shl_flags(null_builder, null_value, null_value, "shl", true, false, false)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_lshr_flags(null_builder, null_value, null_value, "lshr", false, false, true)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_ashr_flags(null_builder, null_value, null_value, "ashr", false, false, true)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_and(null_builder, null_value, null_value, "and")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_or(null_builder, null_value, null_value, "or")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_xor(null_builder, null_value, null_value, "xor")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fadd(null_builder, null_value, null_value, "fadd", 0u32)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fsub(null_builder, null_value, null_value, "fsub", 0u32)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fmul(null_builder, null_value, null_value, "fmul", 0u32)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fdiv(null_builder, null_value, null_value, "fdiv", 0u32)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_frem(null_builder, null_value, null_value, "frem", 0u32)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fneg(null_builder, null_value, "fneg", 0u32)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_icmp(null_builder, 32u32, null_value, null_value, "icmp")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fcmp(null_builder, 1u32, null_value, null_value, "fcmp")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_trunc(null_builder, null_value, null_type, "trunc")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_zext(null_builder, null_value, null_type, "zext")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sext(null_builder, null_value, null_type, "sext")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fptrunc(null_builder, null_value, null_type, "fptrunc")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fpext(null_builder, null_value, null_type, "fpext")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fptoui(null_builder, null_value, null_type, "fptoui")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_fptosi(null_builder, null_value, null_type, "fptosi")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_uitofp(null_builder, null_value, null_type, "uitofp")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_sitofp(null_builder, null_value, null_type, "sitofp")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_ptrtoint(null_builder, null_value, null_type, "ptrtoint")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_inttoptr(null_builder, null_value, null_type, "inttoptr")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_bitcast(null_builder, null_value, null_type, "bitcast")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_addrspacecast(null_builder, null_value, null_type, "addrspacecast")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_freeze(null_builder, null_value, "freeze")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_switch(null_builder, null_value, null_block, 1usize)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_add_switch_case(null_value, null_value, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_indirectbr(null_builder, null_value, 1usize)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_add_indirect_destination(null_value, null_block)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_invoke2(null_builder, null_type, null_value, null_args, 0usize, null_block, null_block, "inv")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_resume(null_builder, null_value)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_callbr(null_builder, null_type, null_value, null_block, null_blocks, 1usize, null_args, 0usize, "cbr")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_build_landingpad(null_builder, null_type, 0usize, "lp")).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_add_landingpad_clause(null_value, null_value)).kind() == ErrorKind::NullHandle);
  assert(raw_expect_builder_error(raw_set_landingpad_cleanup(null_value, true)).kind() == ErrorKind::NullHandle);
  assert(null_attr.is_null());
}
