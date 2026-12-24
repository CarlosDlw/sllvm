// Integration tests for GEP builders and atomic instructions.

use sllvm::AtomicCmpXchgOptions;
use sllvm::AtomicOrdering;
use sllvm::AtomicRMWBinOp;
use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::GEPNoWrapFlags;
use sllvm::Module;
use sllvm::Opcode;
use sllvm::Parameter;
use sllvm::PointerValue;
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
func gep_and_atomic_builders_emit_verified_ir_and_reject_invalid_operands() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-gep-atomics"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let ptr_type = expect_type(context.pointer_type());
  let vec2_type = expect_type(context.vector_type(i32_type, 2u32));
  let vec4_type = expect_type(context.vector_type(i32_type, 4u32));
  let struct_type = expect_type(context.struct_type(&[i32_type, i64_type][..], false));
  let array_type = expect_type(context.array_type(i32_type, 4u64));
  let params = [i32_type, vec2_type, vec4_type];
  let function_type = expect_type(
    context.function_type(void_type, &params[..], false),
  );
  let function = expect_function(module.add_function("gep_atomics", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  let dynamic_index = expect_value(
    expect_parameter(function.param(0usize)).to_value(),
  );
  let vector_index_2 = expect_value(
    expect_parameter(function.param(1usize)).to_value(),
  );
  let vector_index_4 = expect_value(
    expect_parameter(function.param(2usize)).to_value(),
  );

  let base = expect_pointer(builder.build_alloca(i32_type, "base"));
  let base_value = expect_value(base.to_value());
  let zero = expect_value(builder.int_constant(i32_type, 0));
  let zero_value = expect_value(zero.to_value());
  let one = expect_value(builder.int_constant(i32_type, 1));
  let one_value = expect_value(one.to_value());
  let two = expect_value(builder.int_constant(i32_type, 2));
  let two_value = expect_value(two.to_value());

  let ptr_indices = [zero_value];
  let gep = expect_value(
    builder.build_gep(i32_type, base_value, &ptr_indices[..], "gep"),
  );
  let gep_pointer = expect_value(gep.to_pointer_value());
  let gep_value = expect_value(gep_pointer.to_value());
  let in_bounds = expect_value(
    builder.build_in_bounds_gep(i32_type, base_value, &ptr_indices[..], "inbounds"),
  );
  let flagged = expect_value(
    builder.build_gep_with_flags(
      i32_type,
      base_value,
      &ptr_indices[..],
      GEPNoWrapFlags::in_bounds(),
      "flagged",
    ),
  );
  let dynamic_indices = [dynamic_index];
  let dynamic_gep = expect_value(
    builder.build_gep(array_type, base_value, &dynamic_indices[..], "dynamic"),
  );
  let struct_alloca = expect_pointer(builder.build_alloca(struct_type, "pair"));
  let field = expect_pointer(
    builder.build_struct_gep(struct_type, struct_alloca, 1u32, "field"),
  );
  let field_type = expect_value(field.value_type());
  assert!(field_type.is_same(ptr_type));

  let vector_pointer_type = expect_type(context.vector_type(ptr_type, 2u32));
  let vector_alloca = expect_pointer(
    builder.build_alloca(vector_pointer_type, "vector_base"),
  );
  let loaded_vector = expect_value(
    builder.build_load(vector_pointer_type, vector_alloca, "vector_ptr"),
  );
  let vector_value = expect_value(loaded_vector.as_vector_value());
  let vector_base = expect_value(vector_value.to_value());
  let vector_indices = [vector_index_2];
  let vector_gep = expect_value(
    builder.build_gep(i32_type, vector_base, &vector_indices[..], "vector_gep"),
  );

  let empty_indices: [Value; 0] = [];
  assert_error(
    expect_error(builder.build_gep(void_type, base_value, &empty_indices[..], "bad")),
    ErrorKind::InvalidArgument,
    "GEP source type must be a sized type",
  );
  assert_error(
    expect_error(builder.build_gep(i32_type, zero_value, &ptr_indices[..], "bad")),
    ErrorKind::InvalidArgument,
    "GEP base must be a pointer or pointer vector",
  );
  let pointer_as_index = [base_value];
  assert_error(
    expect_error(builder.build_gep(i32_type, base_value, &pointer_as_index[..], "bad")),
    ErrorKind::InvalidArgument,
    "GEP indices must be integers or integer vectors",
  );
  let struct_indices = [zero_value, two_value];
  assert_error(
    expect_error(
      builder.build_gep(struct_type, base_value, &struct_indices[..], "bad"),
    ),
    ErrorKind::InvalidArgument,
    "GEP struct index is out of range",
  );
  let dynamic_struct_indices = [zero_value, dynamic_index];
  assert_error(
    expect_error(
      builder.build_gep(struct_type, base_value, &dynamic_struct_indices[..], "bad"),
    ),
    ErrorKind::InvalidArgument,
    "GEP struct index must be an i32 integer constant",
  );
  let mismatched_indices = [vector_index_2, vector_index_4];
  assert_error(
    expect_error(
      builder.build_gep(i32_type, base_value, &mismatched_indices[..], "bad"),
    ),
    ErrorKind::InvalidArgument,
    "GEP vector indices must have matching shapes",
  );
  assert_error(
    expect_error(builder.build_struct_gep(i32_type, struct_alloca, 0u32, "bad")),
    ErrorKind::InvalidArgument,
    "struct GEP type must be a struct type",
  );
  assert_error(
    expect_error(builder.build_struct_gep(struct_type, struct_alloca, 2u32, "bad")),
    ErrorKind::InvalidArgument,
    "GEP struct index is out of range",
  );

  let fence = expect_value(
    builder.build_fence(AtomicOrdering::SequentiallyConsistent, 1u32, ""),
  );
  assert!(expect_value(fence.opcode()) == Opcode::Fence);
  let singlethread_fence = expect_value(
    builder.build_fence(AtomicOrdering::Acquire, 0u32, ""),
  );
  assert!(expect_value(singlethread_fence.opcode()) == Opcode::Fence);
  assert_error(
    expect_error(builder.build_fence(AtomicOrdering::NotAtomic, 1u32, "")),
    ErrorKind::InvalidArgument,
    "fence ordering must be acquire, release, acquire-release, or sequentially consistent",
  );
  assert_error(
    expect_error(builder.build_fence(AtomicOrdering::Acquire, 1u32, "named")),
    ErrorKind::InvalidArgument,
    "void fence cannot have a name",
  );

  let rmw = expect_value(
    builder.build_atomic_rmw(
      AtomicRMWBinOp::Add,
      base,
      one_value,
      AtomicOrdering::Monotonic,
      1u32,
      "rmw",
    ),
  );
  assert!(expect_value(rmw.opcode()) == Opcode::AtomicRMW);
  assert_error(
    expect_error(
      builder.build_atomic_rmw(
        AtomicRMWBinOp::Add,
        base,
        one_value,
        AtomicOrdering::NotAtomic,
        0u32,
        "bad",
      ),
    ),
    ErrorKind::InvalidArgument,
    "atomicrmw ordering cannot be not atomic",
  );
  assert_error(
    expect_error(
      builder.build_atomic_rmw(
        AtomicRMWBinOp::Add,
        base,
        base_value,
        AtomicOrdering::Unordered,
        0u32,
        "bad",
      ),
    ),
    ErrorKind::InvalidArgument,
    "atomicrmw ordering cannot be unordered",
  );
  assert_error(
    expect_error(
      builder.build_atomic_rmw(
        AtomicRMWBinOp::Add,
        base,
        base_value,
        AtomicOrdering::Monotonic,
        0u32,
        "bad",
      ),
    ),
    ErrorKind::InvalidArgument,
    "integer atomicrmw requires an integer value",
  );
  assert_error(
    expect_error(
      builder.build_atomic_rmw(
        AtomicRMWBinOp::FAdd,
        base,
        one_value,
        AtomicOrdering::Monotonic,
        0u32,
        "bad",
      ),
    ),
    ErrorKind::InvalidArgument,
    "floating-point atomicrmw requires a floating-point value",
  );

  let cmp_options = AtomicCmpXchgOptions {
    weak: true,
    sync_scope: 1u32,
  };
  let cmpxchg = expect_value(
    builder.build_atomic_cmpxchg(
      base,
      one_value,
      two_value,
      AtomicOrdering::AcquireRelease,
      AtomicOrdering::Acquire,
      cmp_options,
      "cmpxchg",
    ),
  );
  assert!(expect_value(cmpxchg.opcode()) == Opcode::AtomicCmpXchg);
  let compare_struct = expect_value(cmpxchg.as_struct_value());
  assert!(!expect_string(compare_struct.name()).as_str().is_empty());
  let raw_cmp = expect_value(
    builder.build_atomic_cmpxchg(
      base,
      one_value,
      two_value,
      AtomicOrdering::SequentiallyConsistent,
      AtomicOrdering::Monotonic,
      AtomicCmpXchgOptions::new(),
      "",
    ),
  );
  assert!(expect_value(raw_cmp.opcode()) == Opcode::AtomicCmpXchg);
  assert_error(
    expect_error(
      builder.build_atomic_cmpxchg(
        base,
        one_value,
        two_value,
        AtomicOrdering::AcquireRelease,
        AtomicOrdering::Release,
        cmp_options,
        "bad",
      ),
    ),
    ErrorKind::InvalidArgument,
    "cmpxchg failure ordering cannot be release or acquire-release",
  );
  assert_error(
    expect_error(
      builder.build_atomic_cmpxchg(
        base,
        one_value,
        two_value,
        AtomicOrdering::Monotonic,
        AtomicOrdering::Acquire,
        cmp_options,
        "bad",
      ),
    ),
    ErrorKind::InvalidArgument,
    "cmpxchg failure ordering cannot be stronger than success ordering",
  );
  let wide = expect_value(builder.int_constant(i64_type, 2));
  let wide_value = expect_value(wide.to_value());
  assert_error(
    expect_error(
      builder.build_atomic_cmpxchg(
        base,
        one_value,
        wide_value,
        AtomicOrdering::AcquireRelease,
        AtomicOrdering::Acquire,
        cmp_options,
        "bad",
      ),
    ),
    ErrorKind::InvalidArgument,
    "cmpxchg replacement type does not match expected type",
  );

  expect_value(builder.build_ret_void());

  let unused = [gep_value, in_bounds, flagged, dynamic_gep, vector_gep];
  assert_eq!(unused.len(), 5usize);

  let text = expect_ir(&module);
  assert!(text.contains("getelementptr i32, ptr %base"));
  assert!(text.contains("getelementptr inbounds i32, ptr %base"));
  assert!(text.contains("getelementptr [4 x i32], ptr %base, i32 %0"));
  assert!(text.contains("getelementptr i32, <2 x ptr>"));
  assert!(text.contains("fence seq_cst"));
  assert!(text.contains("fence syncscope(\"singlethread\") acquire"));
  assert!(text.contains("atomicrmw add ptr %base, i32 1 monotonic"));
  assert!(text.contains("cmpxchg weak ptr %base, i32 1, i32 2 acq_rel acquire"));
  assert!(text.contains("cmpxchg ptr %base, i32 1, i32 2 seq_cst monotonic"));
}
