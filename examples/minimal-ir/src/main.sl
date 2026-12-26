// Minimal IR builder: create a module with one function that returns 42,
// verify it, and print the generated LLVM IR.

use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::Type;

func build_ir(context: *Context) -> Result<String, Error> {
  let module = Module::new(context, "minimal-ir")?;
  let i32_type = context.int32_type()?;
  let no_params: [Type; 0] = [];
  let function_type = context.function_type(i32_type, &no_params[..], false)?;
  let function = module.add_function("answer", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let value = builder.int_constant(i32_type, 42)?;
  builder.build_ret(value)?;
  drop(builder);
  module.verify()?;
  module.print_to_string()
}

func report(error: Error) -> i32 {
  match error.message() {
    Option::Some(message) => println!("minimal-ir: error: {}", message),
    Option::None => println!("minimal-ir: error: {}", error.kind().name()),
  }
  1
}

func main() -> i32 {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(error) => return report(error),
  };
  let ir = match build_ir(&context) {
    Result::Ok(value) => value,
    Result::Err(error) => return report(error),
  };
  println!("minimal-ir: answer returns i32 42");
  println!("{}", ir.as_str());
  if ir.as_str().contains("define i32 @answer()") {
    0
  } else {
    println!("minimal-ir: generated IR is missing the answer function");
    1
  }
}
