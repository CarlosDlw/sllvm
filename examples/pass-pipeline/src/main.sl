// Pass pipeline sample: build a small function, run the New Pass Manager O2
// pipeline through a host TargetMachine, and print the IR before and after
// optimization.

use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::run_passes;
use sllvm::targets::host_triple;

func fail(error: Error) -> i32 {
  match error.message() {
    Option::Some(message) => println!("pass-pipeline: error: {}", message),
    Option::None => println!("pass-pipeline: error: {}", error.kind().name()),
  }
  1
}

func run() -> Result<(), Error> {
  let context = Context::new()?;
  let mut module = Module::new(&context, "pass-pipeline")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 1] = [i32_type];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("fold_me", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let parameter = function.param(0usize)?;
  let parameter_value = parameter.as_int_value()?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let two = builder.int_constant(i32_type, 2)?;
  let three = builder.int_constant(i32_type, 3)?;
  let product = builder.build_mul(two, three, "constant_product")?;
  let sum = builder.build_add(parameter_value, product, "sum")?;
  let zero = builder.int_constant(i32_type, 0)?;
  let shifted = builder.build_add(sum, zero, "shifted")?;
  let _ = builder.build_ret(shifted)?;
  drop(builder);
  module.verify()?;

  let before = module.print_to_string()?;
  println!("pass-pipeline: before optimization:\n{}", before.as_str());

  let host = Target::host()?;
  let triple = host_triple()?;
  let mut machine_options = TargetMachineOptions::new()?;
  machine_options.set_optimization_level(CodeGenOptimizationLevel::Default)?;
  let machine = TargetMachine::new(host, triple.as_str(), &machine_options)?;
  machine.configure_module(&mut module)?;

  let mut options = PassBuilderOptions::new()?;
  options.set_verify_each(true)?;
  options.set_loop_interleaving(true)?;
  options.set_loop_vectorization(true)?;
  options.set_slp_vectorization(true)?;
  options.set_loop_unrolling(true)?;
  run_passes(
    &module,
    PassPipelinePreset::O2.pipeline(),
    &machine,
    &options,
  )?;
  module.verify()?;
  let after = module.print_to_string()?;
  println!("pass-pipeline: after O2 optimization:\n{}", after.as_str());
  if after.as_str().contains("add nsw i32") || after.as_str().contains("add i32") {
    println!("pass-pipeline: O2 kept a valid fold_me function");
    Result::Ok(())
  } else {
    Result::Err(Error::with_message(
      sllvm::ErrorKind::InvalidArgument,
      "optimized module is missing the expected addition",
    ))
  }
}

func main() -> i32 {
  match run() {
    Result::Ok(_) => 0,
    Result::Err(error) => fail(error),
  }
}
