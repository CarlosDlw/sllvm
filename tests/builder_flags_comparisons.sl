// Integration tests for integer arithmetic flags, floating-point flags and
// arithmetic, and all comparison predicates.

use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::FastMathFlags;
use sllvm::Function;
use sllvm::IntPredicate;
use sllvm::IntegerArithmeticFlags;
use sllvm::Module;
use sllvm::Parameter;
use sllvm::RealPredicate;
use sllvm::Type;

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
func integer_flags_cover_arithmetic_shifts_bitwise_and_errors() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-integer-flags"));
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let void_type = expect_type(context.void_type());
  let params = [i32_type, i32_type];
  let function_type = expect_type(context.function_type(void_type, &params[..], false));
  let function = expect_function(module.add_function("flags", function_type));
  let lhs = match expect_parameter(function.param(0usize)).as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("lhs conversion must succeed"),
  };
  let rhs = match expect_parameter(function.param(1usize)).as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("rhs conversion must succeed"),
  };
  let entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  let none = IntegerArithmeticFlags::none();
  assert(none.is_empty());
  assert(!none.has_nsw());
  assert(!none.has_nuw());
  assert(!none.has_exact());
  let nsw = IntegerArithmeticFlags::nsw();
  assert(nsw.has_nsw());
  assert(!nsw.has_nuw());
  assert(!nsw.has_exact());
  assert(!nsw.is_empty());
  let nuw = IntegerArithmeticFlags::nuw();
  assert(nuw.has_nuw());
  let exact = IntegerArithmeticFlags::exact();
  assert(exact.has_exact());
  let both = IntegerArithmeticFlags::from_bools(true, true, false);
  assert(both.has_nsw() && both.has_nuw() && !both.has_exact());

  expect_value(builder.build_add_with_flags(lhs, rhs, "add_flags", both));
  expect_value(builder.build_sub_with_flags(lhs, rhs, "sub_flags", nsw));
  expect_value(builder.build_mul_with_flags(lhs, rhs, "mul_flags", nuw));
  expect_value(builder.build_sdiv_with_flags(lhs, rhs, "sdiv_flags", exact));
  expect_value(builder.build_udiv_with_flags(lhs, rhs, "udiv_flags", exact));
  expect_value(builder.build_shl_with_flags(lhs, rhs, "shl_flags", both));
  expect_value(builder.build_lshr_with_flags(lhs, rhs, "lshr_flags", exact));
  expect_value(builder.build_ashr_with_flags(lhs, rhs, "ashr_flags", exact));
  expect_value(builder.build_shl(lhs, rhs, "shl_plain"));
  expect_value(builder.build_lshr(lhs, rhs, "lshr_plain"));
  expect_value(builder.build_ashr(lhs, rhs, "ashr_plain"));
  expect_value(builder.build_and(lhs, rhs, "and_plain"));
  expect_value(builder.build_or(lhs, rhs, "or_plain"));
  expect_value(builder.build_xor(lhs, rhs, "xor_plain"));

  // Flag errors are validated before LLVM is called.
  assert_error(
    expect_error(builder.build_add_with_flags(lhs, rhs, "bad", exact)),
    ErrorKind::InvalidArgument,
    "exact flag is not valid for add",
  );
  assert_error(
    expect_error(builder.build_sub_with_flags(lhs, rhs, "bad", exact)),
    ErrorKind::InvalidArgument,
    "exact flag is not valid for sub",
  );
  assert_error(
    expect_error(builder.build_mul_with_flags(lhs, rhs, "bad", exact)),
    ErrorKind::InvalidArgument,
    "exact flag is not valid for mul",
  );
  assert_error(
    expect_error(builder.build_sdiv_with_flags(lhs, rhs, "bad", nsw)),
    ErrorKind::InvalidArgument,
    "nsw flag is not valid for sdiv",
  );
  assert_error(
    expect_error(builder.build_udiv_with_flags(lhs, rhs, "bad", nuw)),
    ErrorKind::InvalidArgument,
    "nuw flag is not valid for udiv",
  );
  assert_error(
    expect_error(builder.build_shl_with_flags(lhs, rhs, "bad", exact)),
    ErrorKind::InvalidArgument,
    "exact flag is not valid for shl",
  );
  assert_error(
    expect_error(builder.build_lshr_with_flags(lhs, rhs, "bad", nsw)),
    ErrorKind::InvalidArgument,
    "nsw flag is not valid for lshr",
  );
  assert_error(
    expect_error(builder.build_ashr_with_flags(lhs, rhs, "bad", nuw)),
    ErrorKind::InvalidArgument,
    "nuw flag is not valid for ashr",
  );

  // Mismatched operand types are rejected for flagged and bitwise builders.
  let wide = expect_value(builder.int_constant(i64_type, 1));
  assert_error(
    expect_error(builder.build_add_with_flags(lhs, wide, "bad", none)),
    ErrorKind::InvalidArgument,
    "integer operands must have the same type",
  );
  assert_error(
    expect_error(builder.build_and(lhs, wide, "bad")),
    ErrorKind::InvalidArgument,
    "integer operands must have the same type",
  );
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("add nuw nsw i32"));
  assert(text.contains("sub nsw i32"));
  assert(text.contains("mul nuw i32"));
  assert(text.contains("sdiv exact i32"));
  assert(text.contains("udiv exact i32"));
  assert(text.contains("shl nuw nsw i32"));
  assert(text.contains("lshr exact i32"));
  assert(text.contains("ashr exact i32"));
  assert(text.contains("and i32"));
  assert(text.contains("or i32"));
  assert(text.contains("xor i32"));
}

