// Integration tests for the safe LLJIT API: engine creation, module and IR
// handoff, typed entry calls, signature validation, duplicate and unresolved
// symbol errors, bitcode and object linking, and deterministic cleanup.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Jit;
use sllvm::JitSignature;
use sllvm::MemoryBuffer;
use sllvm::Module;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::targets::host_triple;

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => match error.message() {
      Option::Some(message) => panic(message),
      Option::None => panic("the operation must succeed"),
    },
  }
}

func expect_ok(result: Result<(), Error>) {
  expect_value(result);
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_string(result: Result<String, Error>) -> String {
  expect_value(result)
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  expect_value(result)
}

func expect_function<'m, 'ctx>(
  result: Result<Function<'m, 'ctx>, Error>,
) -> Function<'m, 'ctx> {
  expect_value(result)
}

func expect_block<'m, 'ctx>(
  result: Result<BasicBlock<'m, 'ctx>, Error>,
) -> BasicBlock<'m, 'ctx> {
  expect_value(result)
}

func expect_module<'ctx>(result: Result<Module<'ctx>, Error>) -> Module<'ctx> {
  expect_value(result)
}

func assert_error_message(error: Error, kind: ErrorKind, expected: *str) {
  assert(error.kind() == kind);
  match error.message() {
    Option::Some(message) => assert(message == expected),
    Option::None => panic("the error must carry its message"),
  }
}

func assert_non_empty_message(error: Error, kind: ErrorKind) {
  assert(error.kind() == kind);
  match error.message() {
    Option::Some(message) => assert(!message.is_empty()),
    Option::None => panic("the error must carry its message"),
  }
}

func host_machine() -> TargetMachine {
  let target = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
  expect_value(TargetMachine::new(target, triple.as_str(), &options))
}

