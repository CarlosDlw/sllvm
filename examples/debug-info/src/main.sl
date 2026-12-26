// Debug-info sample: attach a compile unit, subprogram, parameter metadata,
// and debug locations to a generated function, finalize the debug builder, and
// print the IR containing DWARF metadata.

use sllvm::Builder;
use sllvm::Context;
use sllvm::DIBuilder;
use sllvm::DIType;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::DebugFlag;
use sllvm::DebugFlags;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Module;
use sllvm::Type;
use sllvm::TypeEncoding;
use sllvm::DEBUG_METADATA_VERSION;

func fail(error: Error) -> i32 {
  match error.message() {
    Option::Some(message) => println!("debug-info: error: {}", message),
    Option::None => println!("debug-info: error: {}", error.kind().name()),
  }
  1
}

func run() -> Result<(), Error> {
  let context = Context::new()?;
  let mut module = Module::new(&context, "debug-info")?;
  module.set_debug_info_version(DEBUG_METADATA_VERSION)?;
  module.set_dwarf_version(5u32)?;

  let i32_type = context.int32_type()?;
  let params: [Type; 1] = [i32_type];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("square", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let parameter = function.param(0usize)?;

  let mut di = DIBuilder::new(&module)?;
  let file = di.file("square.c", "/src")?;
  let unit = di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm-example",
    false,
    "-g",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    true,
    false,
    "",
    "",
  )?;
  let int_type = di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  )?;
  let parameter_types: [DIType; 1] = [int_type.as_type()];
  let subroutine = di.subroutine_type(
    file,
    Option::Some(int_type.as_type()),
    &parameter_types[..],
    DebugFlags::none().with(DebugFlag::Prototyped),
  )?;
  let subprogram = di.subprogram(
    unit.as_scope(),
    "square",
    "square",
    file,
    1u32,
    subroutine,
    true,
    true,
    1u32,
    DebugFlags::none().with(DebugFlag::Prototyped),
    false,
  )?;
  function.set_subprogram(subprogram)?;
  let parameter_variable = di.parameter_variable(
    subprogram.as_scope(),
    "value",
    1u32,
    file,
    1u32,
    int_type.as_type(),
    true,
    DebugFlags::none().with(DebugFlag::Prototyped),
  )?;
  let no_ops: [u64; 0] = [];
  let expression = di.expression(&no_ops[..])?;
  let location = di.debug_location(2u32, 3u32, subprogram.as_scope(), Option::None)?;

  let parameter_int = parameter.as_int_value()?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  builder.set_debug_location(location)?;
  let constant = builder.int_constant(i32_type, 2)?;
  let squared = builder.build_mul(parameter_int, constant, "squared")?;
  let result_value = squared.to_value()?;
  let _ = builder.build_ret(squared)?;
  di.insert_declare_at_end(
    result_value,
    parameter_variable,
    expression,
    location,
    entry,
  )?;
  di.finalize()?;
  drop(di);
  drop(builder);
  module.verify()?;

  let printed = module.print_to_string()?;
  print!("{}", printed.as_str());
  if printed.as_str().contains("!DICompileUnit")
    && printed.as_str().contains("!DISubprogram")
    && printed.as_str().contains("name: \"square\"")
  {
    println!("debug-info: attached DWARF compile unit and subprogram");
    Result::Ok(())
  } else {
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata is missing from the printed module",
    ))
  }
}

func main() -> i32 {
  match run() {
    Result::Ok(_) => 0,
    Result::Err(error) => fail(error),
  }
}
