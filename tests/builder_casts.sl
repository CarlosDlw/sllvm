// Integration tests for cast and freeze builders, including validation
// errors for wrong categories, widths, address spaces, and contexts.

use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::IntValue;
use sllvm::Module;
use sllvm::Parameter;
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
func casts_cover_every_public_cast_and_verify_ir() {
  let context = expect_context(Context::new());
  let other_context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-casts"));
  let other_module = expect_module(Module::new(&context, "builder-casts-other"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let float_type = expect_type(context.float_type());
  let double_type = expect_type(context.double_type());
  let pointer_type = expect_type(context.pointer_type());
  let space1_type = expect_type(context.pointer_type_with_address_space(1u32));
  let vector_type = expect_type(context.vector_type(i32_type, 2u32));
  let struct_type = expect_type(context.struct_type(&[i32_type, i32_type][..], false));
  let scalable_type = expect_type(context.scalable_vector_type(i32_type, 2u32));
  let params = [
    i32_type,
    i64_type,
    float_type,
    double_type,
    pointer_type,
    vector_type,
    struct_type,
    scalable_type,
  ];
  let function_type = expect_type(context.function_type(void_type, &params[..], false));
  let function = expect_function(module.add_function("casts", function_type));
  let i32_param = expect_parameter(function.param(0usize));
  let i64_param = expect_parameter(function.param(1usize));
  let float_param = expect_parameter(function.param(2usize));
  let double_param = expect_parameter(function.param(3usize));
  let pointer_param = expect_parameter(function.param(4usize));
  let vector_param = expect_parameter(function.param(5usize));
  let struct_param = expect_parameter(function.param(6usize));
  let scalable_param = expect_parameter(function.param(7usize));
  let x = match i32_param.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i32 conversion must succeed"),
  };
  let wide = match i64_param.as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("i64 conversion must succeed"),
  };
  let f32_value = match float_param.as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("float conversion must succeed"),
  };
  let f64_value = match double_param.as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("double conversion must succeed"),
  };
  let x_value = expect_value(x.to_value());
  let f32_generic = expect_value(f32_value.to_value());
  let pointer_value = expect_value(pointer_param.to_value());
  let vector_value = expect_value(vector_param.to_value());
  let struct_value = expect_value(struct_param.to_value());
  let scalable_value = expect_value(scalable_param.to_value());
  let entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  expect_value(builder.build_trunc(wide, i32_type, "trunc"));
  expect_value(builder.build_zext(x, i64_type, "zext"));
  expect_value(builder.build_sext(x, i64_type, "sext"));
  expect_value(builder.build_fptrunc(f64_value, float_type, "fptrunc"));
  expect_value(builder.build_fpext(f32_value, double_type, "fpext"));
  expect_value(builder.build_fptoui(f32_value, i32_type, "fptoui"));
  expect_value(builder.build_fptosi(f64_value, i64_type, "fptosi"));
  expect_value(builder.build_uitofp(x, float_type, "uitofp"));
  expect_value(builder.build_sitofp(x, double_type, "sitofp"));
  expect_value(builder.build_ptrtoint(pointer_value, i64_type, "ptrtoint"));
  expect_value(builder.build_inttoptr(wide, pointer_type, "inttoptr"));
  expect_value(builder.build_bitcast(x_value, float_type, "int_as_float"));
  expect_value(builder.build_bitcast(f32_generic, i32_type, "float_as_int"));
  expect_value(builder.build_bitcast(vector_value, i64_type, "vec_as_int"));
  expect_value(builder.build_bitcast(pointer_value, pointer_type, "ptr_same"));
  expect_value(builder.build_addrspacecast(pointer_value, space1_type, "to_space1"));
  expect_value(builder.build_freeze(x_value, "freeze_int"));
  expect_value(builder.build_freeze(pointer_value, "freeze_ptr"));
  expect_value(builder.build_freeze(vector_value, "freeze_vec"));

  // Validation errors.
  assert_error(
    expect_error(builder.build_trunc(x, i64_type, "bad")),
    ErrorKind::InvalidArgument,
    "trunc requires source width greater than destination width",
  );
  assert_error(
    expect_error(builder.build_trunc(wide, float_type, "bad")),
    ErrorKind::InvalidArgument,
    "trunc destination must be an integer type",
  );
  assert_error(
    expect_error(builder.build_zext(x, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "zext requires destination width greater than source width",
  );
  assert_error(
    expect_error(builder.build_zext(x, float_type, "bad")),
    ErrorKind::InvalidArgument,
    "zext destination must be an integer type",
  );
  assert_error(
    expect_error(builder.build_sext(wide, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "sext requires destination width greater than source width",
  );
  assert_error(
    expect_error(builder.build_sext(x, float_type, "bad")),
    ErrorKind::InvalidArgument,
    "sext destination must be an integer type",
  );
  assert_error(
    expect_error(builder.build_fptrunc(f32_value, double_type, "bad")),
    ErrorKind::InvalidArgument,
    "fptrunc requires source width greater than destination width",
  );
  assert_error(
    expect_error(builder.build_fptrunc(f64_value, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "fptrunc destination must be a floating-point type",
  );
  assert_error(
    expect_error(builder.build_fpext(f64_value, float_type, "bad")),
    ErrorKind::InvalidArgument,
    "fpext requires destination width greater than source width",
  );
  assert_error(
    expect_error(builder.build_fpext(f32_value, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "fpext destination must be a floating-point type",
  );
  assert_error(
    expect_error(builder.build_fptoui(f32_value, float_type, "bad")),
    ErrorKind::InvalidArgument,
    "fptoui destination must be an integer type",
  );
  assert_error(
    expect_error(builder.build_fptosi(f32_value, float_type, "bad")),
    ErrorKind::InvalidArgument,
    "fptosi destination must be an integer type",
  );
  assert_error(
    expect_error(builder.build_uitofp(x, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "uitofp destination must be a floating-point type",
  );
  assert_error(
    expect_error(builder.build_sitofp(x, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "sitofp destination must be a floating-point type",
  );
  assert_error(
    expect_error(builder.build_ptrtoint(x.to_value().unwrap(), i64_type, "bad")),
    ErrorKind::InvalidArgument,
    "ptrtoint source must be a pointer value",
  );
  assert_error(
    expect_error(builder.build_ptrtoint(pointer_value, float_type, "bad")),
    ErrorKind::InvalidArgument,
    "ptrtoint destination must be an integer type",
  );
  assert_error(
    expect_error(builder.build_inttoptr(wide, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "inttoptr destination must be a pointer type",
  );
  assert_error(
    expect_error(builder.build_bitcast(x_value, i64_type, "bad")),
    ErrorKind::InvalidArgument,
    "bitcast requires source and destination types of the same bit width",
  );
  assert_error(
    expect_error(builder.build_bitcast(pointer_value, i64_type, "bad")),
    ErrorKind::InvalidArgument,
    "bitcast cannot convert between pointer and non-pointer types",
  );
  assert_error(
    expect_error(builder.build_bitcast(pointer_value, space1_type, "bad")),
    ErrorKind::InvalidArgument,
    "bitcast cannot change address space; use build_addrspacecast",
  );
  assert_error(
    expect_error(builder.build_bitcast(struct_value, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "bitcast requires scalar or fixed-vector types",
  );
  assert_error(
    expect_error(builder.build_bitcast(scalable_value, i64_type, "bad")),
    ErrorKind::InvalidArgument,
    "bitcast requires scalar or fixed-vector types",
  );
  assert_error(
    expect_error(builder.build_addrspacecast(pointer_value, pointer_type, "bad")),
    ErrorKind::InvalidArgument,
    "addrspacecast requires different source and destination address spaces",
  );
  assert_error(
    expect_error(builder.build_addrspacecast(x.to_value().unwrap(), space1_type, "bad")),
    ErrorKind::InvalidArgument,
    "addrspacecast source must be a pointer value",
  );
  assert_error(
    expect_error(builder.build_addrspacecast(pointer_value, i32_type, "bad")),
    ErrorKind::InvalidArgument,
    "addrspacecast destination must be a pointer type",
  );

  // Cross-context destination and cross-module source errors.
  let foreign_i32 = expect_type(other_context.int32_type());
  assert_error(
    expect_error(builder.build_zext(x, foreign_i32, "bad")),
    ErrorKind::WrongOwner,
    "type belongs to a different LLVM context",
  );
  let foreign_params = [i64_type];
  let foreign_fn_type = expect_type(context.function_type(void_type, &foreign_params[..], false));
  let foreign_fn = expect_function(other_module.add_function("foreign_cast", foreign_fn_type));
  let foreign_int = match expect_parameter(foreign_fn.param(0usize)).as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign int conversion must succeed"),
  };
  assert_error(
    expect_error(builder.build_trunc(foreign_int, i32_type, "bad")),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );

  // Freeze rejects void values.
  // Confirm result types for representative casts.
  let trunc_result = expect_value(builder.build_trunc(wide, i32_type, "trunc_check"));
  assert_eq!(
    expect_string(expect_value(trunc_result.value_type()).print_to_string()).as_str(),
    "i32",
  );
  let zext_result = expect_value(builder.build_zext(x, i64_type, "zext_check"));
  assert_eq!(
    expect_string(expect_value(zext_result.value_type()).print_to_string()).as_str(),
    "i64",
  );
  let fpext_result = expect_value(builder.build_fpext(f32_value, double_type, "fpext_check"));
  assert_eq!(
    expect_string(expect_value(fpext_result.value_type()).print_to_string()).as_str(),
    "double",
  );
  let fptosi_result = expect_value(builder.build_fptosi(f64_value, i64_type, "fptosi_check"));
  assert_eq!(
    expect_string(expect_value(fptosi_result.value_type()).print_to_string()).as_str(),
    "i64",
  );
  let sitofp_result = expect_value(builder.build_sitofp(x, double_type, "sitofp_check"));
  assert_eq!(
    expect_string(expect_value(sitofp_result.value_type()).print_to_string()).as_str(),
    "double",
  );
  let bitcast_result = expect_value(builder.build_bitcast(x_value, float_type, "bitcast_check"));
  let bitcast_value: Value = bitcast_result;
  assert_eq!(
    expect_string(expect_value(bitcast_value.value_type()).print_to_string()).as_str(),
    "float",
  );

  // Freeze rejects void values.
  let no_params: [Type; 0] = [];
  let void_fn_type = expect_type(context.function_type(void_type, &no_params[..], false));
  let void_fn = expect_function(module.add_function("void_callee", void_fn_type));
  let empty_args: [IntValue; 0] = [];
  let void_call = match builder.build_call(void_fn.as_value(), &empty_args[..], "") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("void call must succeed"),
  };
  let void_value = expect_value(void_call.to_value());
  assert_error(
    expect_error(builder.build_freeze(void_value, "bad")),
    ErrorKind::InvalidArgument,
    "freeze requires a first-class value",
  );

  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("trunc i64"));
  assert(text.contains("zext i32"));
  assert(text.contains("sext i32"));
  assert(text.contains("fptrunc double"));
  assert(text.contains("fpext float"));
  assert(text.contains("fptoui float"));
  assert(text.contains("fptosi double"));
  assert(text.contains("uitofp i32"));
  assert(text.contains("sitofp i32"));
  assert(text.contains("ptrtoint ptr"));
  assert(text.contains("inttoptr i64"));
  assert(text.contains("bitcast i32"));
  assert(text.contains("bitcast float"));
  assert(text.contains("bitcast <2 x i32>"));
  assert(text.contains("addrspacecast ptr"));
  assert(text.contains("freeze i32"));
  assert(text.contains("freeze ptr"));
}