@test
func floating_arithmetic_and_fast_math_flags_cover_success_and_errors() {
  let context = expect_context(Context::new());
  let other_context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-floating"));
  let other_module = expect_module(Module::new(&context, "builder-floating-other"));
  let float_type = expect_type(context.float_type());
  let double_type = expect_type(context.double_type());
  let i32_type = expect_type(context.int32_type());
  let void_type = expect_type(context.void_type());
  let params = [float_type, float_type, double_type, double_type];
  let function_type = expect_type(context.function_type(void_type, &params[..], false));
  let function = expect_function(module.add_function("fp", function_type));
  let f_lhs = match expect_parameter(function.param(0usize)).as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("float lhs conversion must succeed"),
  };
  let f_rhs = match expect_parameter(function.param(1usize)).as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("float rhs conversion must succeed"),
  };
  let d_lhs = match expect_parameter(function.param(2usize)).as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("double lhs conversion must succeed"),
  };
  let d_rhs = match expect_parameter(function.param(3usize)).as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("double rhs conversion must succeed"),
  };
  let entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  assert(FastMathFlags::none().is_empty());
  assert_eq!(FastMathFlags::none().bits(), 0u32);
  assert(FastMathFlags::allow_reassoc().contains(FastMathFlags::allow_reassoc()));
  assert_eq!(FastMathFlags::no_nans().bits(), 2u32);
  assert_eq!(FastMathFlags::no_infs().bits(), 4u32);
  assert_eq!(FastMathFlags::no_signed_zeros().bits(), 8u32);
  assert_eq!(FastMathFlags::allow_reciprocal().bits(), 16u32);
  assert_eq!(FastMathFlags::allow_contract().bits(), 32u32);
  assert_eq!(FastMathFlags::approx_func().bits(), 64u32);
  assert_eq!(FastMathFlags::all().bits(), 127u32);
  let combined = FastMathFlags::allow_reassoc().union(FastMathFlags::no_nans());
  assert(combined.contains(FastMathFlags::allow_reassoc()));
  assert(combined.contains(FastMathFlags::no_nans()));
  assert(!combined.contains(FastMathFlags::no_infs()));
  assert_error(
    expect_error(FastMathFlags::from_bits(128u32)),
    ErrorKind::InvalidArgument,
    "unknown fast-math flag",
  );
  assert_eq!(expect_value(FastMathFlags::from_bits(3u32)).bits(), 3u32);

  let half_const = expect_value(builder.float_constant(float_type, 2.5f64));
  let double_const = expect_value(builder.float_constant(double_type, 1.5f64));
  assert_eq!(
    expect_string(expect_value(half_const.value_type()).print_to_string()).as_str(),
    "float",
  );
  expect_value(builder.build_fadd(f_lhs, f_rhs, "fadd_plain"));
  expect_value(builder.build_fsub(f_lhs, f_rhs, "fsub_plain"));
  expect_value(builder.build_fmul(f_lhs, f_rhs, "fmul_plain"));
  expect_value(builder.build_fdiv(f_lhs, f_rhs, "fdiv_plain"));
  expect_value(builder.build_frem(f_lhs, f_rhs, "frem_plain"));
  expect_value(builder.build_fneg(f_lhs, "fneg_plain"));
  expect_value(builder.build_fadd_with_flags(
    d_lhs,
    d_rhs,
    "fast_add",
    FastMathFlags::all(),
  ));
  expect_value(builder.build_fsub_with_flags(
    d_lhs,
    d_rhs,
    "flags_sub",
    combined,
  ));
  expect_value(builder.build_fmul_with_flags(
    d_lhs,
    d_rhs,
    "flags_mul",
    FastMathFlags::no_nans(),
  ));
  expect_value(builder.build_fdiv_with_flags(
    d_lhs,
    d_rhs,
    "flags_div",
    FastMathFlags::no_infs(),
  ));
  expect_value(builder.build_frem_with_flags(
    d_lhs,
    d_rhs,
    "flags_rem",
    FastMathFlags::no_signed_zeros(),
  ));
  expect_value(builder.build_fneg_with_flags(
    d_lhs,
    "flags_neg",
    FastMathFlags::allow_contract(),
  ));
  expect_value(builder.build_fadd(half_const, half_const, "const_add"));
  expect_value(builder.build_fadd(double_const, double_const, "double_const_add"));

  // Validation errors.
  assert_error(
    expect_error(builder.build_fadd(f_lhs, d_lhs, "bad")),
    ErrorKind::InvalidArgument,
    "floating operands must have the same type",
  );
  assert_error(
    expect_error(builder.float_constant(i32_type, 1.0f64)),
    ErrorKind::InvalidArgument,
    "type is not a floating-point type",
  );
  let foreign_context_type = expect_type(other_context.double_type());
  assert_error(
    expect_error(builder.float_constant(foreign_context_type, 1.0f64)),
    ErrorKind::WrongOwner,
    "type belongs to a different LLVM context",
  );
  let foreign_params = [double_type];
  let foreign_fn_type = expect_type(
    context.function_type(void_type, &foreign_params[..], false),
  );
  let foreign_fn = expect_function(other_module.add_function("foreign_fp", foreign_fn_type));
  let foreign_param = match expect_parameter(foreign_fn.param(0usize)).as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign float conversion must succeed"),
  };
  assert_error(
    expect_error(builder.build_fadd(d_lhs, foreign_param, "bad")),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  assert_error(
    expect_error(builder.build_fneg(foreign_param, "bad")),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("fadd float"));
  assert(text.contains("fsub float"));
  assert(text.contains("fmul float"));
  assert(text.contains("fdiv float"));
  assert(text.contains("frem float"));
  assert(text.contains("fneg float"));
  assert(text.contains("fadd fast double"));
  assert(text.contains("fsub reassoc nnan double"));
  assert(text.contains("fmul nnan double"));
  assert(text.contains("fdiv ninf double"));
  assert(text.contains("frem nsz double"));
  assert(text.contains("fneg contract double"));
}

