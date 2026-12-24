// Integration tests for memory builders: allocas, heap allocation, loads,
// stores with options, global strings, and memory intrinsics.

use sllvm::AtomicOrdering;
use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::LoadOptions;
use sllvm::Module;
use sllvm::Opcode;
use sllvm::PointerValue;
use sllvm::StoreOptions;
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
func memory_builders_emit_verified_ir_and_reject_invalid_options() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "builder-memory"));
  let void_type = expect_type(context.void_type());
  let i8_type = expect_type(context.int8_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let ptr_type = expect_type(context.pointer_type());
  let no_params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(void_type, &no_params[..], false),
  );
  let function = expect_function(module.add_function("memory", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));

  let alloca = expect_pointer(builder.build_alloca(i32_type, "slot"));
  assert_eq!(expect_string(alloca.name()).as_str(), "slot");
  assert_eq!(expect_value(alloca.address_space()), 0u32);
  let alloca_value_type = expect_value(alloca.value_type());
  assert!(alloca_value_type.is_same(ptr_type));
  assert!(alloca.is_same(alloca));
  let alloca_value = expect_value(alloca.to_value());

  let count = expect_value(builder.int_constant(i64_type, 4));
  let array_alloca = expect_pointer(
    builder.build_array_alloca(i32_type, count, "array_slot"),
  );
  assert_eq!(expect_string(array_alloca.name()).as_str(), "array_slot");

  let heap = expect_pointer(builder.build_malloc(i32_type, "heap_slot"));
  assert_eq!(expect_string(heap.name()).as_str(), "heap_slot");
  let array_heap = expect_pointer(
    builder.build_array_malloc(i32_type, count, "array_heap"),
  );
  assert_eq!(expect_string(array_heap.name()).as_str(), "array_heap");

  let forty_two = expect_value(builder.int_constant(i32_type, 42));
  let forty_two_value = expect_value(forty_two.to_value());
  let store = expect_value(builder.build_store(forty_two_value, alloca));
  assert!(expect_value(store.opcode()) == Opcode::Store);

  let store_options = StoreOptions {
    is_volatile: true,
    ordering: AtomicOrdering::Monotonic,
    alignment: 4u32,
    sync_scope: 1u32,
  };
  let atomic_store = expect_value(
    builder.build_store_with_options(forty_two_value, alloca, store_options),
  );
  assert!(expect_value(atomic_store.opcode()) == Opcode::Store);

  let load = expect_value(builder.build_load(i32_type, alloca, "loaded"));
  assert!(expect_value(load.opcode()) == Opcode::Load);
  let load_value = expect_value(load.to_value());
  let loaded_type = expect_value(load_value.value_type());
  assert!(loaded_type.is_same(i32_type));

  let load_options = LoadOptions {
    is_volatile: true,
    ordering: AtomicOrdering::Acquire,
    alignment: 4u32,
    sync_scope: 1u32,
  };
  let atomic_load = expect_value(
    builder.build_load_with_options(i32_type, alloca, load_options, "atomic_loaded"),
  );
  assert!(expect_value(atomic_load.opcode()) == Opcode::Load);
  assert_eq!(expect_value(context.sync_scope_id("")), 1u32);
  assert_eq!(expect_value(context.sync_scope_id("singlethread")), 0u32);
  let custom_scope = expect_value(context.sync_scope_id("agent"));
  assert!(custom_scope > 1u32);
  let custom_store_options = StoreOptions {
    is_volatile: false,
    ordering: AtomicOrdering::SequentiallyConsistent,
    alignment: 4u32,
    sync_scope: custom_scope,
  };
  let custom_store = expect_value(
    builder.build_store_with_options(forty_two_value, alloca, custom_store_options),
  );
  assert!(expect_value(custom_store.opcode()) == Opcode::Store);
  let singlethread_load_options = LoadOptions {
    is_volatile: false,
    ordering: AtomicOrdering::Acquire,
    alignment: 0u32,
    sync_scope: 0u32,
  };
  let singlethread_load = expect_value(builder.build_load_with_options(
    i32_type,
    alloca,
    singlethread_load_options,
    "singlethread_loaded",
  ));
  assert!(expect_value(singlethread_load.opcode()) == Opcode::Load);

  let bad_align_load = LoadOptions {
    is_volatile: false,
    ordering: AtomicOrdering::NotAtomic,
    alignment: 3u32,
    sync_scope: 0u32,
  };
  assert_error(
    expect_error(builder.build_load_with_options(i32_type, alloca, bad_align_load, "bad")),
    ErrorKind::InvalidArgument,
    "alignment must be a power of two or zero",
  );
  let release_load = LoadOptions {
    is_volatile: false,
    ordering: AtomicOrdering::Release,
    alignment: 0u32,
    sync_scope: 1u32,
  };
  assert_error(
    expect_error(builder.build_load_with_options(i32_type, alloca, release_load, "bad")),
    ErrorKind::InvalidArgument,
    "load ordering must be not atomic, unordered, monotonic, acquire, or sequentially consistent",
  );
  let scoped_load = LoadOptions {
    is_volatile: false,
    ordering: AtomicOrdering::NotAtomic,
    alignment: 0u32,
    sync_scope: 2u32,
  };
  assert_error(
    expect_error(builder.build_load_with_options(i32_type, alloca, scoped_load, "bad")),
    ErrorKind::InvalidArgument,
    "atomic sync scope requires an atomic ordering",
  );
  let acquire_store = StoreOptions {
    is_volatile: false,
    ordering: AtomicOrdering::Acquire,
    alignment: 0u32,
    sync_scope: 1u32,
  };
  assert_error(
    expect_error(builder.build_store_with_options(forty_two_value, alloca, acquire_store)),
    ErrorKind::InvalidArgument,
    "store ordering must be not atomic, unordered, monotonic, release, or sequentially consistent",
  );

  let global = expect_value(builder.build_global_string("hello", "greeting"));
  assert_eq!(expect_string(global.name()).as_str(), "greeting");
  let global_value = expect_value(global.to_value());
  let global_pointer = expect_value(global_value.to_pointer_value());
  let global_pointer_value = expect_value(global_pointer.to_value());

  let zero_byte = expect_value(builder.int_constant(i8_type, 0));
  let four = expect_value(builder.int_constant(i64_type, 4));
  let memset_call = expect_value(builder.build_memset(alloca, zero_byte, four, 4u32));
  assert!(expect_value(memset_call.opcode()) == Opcode::Call);
  let memset_untyped = expect_value(builder.build_memset(alloca, zero_byte, four, 0u32));
  assert!(expect_value(memset_untyped.opcode()) == Opcode::Call);
  let memcpy_call = expect_value(
    builder.build_memcpy(alloca, 4u32, heap, 4u32, four),
  );
  assert!(expect_value(memcpy_call.opcode()) == Opcode::Call);
  let memmove_call = expect_value(
    builder.build_memmove(heap, 4u32, alloca, 0u32, four),
  );
  assert!(expect_value(memmove_call.opcode()) == Opcode::Call);

  let bad_memset_value = expect_value(builder.int_constant(i32_type, 1));
  assert_error(
    expect_error(builder.build_memset(alloca, bad_memset_value, four, 4u32)),
    ErrorKind::InvalidArgument,
    "memset value must be an i8 integer",
  );
  assert_error(
    expect_error(builder.build_memset(alloca, zero_byte, four, 3u32)),
    ErrorKind::InvalidArgument,
    "alignment must be a power of two or zero",
  );
  assert_error(
    expect_error(builder.build_memcpy(alloca, 3u32, heap, 4u32, four)),
    ErrorKind::InvalidArgument,
    "alignment must be a power of two or zero",
  );
  assert_error(
    expect_error(builder.build_memmove(heap, 4u32, alloca, 5u32, four)),
    ErrorKind::InvalidArgument,
    "alignment must be a power of two or zero",
  );

  let free_call = expect_value(builder.build_free(heap));
  assert!(expect_value(free_call.opcode()) == Opcode::Call);
  expect_value(builder.build_ret_void());

  // Use the alloca and globals to keep them observable in the verified IR.
  let alloca_handles = [alloca_value, global_pointer_value];
  assert_eq!(alloca_handles.len(), 2usize);

  let text = expect_ir(&module);
  assert!(text.contains("alloca i32"));
  assert!(text.contains("alloca i32, i64 4"));
  assert!(text.contains("store atomic volatile i32 42"));
  assert!(text.contains("load atomic volatile i32"));
  assert!(text.contains("acquire, align 4"));
  assert!(text.contains("syncscope(\"agent\") seq_cst"));
  assert!(text.contains("syncscope(\"singlethread\") acquire"));
  assert!(text.contains("@greeting"));
  assert!(text.contains("hello"));
  assert!(text.contains("llvm.memset"));
  assert!(text.contains("llvm.memcpy"));
  assert!(text.contains("llvm.memmove"));
  assert!(text.contains("call ptr @malloc"));
  assert!(text.contains("call void @free"));
}
