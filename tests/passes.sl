// Integration tests for New Pass Manager options, presets, module and function
// pipelines, optimization behavior, validation errors, handle invalidation,
// and LLVM 23 size-preset handling. Exercises only the public sllvm API.

use sllvm::AttributeLocation;
use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::Context;
use sllvm::EnumAttribute;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::InstructionValue;
use sllvm::IntPredicate;
use sllvm::IntValue;
use sllvm::Module;
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::PointerValue;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::run_passes;
use sllvm::run_passes_on_function;
use sllvm::targets::host_triple;
use std::result::Result;

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(error) => match error.message() {
      Option::Some(message) => panic(message),
      Option::None => panic("operation must succeed"),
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

func assert_error(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("the error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the error message must match");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

func assert_non_empty_message(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message.is_empty() {
        panic("the error message must not be empty");
      }
    }
    Option::None => panic("the error must carry its message"),
  }
}

func expect_context(result: Result<Context, Error>) -> Context {
  expect_value(result)
}

func expect_module<'ctx>(result: Result<Module<'ctx>, Error>) -> Module<'ctx> {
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

func expect_builder<'m, 'ctx>(
  result: Result<Builder<'m, 'ctx>, Error>,
) -> Builder<'m, 'ctx> {
  expect_value(result)
}

func expect_instruction<'m, 'ctx>(
  result: Result<InstructionValue<'m, 'ctx>, Error>,
) -> InstructionValue<'m, 'ctx> {
  expect_value(result)
}

func expect_int_value<'m, 'ctx>(
  result: Result<IntValue<'m, 'ctx>, Error>,
) -> IntValue<'m, 'ctx> {
  expect_value(result)
}

func expect_pointer<'m, 'ctx>(
  result: Result<PointerValue<'m, 'ctx>, Error>,
) -> PointerValue<'m, 'ctx> {
  expect_value(result)
}

func expect_parameter<'m, 'ctx>(
  result: Result<sllvm::Parameter<'m, 'ctx>, Error>,
) -> sllvm::Parameter<'m, 'ctx> {
  expect_value(result)
}

func expect_string(result: Result<String, Error>) -> String {
  expect_value(result)
}

func expect_named_function<'m, 'ctx>(
  result: Result<Option<Function<'m, 'ctx>>, Error>,
) -> Function<'m, 'ctx> {
  match expect_value(result) {
    Option::Some(function) => function,
    Option::None => panic("named function must exist"),
  }
}

func host_machine() -> TargetMachine {
  let target = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let options = expect_value(TargetMachineOptions::new());
  expect_value(TargetMachine::new(target, triple.as_str(), &options))
}

func build_fold_and_dead_module<'ctx>(
  context: *'ctx Context,
) -> Module<'ctx> {
  let ir = "define i32 @folded() {\nentry:\n  %sum = add i32 20, 22\n  ret i32 %sum\n}\ndefine i32 @dead() {\nentry:\n  %unused = add i32 20, 22\n  ret i32 7\n}\n";
  expect_module(Module::parse_ir(context, ir))
}