@test
func comparisons_cover_every_integer_and_real_predicate() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-comparisons"));
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let double_type = expect_type(context.double_type());
  let void_type = expect_type(context.void_type());
  let params = [i32_type, i32_type, double_type, double_type];
  let function_type = expect_type(context.function_type(void_type, &params[..], false));
  let function = expect_function(module.add_function("cmp", function_type));
  let i_lhs = match expect_parameter(function.param(0usize)).as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer lhs conversion must succeed"),
  };
  let i_rhs = match expect_parameter(function.param(1usize)).as_int_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("integer rhs conversion must succeed"),
  };
  let f_lhs = match expect_parameter(function.param(2usize)).as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("float lhs conversion must succeed"),
  };
  let f_rhs = match expect_parameter(function.param(3usize)).as_float_value() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("float rhs conversion must succeed"),
  };
  let entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  assert_eq!(IntPredicate::Eq.code(), 32u32);
  assert_eq!(IntPredicate::Ne.code(), 33u32);
  assert_eq!(IntPredicate::Ugt.code(), 34u32);
  assert_eq!(IntPredicate::Uge.code(), 35u32);
  assert_eq!(IntPredicate::Ult.code(), 36u32);
  assert_eq!(IntPredicate::Ule.code(), 37u32);
  assert_eq!(IntPredicate::Sgt.code(), 38u32);
  assert_eq!(IntPredicate::Sge.code(), 39u32);
  assert_eq!(IntPredicate::Slt.code(), 40u32);
  assert_eq!(IntPredicate::Sle.code(), 41u32);
  assert_eq!(IntPredicate::Eq.name(), "Eq");
  assert_eq!(IntPredicate::Unknown(99u32).code(), 99u32);
  assert_eq!(IntPredicate::Unknown(99u32).name(), "Unknown");
  assert(IntPredicate::Eq == IntPredicate::Eq);
  assert(IntPredicate::Eq != IntPredicate::Ne);

  expect_value(builder.build_icmp(IntPredicate::Eq, i_lhs, i_rhs, "eq"));
  expect_value(builder.build_icmp(IntPredicate::Ne, i_lhs, i_rhs, "ne"));
  expect_value(builder.build_icmp(IntPredicate::Ugt, i_lhs, i_rhs, "ugt"));
  expect_value(builder.build_icmp(IntPredicate::Uge, i_lhs, i_rhs, "uge"));
  expect_value(builder.build_icmp(IntPredicate::Ult, i_lhs, i_rhs, "ult"));
  expect_value(builder.build_icmp(IntPredicate::Ule, i_lhs, i_rhs, "ule"));
  expect_value(builder.build_icmp(IntPredicate::Sgt, i_lhs, i_rhs, "sgt"));
  expect_value(builder.build_icmp(IntPredicate::Sge, i_lhs, i_rhs, "sge"));
  expect_value(builder.build_icmp(IntPredicate::Slt, i_lhs, i_rhs, "slt"));
  expect_value(builder.build_icmp(IntPredicate::Sle, i_lhs, i_rhs, "sle"));

  assert_eq!(RealPredicate::False.code(), 0u32);
  assert_eq!(RealPredicate::Oeq.code(), 1u32);
  assert_eq!(RealPredicate::Ogt.code(), 2u32);
  assert_eq!(RealPredicate::Oge.code(), 3u32);
  assert_eq!(RealPredicate::Olt.code(), 4u32);
  assert_eq!(RealPredicate::Ole.code(), 5u32);
  assert_eq!(RealPredicate::One.code(), 6u32);
  assert_eq!(RealPredicate::Ord.code(), 7u32);
  assert_eq!(RealPredicate::Uno.code(), 8u32);
  assert_eq!(RealPredicate::Ueq.code(), 9u32);
  assert_eq!(RealPredicate::Ugt.code(), 10u32);
  assert_eq!(RealPredicate::Uge.code(), 11u32);
  assert_eq!(RealPredicate::Ult.code(), 12u32);
  assert_eq!(RealPredicate::Ule.code(), 13u32);
  assert_eq!(RealPredicate::Une.code(), 14u32);
  assert_eq!(RealPredicate::True.code(), 15u32);
  assert_eq!(RealPredicate::Oeq.name(), "Oeq");
  assert_eq!(RealPredicate::Unknown(16u32).name(), "Unknown");
  assert(RealPredicate::Oeq == RealPredicate::Oeq);
  assert(RealPredicate::Oeq != RealPredicate::One);

  expect_value(builder.build_fcmp(RealPredicate::False, f_lhs, f_rhs, "r_false"));
  expect_value(builder.build_fcmp(RealPredicate::Oeq, f_lhs, f_rhs, "r_oeq"));
  expect_value(builder.build_fcmp(RealPredicate::Ogt, f_lhs, f_rhs, "r_ogt"));
  expect_value(builder.build_fcmp(RealPredicate::Oge, f_lhs, f_rhs, "r_oge"));
  expect_value(builder.build_fcmp(RealPredicate::Olt, f_lhs, f_rhs, "r_olt"));
  expect_value(builder.build_fcmp(RealPredicate::Ole, f_lhs, f_rhs, "r_ole"));
  expect_value(builder.build_fcmp(RealPredicate::One, f_lhs, f_rhs, "r_one"));
  expect_value(builder.build_fcmp(RealPredicate::Ord, f_lhs, f_rhs, "r_ord"));
  expect_value(builder.build_fcmp(RealPredicate::Uno, f_lhs, f_rhs, "r_uno"));
  expect_value(builder.build_fcmp(RealPredicate::Ueq, f_lhs, f_rhs, "r_ueq"));
  expect_value(builder.build_fcmp(RealPredicate::Ugt, f_lhs, f_rhs, "r_ugt"));
  expect_value(builder.build_fcmp(RealPredicate::Uge, f_lhs, f_rhs, "r_uge"));
  expect_value(builder.build_fcmp(RealPredicate::Ult, f_lhs, f_rhs, "r_ult"));
  expect_value(builder.build_fcmp(RealPredicate::Ule, f_lhs, f_rhs, "r_ule"));
  expect_value(builder.build_fcmp(RealPredicate::Une, f_lhs, f_rhs, "r_une"));
  expect_value(builder.build_fcmp(RealPredicate::True, f_lhs, f_rhs, "r_true"));
  assert_error(
    expect_error(builder.build_icmp(
      IntPredicate::Unknown(99u32),
      i_lhs,
      i_rhs,
      "bad",
    )),
    ErrorKind::InvalidArgument,
    "unknown integer comparison predicate",
  );
  assert_error(
    expect_error(builder.build_fcmp(
      RealPredicate::Unknown(16u32),
      f_lhs,
      f_rhs,
      "bad",
    )),
    ErrorKind::InvalidArgument,
    "unknown floating-point comparison predicate",
  );
  let wide = expect_value(builder.int_constant(i64_type, 1));
  assert_error(
    expect_error(builder.build_icmp(IntPredicate::Eq, i_lhs, wide, "bad")),
    ErrorKind::InvalidArgument,
    "integer operands must have the same type",
  );
  let other_float = expect_value(builder.float_constant(
    expect_type(context.float_type()),
    1.0f64,
  ));
  assert_error(
    expect_error(builder.build_fcmp(RealPredicate::Oeq, f_lhs, other_float, "bad")),
    ErrorKind::InvalidArgument,
    "floating operands must have the same type",
  );
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("icmp eq i32"));
  assert(text.contains("icmp ne i32"));
  assert(text.contains("icmp ugt i32"));
  assert(text.contains("icmp uge i32"));
  assert(text.contains("icmp ult i32"));
  assert(text.contains("icmp ule i32"));
  assert(text.contains("icmp sgt i32"));
  assert(text.contains("icmp sge i32"));
  assert(text.contains("icmp slt i32"));
  assert(text.contains("icmp sle i32"));
  assert(text.contains("fcmp false double"));
  assert(text.contains("fcmp oeq double"));
  assert(text.contains("fcmp ogt double"));
  assert(text.contains("fcmp oge double"));
  assert(text.contains("fcmp olt double"));
  assert(text.contains("fcmp ole double"));
  assert(text.contains("fcmp one double"));
  assert(text.contains("fcmp ord double"));
  assert(text.contains("fcmp uno double"));
  assert(text.contains("fcmp ueq double"));
  assert(text.contains("fcmp ugt double"));
  assert(text.contains("fcmp uge double"));
  assert(text.contains("fcmp ult double"));
  assert(text.contains("fcmp ule double"));
  assert(text.contains("fcmp une double"));
  assert(text.contains("fcmp true double"));
}