func build_return_i32_module<'ctx>(
  context: *'ctx Context,
  module_name: *str,
  function_name: *str,
  value: i64,
) -> Module<'ctx> {
  let module = expect_module(Module::new(context, module_name));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(i32_type, &params[..], false),
  );
  let function = expect_function(module.add_function(function_name, function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let answer = expect_value(builder.int_constant(i32_type, value));
  let _ = expect_value(builder.build_ret(answer));
  drop(builder);
  expect_ok(module.verify());
  module
}

@test
func jit_executes_seal_constructed_entry_and_preserves_context() {
  let context = expect_value(Context::new());
  let module = build_return_i32_module(&context, "answer", "main", 42);
  let mut jit = expect_value(Jit::new_host());
  let triple = expect_string(jit.triple());
  assert(!triple.as_str().is_empty());
  let layout = expect_string(jit.data_layout());
  assert(!layout.as_str().is_empty());
  let prefix = expect_value(jit.global_prefix());
  assert(prefix == 0u8 || prefix == 95u8);
  let mangled = expect_string(jit.mangled_name("main"));
  assert(mangled.as_str().contains("main"));
  expect_ok(jit.add_module(module));
  // The caller context remains valid after the module handoff.
  let survivor = expect_module(Module::new(&context, "survivor"));
  expect_ok(survivor.verify());
  let symbol = expect_value(jit.lookup("main"));
  assert(symbol.name() == "main");
  assert(symbol.signature() == JitSignature::I32);
  assert_eq!(expect_value(symbol.call_i32()), 42);
  drop(symbol);
  drop(jit);
}

@test
func jit_typed_helpers_cover_every_supported_signature() {
  let ir = "define void @do_nothing() {\nentry:\n  ret void\n}\ndefine i32 @answer() {\nentry:\n  ret i32 42\n}\ndefine i32 @increment(i32 %x) {\nentry:\n  %result = add i32 %x, 1\n  ret i32 %result\n}\ndefine i32 @add_i32(i32 %a, i32 %b) {\nentry:\n  %result = add i32 %a, %b\n  ret i32 %result\n}\ndefine i64 @wide() {\nentry:\n  ret i64 5000000000\n}\ndefine i64 @add_i64(i64 %value) {\nentry:\n  %result = add i64 %value, 7\n  ret i64 %result\n}\ndefine i64 @add_pair_i64(i64 %a, i64 %b) {\nentry:\n  %result = add i64 %a, %b\n  ret i64 %result\n}\ndefine double @half() {\nentry:\n  ret double 1.5\n}\ndefine double @scale(double %value) {\nentry:\n  %result = fmul double %value, 2.0\n  ret double %result\n}\ndefine double @add_f64(double %a, double %b) {\nentry:\n  %result = fadd double %a, %b\n  ret double %result\n}\n";
  let mut jit = expect_value(Jit::new_host());
  expect_ok(jit.add_ir(ir));
  let do_nothing = expect_value(jit.lookup("do_nothing"));
  assert(do_nothing.signature() == JitSignature::Void);
  expect_ok(do_nothing.call_void());
  let answer = expect_value(jit.lookup("answer"));
  assert_eq!(expect_value(answer.call_i32()), 42);
  let increment = expect_value(jit.lookup("increment"));
  assert_eq!(expect_value(increment.call_i32_with(41)), 42);
  let add_i32 = expect_value(jit.lookup("add_i32"));
  assert_eq!(expect_value(add_i32.call_i32_with_two(20, 22)), 42);
  let wide = expect_value(jit.lookup("wide"));
  assert_eq!(expect_value(wide.call_i64()), 5000000000i64);
  let add_i64 = expect_value(jit.lookup("add_i64"));
  assert_eq!(expect_value(add_i64.call_i64_with(35i64)), 42i64);
  let add_pair_i64 = expect_value(jit.lookup("add_pair_i64"));
  assert_eq!(
    expect_value(add_pair_i64.call_i64_with_two(20i64, 22i64)),
    42i64,
  );
  let half = expect_value(jit.lookup("half"));
  assert_eq!(expect_value(half.call_f64()), 1.5f64);
  let scale = expect_value(jit.lookup("scale"));
  assert_eq!(expect_value(scale.call_f64_with(2.25f64)), 4.5f64);
  let add_f64 = expect_value(jit.lookup("add_f64"));
  assert_eq!(
    expect_value(add_f64.call_f64_with_two(1.25f64, 2.5f64)),
    3.75f64,
  );
}

@test
func jit_signature_mismatches_and_unsupported_entries_are_rejected() {
  let ir = "define i32 @add_i32(i32 %a, i32 %b) {\nentry:\n  %result = add i32 %a, %b\n  ret i32 %result\n}\ndefine i32 @many(i32 %a, i32 %b, i32 %c) {\nentry:\n  %sum = add i32 %a, %b\n  %total = add i32 %sum, %c\n  ret i32 %total\n}\n";
  let mut jit = expect_value(Jit::new_host());
  expect_ok(jit.add_ir(ir));
  let add_i32 = expect_value(jit.lookup("add_i32"));
  assert(add_i32.signature() == JitSignature::I32FromI32I32);
  assert_error_message(
    expect_error(add_i32.call_i32()),
    ErrorKind::InvalidArgument,
    "symbol 'add_i32' has JIT signature i32 (i32, i32), but call_i32 requires i32 ()",
  );
  assert_error_message(
    expect_error(add_i32.call_i32_with(1)),
    ErrorKind::InvalidArgument,
    "symbol 'add_i32' has JIT signature i32 (i32, i32), but call_i32_with requires i32 (i32)",
  );
  assert_eq!(expect_value(add_i32.call_i32_with_two(20, 22)), 42);

  let many = expect_value(jit.lookup("many"));
  assert(many.signature() == JitSignature::Unsupported);
  assert(!many.signature().is_supported());
  assert_error_message(
    expect_error(many.call_i32()),
    ErrorKind::InvalidArgument,
    "symbol 'many' has an unsupported JIT signature; call_i32 requires i32 ()",
  );
}

@test
func jit_module_handoff_and_duplicate_symbols_are_typed() {
  let context = expect_value(Context::new());
  let first = build_return_i32_module(&context, "first", "main", 42);
  let mut jit = expect_value(Jit::new_host());
  expect_ok(jit.add_module(first));
  let second = build_return_i32_module(&context, "second", "main", 7);
  let duplicate = expect_error(jit.add_module(second));
  assert_error_message(
    duplicate,
    ErrorKind::JitDuplicateSymbol,
    "symbol 'main' is already defined in this JIT",
  );
  // The failed handoff leaves the caller context usable and the engine intact.
  let survivor = expect_module(Module::new(&context, "survivor"));
  expect_ok(survivor.verify());
  let symbol = expect_value(jit.lookup("main"));
  assert_eq!(expect_value(symbol.call_i32()), 42);
  drop(symbol);

  expect_ok(jit.add_ir("define i32 @dup() {\nentry:\n  ret i32 3\n}\n"));
  let duplicate_ir = expect_error(
    jit.add_ir("define i32 @dup() {\nentry:\n  ret i32 4\n}\n"),
  );
  assert_error_message(
    duplicate_ir,
    ErrorKind::JitDuplicateSymbol,
    "symbol 'dup' is already defined in this JIT",
  );
  let dup = expect_value(jit.lookup("dup"));
  assert_eq!(expect_value(dup.call_i32()), 3);
}

@test
func jit_invalid_inputs_and_lookup_errors_are_typed() {
  let mut jit = expect_value(Jit::new_host());
  assert_error_message(
    expect_error(jit.add_ir("ab\u{0}cd")),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  assert_non_empty_message(
    expect_error(jit.add_ir("not valid llvm ir")),
    ErrorKind::InvalidArgument,
  );
  assert_non_empty_message(
    expect_error(jit.add_ir("define i32 @bad_loop() {\nentry:\n  br label %entry\n}\n")),
    ErrorKind::VerifyFailed,
  );
  // An empty IR string is a valid empty module.
  expect_ok(jit.add_ir(""));

  let empty_bitcode: [u8; 0] = [];
  assert_error_message(
    expect_error(jit.add_bitcode(&empty_bitcode[..])),
    ErrorKind::InvalidArgument,
    "bitcode buffer must not be empty",
  );
  let bad_bitcode: [u8; 3] = [1u8, 2u8, 3u8];
  assert_non_empty_message(
    expect_error(jit.add_bitcode(&bad_bitcode[..])),
    ErrorKind::InvalidArgument,
  );

  assert_error_message(
    expect_error(jit.lookup("")),
    ErrorKind::InvalidArgument,
    "symbol name must not be empty",
  );
  assert_error_message(
    expect_error(jit.lookup("ab\u{0}cd")),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  assert_non_empty_message(
    expect_error(jit.lookup("missing_symbol")),
    ErrorKind::JitLookupFailed,
  );
  assert_error_message(
    expect_error(jit.mangled_name("")),
    ErrorKind::InvalidArgument,
    "symbol name must not be empty",
  );
  assert_error_message(
    expect_error(jit.mangled_name("ab\u{0}cd")),
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );

  // The engine stays usable after every rejected input.
  expect_ok(jit.add_ir("define i32 @healthy() {\nentry:\n  ret i32 42\n}\n"));
  let healthy = expect_value(jit.lookup("healthy"));
  assert_eq!(expect_value(healthy.call_i32()), 42);
}

@test
func jit_bitcode_round_trip_executes() {
  let context = expect_value(Context::new());
  let source = build_return_i32_module(&context, "bitcode-source", "main", 42);
  let buffer = expect_value(source.write_bitcode_to_memory_buffer());
  let bytes = expect_value(buffer.bytes());
  let mut jit = expect_value(Jit::new_host());
  expect_ok(jit.add_bitcode(bytes));
  let symbol = expect_value(jit.lookup("main"));
  assert_eq!(expect_value(symbol.call_i32()), 42);
}

@test
func jit_object_linking_resolves_call_from_ir() {
  let context = expect_value(Context::new());
  let machine = host_machine();
  let mut module = build_return_i32_module(&context, "object-source", "obj_answer", 42);
  expect_ok(machine.configure_module(&mut module));
  expect_ok(module.verify());
  let object = expect_value(machine.emit_object_to_memory_buffer(&module));
  let mut jit = expect_value(Jit::new_host());
  expect_ok(jit.add_object(object));
  expect_ok(jit.add_ir("declare i32 @obj_answer()\ndefine i32 @call_object() {\nentry:\n  %value = call i32 @obj_answer()\n  ret i32 %value\n}\n"));
  let caller = expect_value(jit.lookup("call_object"));
  assert_eq!(expect_value(caller.call_i32()), 42);
  let object_symbol = expect_value(jit.lookup("obj_answer"));
  assert(object_symbol.signature() == JitSignature::Unsupported);
  assert_error_message(
    expect_error(object_symbol.call_i32()),
    ErrorKind::InvalidArgument,
    "symbol 'obj_answer' has an unsupported JIT signature; call_i32 requires i32 ()",
  );
  drop(object_symbol);
  drop(caller);

  let bad_bytes: [u8; 3] = [1u8, 2u8, 3u8];
  let bad_object = expect_value(MemoryBuffer::from_bytes(&bad_bytes[..], "bad-object"));
  assert_non_empty_message(
    expect_error(jit.add_object(bad_object)),
    ErrorKind::JitFailed,
  );
}

@test
func jit_creation_from_target_machine_and_debug_support_work() {
  let machine = host_machine();
  let mut jit = expect_value(Jit::new(machine));
  expect_ok(jit.enable_debug_support());
  expect_ok(jit.add_ir("define i32 @main() {\nentry:\n  ret i32 42\n}\n"));
  let symbol = expect_value(jit.lookup("main"));
  assert_eq!(expect_value(symbol.call_i32()), 42);
}

@test
func jit_signature_and_error_kind_names_are_stable() {
  assert(JitSignature::Void.name() == "Void");
  assert(JitSignature::I32.name() == "I32");
  assert(JitSignature::I32FromI32.name() == "I32FromI32");
  assert(JitSignature::I32FromI32I32.name() == "I32FromI32I32");
  assert(JitSignature::I64.name() == "I64");
  assert(JitSignature::I64FromI64.name() == "I64FromI64");
  assert(JitSignature::I64FromI64I64.name() == "I64FromI64I64");
  assert(JitSignature::F64.name() == "F64");
  assert(JitSignature::F64FromF64.name() == "F64FromF64");
  assert(JitSignature::F64FromF64F64.name() == "F64FromF64F64");
  assert(JitSignature::Unsupported.name() == "Unsupported");
  assert(JitSignature::Void.display_name() == "void ()");
  assert(JitSignature::I32FromI32I32.display_name() == "i32 (i32, i32)");
  assert(JitSignature::I64FromI64I64.display_name() == "i64 (i64, i64)");
  assert(JitSignature::F64FromF64F64.display_name() == "f64 (f64, f64)");
  assert(JitSignature::Unsupported.display_name() == "unsupported");
  assert(JitSignature::Void.is_supported());
  assert(!JitSignature::Unsupported.is_supported());
  assert(ErrorKind::JitFailed.name() == "JitFailed");
  assert(ErrorKind::JitLookupFailed.name() == "JitLookupFailed");
  assert(ErrorKind::JitDuplicateSymbol.name() == "JitDuplicateSymbol");
}

@test
func jit_lifecycle_repeats_and_drops_unmaterialized_modules() {
  let mut iteration = 0usize;
  while iteration < 12usize {
    let mut jit = expect_value(Jit::new_host());
    expect_ok(jit.add_ir("define i32 @entry() {\nentry:\n  ret i32 42\n}\n"));
    if iteration % 2usize == 0usize {
      let symbol = expect_value(jit.lookup("entry"));
      assert_eq!(expect_value(symbol.call_i32()), 42);
      drop(symbol);
    }
    let context = expect_value(Context::new());
    let pending = build_return_i32_module(&context, "pending", "unused", 7);
    expect_ok(jit.add_module(pending));
    drop(jit);
    iteration += 1usize;
  }
}