func build_memory_module<'ctx>(context: *'ctx Context) -> Module<'ctx> {
  let mut module = expect_module(Module::new(context, "pass-memory"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(context.function_type(i32_type, &params[..], false));
  let function = expect_function(module.add_function("memory", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let mut builder = expect_builder(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  let slot = expect_pointer(builder.build_alloca(i32_type, "slot"));
  let value = expect_int_value(builder.int_constant(i32_type, 7));
  let value_generic = expect_value(value.to_value());
  expect_instruction(builder.build_store(value_generic, slot));
  let load = expect_instruction(builder.build_load(i32_type, slot, "loaded"));
  let loaded = expect_int_value(load.as_int_value());
  expect_instruction(builder.build_ret(loaded));
  drop(builder);
  module
}

func build_fill_loop_module<'ctx>(context: *'ctx Context) -> Module<'ctx> {
  let mut module = expect_module(Module::new(context, "pass-vectorize"));
  let void_type = expect_type(context.void_type());
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let ptr_type = expect_type(context.pointer_type());
  let params: [Type; 1] = [ptr_type];
  let function_type = expect_type(context.function_type(void_type, &params[..], false));
  let function = expect_function(module.add_function("fill", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let loop_block = expect_block(function.append_basic_block("loop"));
  let exit = expect_block(function.append_basic_block("exit"));
  let mut builder = expect_builder(Builder::new(&module));

  let base = expect_value(expect_parameter(function.param(0usize)).to_value());
  expect_ok(builder.position_at_end(entry));
  let zero = expect_int_value(builder.int_constant(i64_type, 0));
  let zero_value = expect_value(zero.to_value());
  expect_instruction(builder.build_br(loop_block));

  expect_ok(builder.position_at_end(loop_block));
  let index_instruction = expect_instruction(builder.build_phi(i64_type, "index"));
  let index = expect_int_value(index_instruction.as_int_value());
  let index_value = expect_value(index.to_value());
  let indices = [index_value];
  let element = expect_value(
    builder.build_in_bounds_gep(i32_type, base, &indices[..], "element"),
  );
  let element_pointer = expect_pointer(element.to_pointer_value());
  let truncated = expect_int_value(builder.build_trunc(index, i32_type, "value"));
  let truncated_value = expect_value(truncated.to_value());
  expect_instruction(builder.build_store(truncated_value, element_pointer));
  let one = expect_int_value(builder.int_constant(i64_type, 1));
  let next = expect_int_value(builder.build_add(index, one, "index.next"));
  let next_value = expect_value(next.to_value());
  let limit = expect_int_value(builder.int_constant(i64_type, 128));
  let condition = expect_int_value(
    builder.build_icmp(IntPredicate::Slt, next, limit, "continue"),
  );
  expect_instruction(builder.build_condbr(condition, loop_block, exit));
  expect_ok(index_instruction.add_phi_incoming(zero_value, entry));
  expect_ok(index_instruction.add_phi_incoming(next_value, loop_block));

  expect_ok(builder.position_at_end(exit));
  expect_instruction(builder.build_ret_void());
  drop(builder);
  module
}

func build_two_function_module<'ctx>(
  context: *'ctx Context,
  name: *str,
) -> Module<'ctx> {
  let ir = "define i32 @first(i32 %x) {\nentry:\n  %sum = mul i32 %x, 0\n  ret i32 %sum\n}\ndefine i32 @second(i32 %x) {\nentry:\n  %other.sum = mul i32 %x, 2\n  ret i32 %other.sum\n}\n";
  let mut module = expect_module(Module::parse_ir(context, ir));
  expect_ok(module.set_identifier(name));
  module
}

@test
func pass_presets_and_options_are_typed_and_validated() {
  assert_eq!(PassPipelinePreset::O0.name(), "O0");
  assert_eq!(PassPipelinePreset::O1.name(), "O1");
  assert_eq!(PassPipelinePreset::O2.name(), "O2");
  assert_eq!(PassPipelinePreset::O3.name(), "O3");
  assert_eq!(PassPipelinePreset::Os.name(), "Os");
  assert_eq!(PassPipelinePreset::Oz.name(), "Oz");
  assert_eq!(PassPipelinePreset::O0.pipeline(), "default<O0>");
  assert_eq!(PassPipelinePreset::O1.pipeline(), "default<O1>");
  assert_eq!(PassPipelinePreset::O2.pipeline(), "default<O2>");
  assert_eq!(PassPipelinePreset::O3.pipeline(), "default<O3>");
  assert_eq!(PassPipelinePreset::Os.pipeline(), "default<Os>");
  assert_eq!(PassPipelinePreset::Oz.pipeline(), "default<Oz>");
  assert(PassPipelinePreset::O2 == PassPipelinePreset::O2);
  assert(PassPipelinePreset::O2 != PassPipelinePreset::O3);
  let copied = PassPipelinePreset::Os;
  assert_eq!(copied.clone().name(), "Os");

  let mut options = expect_value(PassBuilderOptions::new());
  expect_ok(options.set_verify_each(true));
  expect_ok(options.set_verify_each(false));
  expect_ok(options.set_debug_logging(true));
  expect_ok(options.set_debug_logging(false));
  expect_ok(options.set_aa_pipeline("basic-aa"));
  expect_ok(options.set_aa_pipeline("basic-aa,globals-aa"));
  expect_ok(options.set_loop_interleaving(true));
  expect_ok(options.set_loop_interleaving(false));
  expect_ok(options.set_loop_vectorization(true));
  expect_ok(options.set_loop_vectorization(false));
  expect_ok(options.set_slp_vectorization(true));
  expect_ok(options.set_slp_vectorization(false));
  expect_ok(options.set_loop_unrolling(true));
  expect_ok(options.set_loop_unrolling(false));
  expect_ok(options.set_forget_all_scev_in_loop_unroll(true));
  expect_ok(options.set_forget_all_scev_in_loop_unroll(false));
  expect_ok(options.set_licm_mssa_opt_cap(0u32));
  expect_ok(options.set_licm_mssa_opt_cap(4294967295u32));
  expect_ok(options.set_licm_mssa_no_acc_for_promotion_cap(0u32));
  expect_ok(options.set_licm_mssa_no_acc_for_promotion_cap(4294967295u32));
  expect_ok(options.set_call_graph_profile(true));
  expect_ok(options.set_call_graph_profile(false));
  expect_ok(options.set_merge_functions(true));
  expect_ok(options.set_merge_functions(false));
  expect_ok(options.set_inliner_threshold(-2147483648i64));
  expect_ok(options.set_inliner_threshold(2147483647i64));

  assert_error(
    expect_error(options.set_aa_pipeline("")),
    ErrorKind::InvalidArgument,
    "AA pipeline must not be empty",
  );
  let nul_error = expect_error(options.set_aa_pipeline("ab\u{0}cd"));
  assert_error(
    nul_error,
    ErrorKind::NulInString,
    "interior zero byte at position 2",
  );
  assert_error(
    expect_error(options.set_inliner_threshold(2147483648i64)),
    ErrorKind::InvalidArgument,
    "inliner threshold must fit in a 32-bit signed integer",
  );
  assert_error(
    expect_error(options.set_inliner_threshold(-2147483649i64)),
    ErrorKind::InvalidArgument,
    "inliner threshold must fit in a 32-bit signed integer",
  );
}

@test
func pass_pipeline_folds_constants_removes_dead_code_and_promotes_allocas() {
  let machine = host_machine();
  let context = expect_context(Context::new());
  let mut module = build_fold_and_dead_module(&context);
  expect_ok(machine.configure_module(&mut module));
  let mut options = expect_value(PassBuilderOptions::new());
  expect_ok(options.set_verify_each(true));
  expect_ok(run_passes(&module, "function(instcombine,dce)", &machine, &options));
  expect_ok(module.verify());
  let ir = expect_string(module.print_to_string());
  assert!(ir.as_str().contains("ret i32 42"));
  assert!(!ir.as_str().contains("add i32"));

  let memory_context = expect_context(Context::new());
  let mut memory_module = build_memory_module(&memory_context);
  expect_ok(machine.configure_module(&mut memory_module));
  expect_ok(run_passes(
    &memory_module,
    "function(mem2reg,sroa,instcombine)",
    &machine,
    &options,
  ));
  expect_ok(memory_module.verify());
  let memory_ir = expect_string(memory_module.print_to_string());
  assert!(!memory_ir.as_str().contains("alloca"));
  assert!(memory_ir.as_str().contains("ret i32 7"));
}

@test
func pass_options_keep_aa_pipeline_alive_across_repeated_runs() {
  let machine = host_machine();
  let context = expect_context(Context::new());
  let mut module = build_memory_module(&context);
  expect_ok(machine.configure_module(&mut module));
  let mut options = expect_value(PassBuilderOptions::new());
  expect_ok(options.set_aa_pipeline("basic-aa,globals-aa"));
  expect_ok(options.set_loop_vectorization(true));
  expect_ok(options.set_verify_each(true));
  expect_ok(run_passes(
    &module,
    "function(mem2reg,instcombine)",
    &machine,
    &options,
  ));
  expect_ok(module.verify());
  expect_ok(run_passes(&module, "function(dce,instcombine)", &machine, &options));
  expect_ok(module.verify());
  expect_ok(options.set_aa_pipeline("basic-aa"));
  expect_ok(run_passes(&module, "verify", &machine, &options));
  expect_ok(module.verify());
  let ir = expect_string(module.print_to_string());
  assert!(!ir.as_str().contains("alloca"));
  assert!(ir.as_str().contains("ret i32 7"));
}

@test
func pass_pipeline_vectorizes_a_loop_preserving_verification() {
  let machine = host_machine();
  let context = expect_context(Context::new());
  let mut module = build_fill_loop_module(&context);
  expect_ok(machine.configure_module(&mut module));
  let mut options = expect_value(PassBuilderOptions::new());
  expect_ok(options.set_loop_vectorization(true));
  expect_ok(options.set_loop_interleaving(true));
  expect_ok(options.set_verify_each(true));
  expect_ok(run_passes(&module, "function(loop-vectorize)", &machine, &options));
  expect_ok(module.verify());
  let ir = expect_string(module.print_to_string());
  assert!(ir.as_str().contains("vector.body"));
  assert!(ir.as_str().contains("<4 x i32>"));
}

@test
func pass_pipeline_size_presets_apply_llvm23_attributes() {
  let machine = host_machine();
  let context = expect_context(Context::new());
  let mut module = build_two_function_module(&context, "pass-size-presets");
  expect_ok(machine.configure_module(&mut module));
  let mut options = expect_value(PassBuilderOptions::new());
  expect_ok(options.set_verify_each(true));

  expect_ok(run_passes(&module, PassPipelinePreset::Os.pipeline(), &machine, &options));
  expect_ok(module.verify());
  let first_os = expect_named_function(module.named_function("first"));
  let second_os = expect_named_function(module.named_function("second"));
  assert!(
    expect_value(first_os.enum_attribute(
      AttributeLocation::Function,
      EnumAttribute::OptimizeForSize,
    ))
    .is_some()
  );
  assert!(
    expect_value(second_os.enum_attribute(
      AttributeLocation::Function,
      EnumAttribute::OptimizeForSize,
    ))
    .is_some()
  );

  expect_ok(run_passes(&module, PassPipelinePreset::Oz.pipeline(), &machine, &options));
  expect_ok(module.verify());
  let first_oz = expect_named_function(module.named_function("first"));
  assert!(
    expect_value(first_oz.enum_attribute(
      AttributeLocation::Function,
      EnumAttribute::MinSize,
    ))
    .is_some()
  );
  let ir = expect_string(module.print_to_string());
  assert!(ir.as_str().contains("optsize"));
  assert!(ir.as_str().contains("minsize"));

  assert_error(
    expect_error(run_passes(&module, "default<Os>,verify", &machine, &options)),
    ErrorKind::PassPipelineFailed,
    "LLVM 23 removed default<Os> and default<Oz>; run the exact preset pipeline or use default<O2> with optsize or minsize attributes",
  );
  assert_error(
    expect_error(run_passes(&module, "function(default<Oz>)", &machine, &options)),
    ErrorKind::PassPipelineFailed,
    "LLVM 23 removed default<Os> and default<Oz>; run the exact preset pipeline or use default<O2> with optsize or minsize attributes",
  );
  expect_ok(module.verify());
}

@test
func pass_pipeline_errors_preserve_module_and_gate_handles() {
  let machine = host_machine();
  let context = expect_context(Context::new());
  let mut module = build_fold_and_dead_module(&context);
  expect_ok(machine.configure_module(&mut module));
  let mut options = expect_value(PassBuilderOptions::new());

  let first_handle = expect_named_function(module.named_function("folded"));
  let block_handle = match first_handle.entry_block() {
    Option::Some(value) => value,
    Option::None => panic("the function must have an entry block"),
  };

  assert_error(
    expect_error(run_passes(&module, "", &machine, &options)),
    ErrorKind::InvalidArgument,
    "pass pipeline must not be empty",
  );
  assert_error(
    expect_error(run_passes(&module, "verify\u{0}now", &machine, &options)),
    ErrorKind::NulInString,
    "interior zero byte at position 6",
  );
  let _ = expect_string(block_handle.name());
  assert_error(
    expect_error(run_passes(&module, "not-a-real-pass", &machine, &options)),
    ErrorKind::PassPipelineFailed,
    "unknown pass name 'not-a-real-pass'",
  );
  assert_error(
    expect_error(block_handle.to_value()),
    ErrorKind::InvalidArgument,
    "basic block is no longer valid",
  );
  assert_error(
    expect_error(first_handle.add_target_dependent_attr("target-cpu", "generic")),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  expect_ok(module.verify());

  let malformed = expect_error(run_passes(&module, "function(", &machine, &options));
  assert_non_empty_message(malformed, ErrorKind::PassPipelineFailed);
  expect_ok(module.verify());
  expect_ok(run_passes(&module, "verify", &machine, &options));
  expect_ok(module.verify());

  let invalid_context = expect_context(Context::new());
  let mut invalid_module = expect_module(Module::new(&invalid_context, "invalid-passes"));
  expect_ok(machine.configure_module(&mut invalid_module));
  let i32_type = expect_type(invalid_context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(
    invalid_context.function_type(i32_type, &params[..], false),
  );
  let broken = expect_function(invalid_module.add_function("broken", function_type));
  let broken_block = expect_block(broken.append_basic_block("entry"));
  assert_non_empty_message(
    expect_error(run_passes(&invalid_module, "verify", &machine, &options)),
    ErrorKind::VerifyFailed,
  );
  let _ = expect_string(broken_block.name());
  assert_non_empty_message(
    expect_error(run_passes_on_function(&broken, "instcombine", &machine, &options)),
    ErrorKind::VerifyFailed,
  );
  let _ = expect_string(broken_block.name());
}

@test
func pass_pipeline_runs_function_pipelines_and_invalidates_handles() {
  let machine = host_machine();
  let context = expect_context(Context::new());
  let mut module = build_two_function_module(&context, "pass-function-runner");
  expect_ok(machine.configure_module(&mut module));
  let mut options = expect_value(PassBuilderOptions::new());
  expect_ok(options.set_verify_each(true));

  let first = expect_named_function(module.named_function("first"));
  expect_ok(run_passes_on_function(&first, "instcombine", &machine, &options));
  expect_ok(module.verify());
  assert_error(
    expect_error(first.add_target_dependent_attr("target-cpu", "generic")),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  let ir = expect_string(module.print_to_string());
  assert!(ir.as_str().contains("ret i32 0"));
  assert!(ir.as_str().contains("other.sum"));

  let second = expect_named_function(module.named_function("second"));
  assert_non_empty_message(
    expect_error(run_passes_on_function(
      &second,
      "not-a-real-pass",
      &machine,
      &options,
    )),
    ErrorKind::PassPipelineFailed,
  );
  expect_ok(module.verify());
  assert_error(
    expect_error(second.add_target_dependent_attr("target-cpu", "generic")),
    ErrorKind::InvalidArgument,
    "function is no longer valid",
  );
  let second_after = expect_named_function(module.named_function("second"));

  assert_error(
    expect_error(run_passes_on_function(
      &second_after,
      PassPipelinePreset::Os.pipeline(),
      &machine,
      &options,
    )),
    ErrorKind::PassPipelineFailed,
    "module pipeline presets cannot run on a single function; use run_passes",
  );
  expect_ok(module.verify());
  let second_final = expect_named_function(module.named_function("second"));
  expect_ok(run_passes_on_function(
    &second_final,
    "instcombine",
    &machine,
    &options,
  ));
  expect_ok(module.verify());
  let final_ir = expect_string(module.print_to_string());
  assert!(final_ir.as_str().contains("other.sum"));
}
