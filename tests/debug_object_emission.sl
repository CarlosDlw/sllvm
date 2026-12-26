// Integration test for debug-section emission: builds a complete DIBuilder
// debug module, verifies it, emits a host object, parses the ELF64 section-name
// table in the test, and requires .debug_info, .debug_abbrev, and .debug_line.
// Exercises only the public sllvm API.

use sllvm::BasicBlock;
use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::DebugFlag;
use sllvm::DebugFlags;
use sllvm::DIBasicType;
use sllvm::DIBuilder;
use sllvm::DICompileUnit;
use sllvm::DIFile;
use sllvm::DILocation;
use sllvm::DISubprogram;
use sllvm::DISubroutineType;
use sllvm::DIType;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Error;
use sllvm::Function;
use sllvm::Module;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::TypeEncoding;
use sllvm::DEBUG_METADATA_VERSION;
use sllvm::targets::host_triple;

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

func expect_string(result: Result<String, Error>) -> String {
  expect_value(result)
}

func expect_file<'ctx>(result: Result<DIFile<'ctx>, Error>) -> DIFile<'ctx> {
  expect_value(result)
}

func expect_compile_unit<'ctx>(
  result: Result<DICompileUnit<'ctx>, Error>,
) -> DICompileUnit<'ctx> {
  expect_value(result)
}

func expect_basic_type<'ctx>(
  result: Result<DIBasicType<'ctx>, Error>,
) -> DIBasicType<'ctx> {
  expect_value(result)
}

func expect_subroutine_type<'ctx>(
  result: Result<DISubroutineType<'ctx>, Error>,
) -> DISubroutineType<'ctx> {
  expect_value(result)
}

func expect_subprogram<'ctx>(
  result: Result<DISubprogram<'ctx>, Error>,
) -> DISubprogram<'ctx> {
  expect_value(result)
}

func expect_location<'ctx>(
  result: Result<DILocation<'ctx>, Error>,
) -> DILocation<'ctx> {
  expect_value(result)
}

func read_u16_le(bytes: *[u8], offset: usize) -> u32 {
  assert(offset + 2usize <= bytes.len());
  (bytes[offset] as u32) | ((bytes[offset + 1usize] as u32) << 8u32)
}

func read_u32_le(bytes: *[u8], offset: usize) -> u32 {
  assert(offset + 4usize <= bytes.len());
  (bytes[offset] as u32)
    | ((bytes[offset + 1usize] as u32) << 8u32)
    | ((bytes[offset + 2usize] as u32) << 16u32)
    | ((bytes[offset + 3usize] as u32) << 24u32)
}

func read_u64_le(bytes: *[u8], offset: usize) -> u64 {
  assert(offset + 8usize <= bytes.len());
  let low = read_u32_le(bytes, offset) as u64;
  let high = read_u32_le(bytes, offset + 4usize) as u64;
  low | (high << 32u64)
}

func section_name_matches(
  bytes: *[u8],
  name_offset: usize,
  expected: *str,
) -> bool {
  let wanted = expected.as_bytes();
  if name_offset + wanted.len() >= bytes.len() {
    return false;
  }
  let mut index = 0usize;
  while index < wanted.len() {
    if bytes[name_offset + index] != wanted[index] {
      return false;
    }
    index += 1usize;
  }
  bytes[name_offset + wanted.len()] == 0u8
}

struct DebugSections {
  info: bool,
  abbrev: bool,
  line: bool,
}

func parse_debug_sections(bytes: *[u8]) -> DebugSections {
  assert_eq!(bytes[0], 127u8);
  assert_eq!(bytes[1], 69u8);
  assert_eq!(bytes[2], 76u8);
  assert_eq!(bytes[3], 70u8);
  assert_eq!(bytes[4], 2u8);
  assert_eq!(bytes[5], 1u8);
  let section_table_offset = read_u64_le(bytes, 40usize) as usize;
  let section_entry_size = read_u16_le(bytes, 58usize) as usize;
  let section_count = read_u16_le(bytes, 60usize) as usize;
  let string_table_index = read_u16_le(bytes, 62usize) as usize;
  assert(section_entry_size >= 64usize);
  assert(section_count > 0usize);
  assert(string_table_index < section_count);
  let string_header = section_table_offset + string_table_index * section_entry_size;
  let string_table_offset = read_u64_le(bytes, string_header + 24usize) as usize;
  let mut sections = DebugSections {
    info: false,
    abbrev: false,
    line: false,
  };
  let mut index = 0usize;
  while index < section_count {
    let header = section_table_offset + index * section_entry_size;
    let name_offset = read_u32_le(bytes, header) as usize;
    let absolute = string_table_offset + name_offset;
    if section_name_matches(bytes, absolute, ".debug_info") {
      sections.info = true;
    }
    if section_name_matches(bytes, absolute, ".debug_abbrev") {
      sections.abbrev = true;
    }
    if section_name_matches(bytes, absolute, ".debug_line") {
      sections.line = true;
    }
    index += 1usize;
  }
  sections
}

@test
func debug_object_emission_contains_dwarf_sections() {
  let context = expect_context(Context::new());
  let mut module = expect_module(Module::new(&context, "debug-object"));
  expect_ok(module.set_debug_info_version(DEBUG_METADATA_VERSION));
  expect_ok(module.set_dwarf_version(5u32));
  let mut di = expect_value(DIBuilder::new(&module));
  let file = expect_file(di.file("program.c", "/src"));
  let compile_unit = expect_compile_unit(di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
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
  ));
  let llvm_i32 = expect_type(context.int32_type());
  let int_type = expect_basic_type(di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  ));
  let params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(llvm_i32, &params[..], false),
  );
  let function = expect_function(module.add_function("compute", function_type));
  let entry = expect_block(function.append_basic_block("entry"));
  let parameter_types: [DIType; 0] = [];
  let subroutine_type = expect_subroutine_type(di.subroutine_type(
    file,
    Option::Some(int_type.as_type()),
    &parameter_types[..],
    DebugFlags::none().with(DebugFlag::Prototyped),
  ));
  let subprogram = expect_subprogram(di.subprogram(
    compile_unit.as_scope(),
    "compute",
    "compute",
    file,
    1u32,
    subroutine_type,
    true,
    true,
    1u32,
    DebugFlags::none().with(DebugFlag::Prototyped),
    false,
  ));
  expect_ok(function.set_subprogram(subprogram));
  let location = expect_location(di.debug_location(
    1u32,
    1u32,
    subprogram.as_scope(),
    Option::None,
  ));
  let mut builder = expect_value(Builder::new(&module));
  expect_ok(builder.position_at_end(entry));
  expect_ok(builder.set_debug_location(location));
  let answer = expect_value(builder.int_constant(llvm_i32, 42));
  let _ = expect_value(builder.build_ret(answer));
  drop(builder);
  expect_ok(di.finalize());
  drop(di);
  expect_ok(module.verify());

  let target = expect_value(Target::host());
  let triple = expect_string(host_triple());
  let mut options = expect_value(TargetMachineOptions::new());
  expect_ok(options.set_optimization_level(CodeGenOptimizationLevel::None));
  let machine = expect_value(TargetMachine::new(target, triple.as_str(), &options));
  expect_ok(machine.configure_module(&mut module));
  let object = expect_value(machine.emit_object_to_memory_buffer(&module));
  let bytes = expect_value(object.bytes());
  assert!(bytes.len() > 64usize);
  let sections = parse_debug_sections(bytes);
  assert!(sections.info);
  assert!(sections.abbrev);
  assert!(sections.line);
}
