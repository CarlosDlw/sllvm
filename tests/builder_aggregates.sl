// Integration tests for aggregate, vector, selection, PHI, and typed value
// builders.

use sllvm::ArrayValue;
use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::ConstantValue;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Module;
use sllvm::Opcode;
use sllvm::Parameter;
use sllvm::PointerValue;
use sllvm::StructValue;
use sllvm::Type;
use sllvm::Value;
use sllvm::VectorValue;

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
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_pointer<'m, 'ctx>(
  result: Result<PointerValue<'m, 'ctx>, Error>,
) -> PointerValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("pointer operation must succeed"),
  }
}

func expect_struct<'m, 'ctx>(
  result: Result<StructValue<'m, 'ctx>, Error>,
) -> StructValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("struct conversion must succeed"),
  }
}

func expect_array<'m, 'ctx>(
  result: Result<ArrayValue<'m, 'ctx>, Error>,
) -> ArrayValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("array conversion must succeed"),
  }
}

func expect_vector<'m, 'ctx>(
  result: Result<VectorValue<'m, 'ctx>, Error>,
) -> VectorValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("vector conversion must succeed"),
  }
}

func expect_const<'ctx>(result: Result<ConstantValue<'ctx>, Error>) -> ConstantValue<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("constant construction must succeed"),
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
func aggregate_builders_emit_verified_ir_and_reject_invalid_operands() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-aggregates"));
  let void_type = expect_type(context.void_type());
  let i1_type = expect_type(context.int1_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let ptr_type = expect_type(context.pointer_type());
  let vec_i32_type = expect_type(context.vector_type(i32_type, 4u32));
  let vec_i32_two_type = expect_type(context.vector_type(i32_type, 2u32));
  let vec_i1_type = expect_type(context.vector_type(i1_type, 4u32));
  let struct_type = expect_type(context.struct_type(&[i32_type, i64_type][..], false));
  let array_type = expect_type(context.array_type(i32_type, 4u64));
  let params = [i1_type, i32_type, vec_i32_type, vec_i32_type, ptr_type];
  let function_type = expect_type(
    context.function_type(void_type, &params[..], true),
  );
  let function = expect_function(module.add_function("aggregates", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let then_block = expect_block(function.append_basic_block("then"));
  let else_block = expect_block(function.append_basic_block("else"));
  let merge = expect_block(function.append_basic_block("merge"));
  let mut builder = expect_builder(Builder::new(&module));

  let condition_int = expect_value(
    expect_parameter(function.param(0usize)).as_int_value(),
  );
  let condition = expect_value(condition_int.to_value());
  let value_b = expect_value(
    expect_parameter(function.param(2usize)).to_value(),
  );
  let value_c = expect_value(
    expect_parameter(function.param(3usize)).to_value(),
  );
  let va_list = expect_value(
    expect_parameter(function.param(4usize)).to_value(),
  );

  expect_ok(builder.position_at_end(entry));
  expect_value(builder.build_condbr(condition_int, then_block, else_block));

  expect_ok(builder.position_at_end(then_block));
  let eleven = expect_value(builder.int_constant(i32_type, 11));
  let eleven_value = expect_value(eleven.to_value());
  let branch_then = expect_value(builder.build_br(merge));

  expect_ok(builder.position_at_end(else_block));
  let twenty_two = expect_value(builder.int_constant(i32_type, 22));
  let twenty_two_value = expect_value(twenty_two.to_value());
  let branch_else = expect_value(builder.build_br(merge));

  expect_ok(builder.position_at_end(merge));
  let phi = expect_value(builder.build_phi(i32_type, "joined"));
  assert!(expect_value(phi.opcode()) == Opcode::Phi);
  expect_ok(phi.add_phi_incoming(eleven_value, then_block));
  expect_ok(phi.add_phi_incoming(twenty_two_value, else_block));
  assert_eq!(expect_value(phi.phi_incoming_count()), 2usize);
  let incoming_value = expect_value(phi.phi_incoming_value(0usize));
  let incoming_block = expect_value(phi.phi_incoming_block(0usize));
  assert_eq!(expect_string(incoming_block.name()).as_str(), "then");
  assert!(incoming_value.is_same(eleven_value));

  let wide = expect_value(builder.int_constant(i64_type, 5));
  let wide_value = expect_value(wide.to_value());
  assert_error(
    expect_error(phi.add_phi_incoming(wide_value, then_block)),
    ErrorKind::InvalidArgument,
    "phi incoming value type does not match phi type",
  );
  assert_error(
    expect_error(phi.add_phi_incoming(eleven_value, then_block)),
    ErrorKind::InvalidArgument,
    "phi already has an incoming entry for this block",
  );
  assert_error(
    expect_error(phi.phi_incoming_value(2usize)),
    ErrorKind::InvalidArgument,
    "phi incoming index 2 is out of bounds",
  );
  assert_error(
    expect_error(phi.phi_incoming_block(2usize)),
    ErrorKind::InvalidArgument,
    "phi incoming index 2 is out of bounds",
  );

  let selected = expect_value(
    builder.build_select(condition, eleven_value, twenty_two_value, "picked"),
  );
  assert!(expect_value(selected.opcode()) == Opcode::Select);
  assert_error(
    expect_error(selected.add_phi_incoming(eleven_value, then_block)),
    ErrorKind::InvalidArgument,
    "instruction is not a phi node",
  );
  let one = expect_value(builder.int_constant(i32_type, 1));
  let one_value = expect_value(one.to_value());
  assert_error(
    expect_error(builder.build_select(one_value, eleven_value, twenty_two_value, "bad")),
    ErrorKind::InvalidArgument,
    "select condition must be i1 or a vector of i1",
  );
  assert_error(
    expect_error(builder.build_select(condition, eleven_value, wide_value, "bad")),
    ErrorKind::InvalidArgument,
    "select values must have the same type",
  );
  let vector_i1_alloca = expect_pointer(builder.build_alloca(vec_i1_type, "cond_vec"));
  let vector_condition_instruction = expect_value(
    builder.build_load(vec_i1_type, vector_i1_alloca, "cond_load"),
  );
  let vector_condition = expect_value(vector_condition_instruction.to_value());
  assert_error(
    expect_error(builder.build_select(vector_condition, eleven_value, twenty_two_value, "bad")),
    ErrorKind::InvalidArgument,
    "select condition vector shape must match value shape",
  );

  let va_arg = expect_value(builder.build_va_arg(va_list, i32_type, "arg"));
  assert!(expect_value(va_arg.opcode()) == Opcode::VAArg);
  assert_error(
    expect_error(builder.build_va_arg(eleven_value, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "va_arg list must be a pointer value",
  );
  assert_error(
    expect_error(builder.build_va_arg(va_list, void_type, "bad")),
    ErrorKind::InvalidArgument,
    "va_arg type must be a sized first-class type",
  );

  let zero = expect_value(builder.int_constant(i32_type, 0));
  let zero_value = expect_value(zero.to_value());
  let extracted = expect_value(
    builder.build_extract_element(value_b, zero_value, "element"),
  );
  assert!(expect_value(extracted.opcode()) == Opcode::ExtractElement);
  let inserted = expect_value(
    builder.build_insert_element(value_b, one_value, zero_value, "inserted"),
  );
  assert!(expect_value(inserted.opcode()) == Opcode::InsertElement);
  assert_error(
    expect_error(builder.build_extract_element(eleven_value, zero_value, "bad")),
    ErrorKind::InvalidArgument,
    "extractelement operand must be a vector",
  );
  assert_error(
    expect_error(builder.build_extract_element(value_b, va_list, "bad")),
    ErrorKind::InvalidArgument,
    "extractelement index must be a scalar integer",
  );
  assert_error(
    expect_error(builder.build_insert_element(value_b, wide_value, zero_value, "bad")),
    ErrorKind::InvalidArgument,
    "insertelement element type does not match vector element type",
  );
  assert_error(
    expect_error(builder.build_insert_element(eleven_value, one_value, zero_value, "bad")),
    ErrorKind::InvalidArgument,
    "insertelement operand must be a vector",
  );

  let mask0 = expect_const(context.const_int(i32_type, 0u64, false));
  let mask1 = expect_const(context.const_int(i32_type, 1u64, false));
  let mask2 = expect_const(context.const_int(i32_type, 2u64, false));
  let mask3 = expect_const(context.const_int(i32_type, 3u64, false));
  let mask_constant = expect_const(
    context.const_vector(&[mask0, mask1, mask2, mask3][..]),
  );
  let mask = expect_value(mask_constant.to_value(&module));
  let shuffled = expect_value(
    builder.build_shuffle_vector(value_b, value_c, mask, "shuffled"),
  );
  assert!(expect_value(shuffled.opcode()) == Opcode::ShuffleVector);
  assert_error(
    expect_error(builder.build_shuffle_vector(value_b, value_c, value_b, "bad")),
    ErrorKind::InvalidArgument,
    "shufflevector mask must be a constant i32 vector",
  );
  let vec_two_slot = expect_pointer(builder.build_alloca(vec_i32_two_type, "vec_two_slot"));
  let vec_two_load = expect_value(builder.build_load(vec_i32_two_type, vec_two_slot, "vec_two"));
  let vec_two_value = expect_value(vec_two_load.to_value());
  assert_error(
    expect_error(builder.build_shuffle_vector(value_b, vec_two_value, mask, "bad")),
    ErrorKind::InvalidArgument,
    "shufflevector operands must have the same vector type",
  );

  let struct_alloca = expect_pointer(builder.build_alloca(struct_type, "pair"));
  let struct_load = expect_value(builder.build_load(struct_type, struct_alloca, "struct_value"));
  let struct_value = expect_value(struct_load.to_value());
  let extracted_field = expect_value(
    builder.build_extract_value(struct_value, 0u32, "field_zero"),
  );
  assert!(expect_value(extracted_field.opcode()) == Opcode::ExtractValue);
  let updated_struct = expect_value(
    builder.build_insert_value(struct_value, wide_value, 1u32, "updated"),
  );
  assert!(expect_value(updated_struct.opcode()) == Opcode::InsertValue);
  assert_error(
    expect_error(builder.build_extract_value(struct_value, 2u32, "bad")),
    ErrorKind::InvalidArgument,
    "aggregate index is out of range",
  );
  assert_error(
    expect_error(builder.build_insert_value(struct_value, wide_value, 0u32, "bad")),
    ErrorKind::InvalidArgument,
    "insertvalue element type does not match aggregate element type",
  );
  assert_error(
    expect_error(builder.build_extract_value(eleven_value, 0u32, "bad")),
    ErrorKind::InvalidArgument,
    "aggregate operand must be a struct or array",
  );
  let array_alloca = expect_pointer(builder.build_alloca(array_type, "array_slot"));
  let array_load = expect_value(builder.build_load(array_type, array_alloca, "array_value"));
  let array_value = expect_value(array_load.to_value());
  let extracted_array = expect_value(
    builder.build_extract_value(array_value, 1u32, "array_field"),
  );
  assert!(expect_value(extracted_array.opcode()) == Opcode::ExtractValue);

  expect_value(builder.build_ret_void());

  let used = [
    branch_then,
    branch_else,
    selected,
    va_arg,
    extracted,
    inserted,
    shuffled,
    extracted_field,
    updated_struct,
  ];
  assert_eq!(used.len(), 9usize);

  let text = expect_ir(&module);
  assert!(text.contains("phi i32"));
  assert!(text.contains("select i1 %0, i32 11, i32 22"));
  assert!(text.contains("va_arg ptr"));
  assert!(text.contains("extractelement <4 x i32>"));
  assert!(text.contains("insertelement <4 x i32>"));
  assert!(text.contains("shufflevector <4 x i32>"));
  assert!(text.contains("extractvalue { i32, i64 }"));
  assert!(text.contains("insertvalue { i32, i64 }"));
  assert!(text.contains("extractvalue [4 x i32]"));
}

@test
func typed_value_handles_validate_and_become_stale_after_erase() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "typed-values"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let ptr_type = expect_type(context.pointer_type());
  let vec_i32_type = expect_type(context.vector_type(i32_type, 4u32));
  let struct_type = expect_type(context.struct_type(&[i32_type, i64_type][..], false));
  let array_type = expect_type(context.array_type(i32_type, 4u64));
  let params = [ptr_type, i32_type, struct_type, array_type, vec_i32_type];
  let function_type = expect_type(
    context.function_type(void_type, &params[..], false),
  );
  let function = expect_function(module.add_function("typed", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  let pointer_param = expect_parameter(function.param(0usize));
  let int_param = expect_parameter(function.param(1usize));
  let struct_param = expect_parameter(function.param(2usize));
  let array_param = expect_parameter(function.param(3usize));
  let vector_param = expect_parameter(function.param(4usize));

  let pointer_value = expect_value(pointer_param.as_pointer_value());
  assert_eq!(expect_value(pointer_value.address_space()), 0u32);
  let pointer_type = expect_value(pointer_value.value_type());
  assert!(pointer_type.is_same(ptr_type));
  expect_ok(pointer_value.set_name("p"));
  assert_eq!(expect_string(pointer_value.name()).as_str(), "p");
  assert!(pointer_value.is_same(pointer_value));
  let pointer_as_value = expect_value(pointer_value.to_value());
  assert!(expect_value(pointer_as_value.to_pointer_value()).is_same(pointer_value));
  assert_error(
    expect_error(pointer_param.as_struct_value()),
    ErrorKind::InvalidArgument,
    "value is not a struct",
  );

  let struct_value = expect_value(struct_param.as_struct_value());
  let struct_value_type = expect_value(struct_value.value_type());
  assert!(struct_value_type.is_same(struct_type));
  expect_ok(struct_value.set_name("s"));
  assert_eq!(expect_string(struct_value.name()).as_str(), "s");
  let struct_as_value = expect_value(struct_value.to_value());
  assert!(expect_value(struct_as_value.to_struct_value()).is_same(struct_value));

  let array_value = expect_value(array_param.as_array_value());
  assert_eq!(expect_value(array_value.element_count()), 4u64);
  let array_value_type = expect_value(array_value.value_type());
  assert!(array_value_type.is_same(array_type));
  let array_as_value = expect_value(array_value.to_value());
  assert!(expect_value(array_as_value.to_array_value()).is_same(array_value));

  let vector_value = expect_value(vector_param.as_vector_value());
  assert_eq!(expect_value(vector_value.element_count()), 4u32);
  let vector_value_type = expect_value(vector_value.value_type());
  assert!(vector_value_type.is_same(vec_i32_type));
  let vector_as_value = expect_value(vector_value.to_value());
  assert!(expect_value(vector_as_value.to_vector_value()).is_same(vector_value));

  let int_value = expect_value(int_param.as_int_value());
  let int_as_value = expect_value(int_value.to_value());
  assert_error(
    expect_error(int_param.as_pointer_value()),
    ErrorKind::InvalidArgument,
    "value is not a pointer",
  );
  assert_error(
    expect_error(int_param.as_array_value()),
    ErrorKind::InvalidArgument,
    "value is not an array",
  );
  assert_error(
    expect_error(int_param.as_vector_value()),
    ErrorKind::InvalidArgument,
    "value is not a vector",
  );
  assert_error(
    expect_error(int_as_value.to_pointer_value()),
    ErrorKind::InvalidArgument,
    "value is not a pointer",
  );

  let loaded_struct = expect_value(builder.build_load(struct_type, expect_pointer(builder.build_alloca(struct_type, "struct_slot")), "loaded_struct"));
  let loaded_struct_value = expect_struct(loaded_struct.as_struct_value());
  assert_eq!(expect_string(loaded_struct_value.name()).as_str(), "loaded_struct");
  let loaded_array = expect_value(builder.build_load(array_type, expect_pointer(builder.build_alloca(array_type, "array_slot")), "loaded_array"));
  let loaded_array_value = expect_array(loaded_array.as_array_value());
  assert_eq!(expect_value(loaded_array_value.element_count()), 4u64);
  let vector_slot = expect_pointer(builder.build_alloca(vec_i32_type, "vector_slot"));
  let loaded_vector = expect_value(builder.build_load(vec_i32_type, vector_slot, "loaded_vector"));
  let stale_vector_value = expect_vector(loaded_vector.as_vector_value());
  assert_eq!(expect_value(stale_vector_value.element_count()), 4u32);

  expect_ok(loaded_vector.erase_from_parent());
  assert_error(
    expect_error(stale_vector_value.value_type()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error(stale_vector_value.to_value()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error(loaded_vector.as_vector_value()),
    ErrorKind::InvalidArgument,
    "instruction is no longer valid",
  );

  let no_plain_params: [Type; 0] = [];
  let plain_type = expect_type(
    context.function_type(void_type, &no_plain_params[..], false),
  );
  let non_vararg_function = expect_function(module.add_function("plain", plain_type));
  let non_vararg_entry = expect_block(non_vararg_function.append_basic_block("entry"));
  expect_ok(builder.position_at_end(entry));
  expect_value(builder.build_ret_void());
  expect_ok(builder.position_at_end(non_vararg_entry));
  assert_error(
    expect_error(builder.build_va_arg(
      expect_value(expect_parameter(function.param(0usize)).to_value()),
      i32_type,
      "bad",
    )),
    ErrorKind::InvalidArgument,
    "va_arg requires a variadic function",
  );
  expect_value(builder.build_ret_void());

  let used: [Value; 4] = [
    pointer_as_value,
    struct_as_value,
    array_as_value,
    vector_as_value,
  ];
  assert_eq!(used.len(), 4usize);

  let text = expect_ir(&module);
  assert!(text.contains("load { i32, i64 }"));
  assert!(text.contains("load [4 x i32]"));
}
