// Integration tests for function properties: linkage, visibility, DLL
// storage, unnamed address, calling convention, alignment, section, GC name,
// comdat, and personality.

use sllvm::Builder;
use sllvm::CallingConv;
use sllvm::ComdatSelectionKind;
use sllvm::Context;
use sllvm::DLLStorageClass;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Linkage;
use sllvm::Module;
use sllvm::Type;
use sllvm::UnnamedAddr;
use sllvm::Visibility;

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
func function_properties_round_trip_and_print_ir() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "function-properties"));
  let void_type = expect_type(context.void_type());
  let no_params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(void_type, &no_params[..], false),
  );
  let function = expect_function(module.add_function("props", function_type));
  let entry = match function.append_basic_block("entry") {
    Result::Ok(block) => block,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(builder.position_at_end(entry));
  match builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  drop(builder);

  expect_ok(function.set_linkage(Linkage::Internal));
  expect_ok(function.set_visibility(Visibility::Hidden));
  assert(expect_value(function.visibility()) == Visibility::Hidden);
  expect_ok(function.set_visibility(Visibility::Protected));
  expect_ok(function.set_dll_storage_class(DLLStorageClass::DLLExport));
  expect_ok(function.set_unnamed_address(UnnamedAddr::LocalUnnamedAddr));
  expect_ok(function.set_alignment(8u32));
  expect_ok(function.set_section(".text.props"));
  expect_ok(function.set_gc_name("shadow-stack"));
  expect_ok(function.set_calling_convention(CallingConv::Fast));

  assert(expect_value(function.linkage()) == Linkage::Internal);
  assert(expect_value(function.visibility()) == Visibility::Protected);
  assert(
    expect_value(function.dll_storage_class()) == DLLStorageClass::DLLExport,
  );
  assert(
    expect_value(function.unnamed_address()) == UnnamedAddr::LocalUnnamedAddr,
  );
  assert_eq!(expect_value(function.alignment()), 8u32);
  assert_eq!(expect_string(function.section()).as_str(), ".text.props");
  assert_eq!(expect_string(function.gc_name()).as_str(), "shadow-stack");
  assert(expect_value(function.calling_convention()) == CallingConv::Fast);

  let comdat = match module.comdat("props_comdat") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("comdat creation must succeed"),
  };
  expect_ok(comdat.set_selection_kind(ComdatSelectionKind::Largest));
  expect_ok(function.set_comdat(comdat));
  match function.comdat() {
    Result::Ok(Option::Some(attached)) => {
      assert(attached.is_same(comdat));
      assert(expect_value(attached.selection_kind()) == ComdatSelectionKind::Largest);
    }
    Result::Ok(Option::None) => panic("attached comdat must be reported"),
    Result::Err(_) => panic("comdat query must succeed"),
  }

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("internal"));
  assert(text.contains("protected"));
  assert(text.contains("dllexport"));
  assert(text.contains("unnamed_addr"));
  assert(text.contains("fastcc"));
  assert(text.contains("align 8"));
  assert(text.contains("section \".text.props\""));
  assert(text.contains("gc \"shadow-stack\""));
  assert(text.contains("comdat"));

  expect_ok(function.clear_comdat());
  match function.comdat() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("cleared comdat must be absent"),
    Result::Err(_) => panic("comdat query must succeed"),
  }
  expect_ok(function.clear_personality());
  expect_ok(function.set_section(""));
  expect_ok(function.set_gc_name(""));
  expect_ok(function.set_alignment(0u32));
  expect_ok(function.set_linkage(Linkage::External));
  expect_ok(function.set_visibility(Visibility::Default));
  expect_ok(function.set_dll_storage_class(DLLStorageClass::Default));
  expect_ok(function.set_unnamed_address(UnnamedAddr::NoUnnamedAddr));
  expect_ok(function.set_calling_convention(CallingConv::C));

  assert_eq!(expect_value(function.alignment()), 0u32);
  assert_eq!(expect_string(function.section()).as_str(), "");
  assert_eq!(expect_string(function.gc_name()).as_str(), "");
  assert(expect_value(function.linkage()) == Linkage::External);
  let cleared = expect_ir(&module);
  assert(!cleared.as_str().contains("fastcc"));
  assert(!cleared.as_str().contains("comdat"));
  assert(!cleared.as_str().contains("unnamed_addr"));
}

@test
func function_alignment_and_nul_errors_preserve_state() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "function-errors"));
  let void_type = expect_type(context.void_type());
  let no_params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(void_type, &no_params[..], false),
  );
  let function = expect_function(module.add_function("errors", function_type));

  expect_ok(function.set_alignment(16u32));
  assert_error(
    expect_error(function.set_alignment(3u32)),
    ErrorKind::InvalidArgument,
    "alignment must be a power of two or zero",
  );
  assert_eq!(expect_value(function.alignment()), 16u32);
  expect_ok(function.set_alignment(0u32));
  assert_eq!(expect_value(function.alignment()), 0u32);

  expect_ok(function.set_section(".rodata"));
  let nul_section = expect_error(function.set_section("bad\u{0}section"));
  let nul_section_kind = nul_section.kind();
  assert(nul_section_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(function.section()).as_str(), ".rodata");

  expect_ok(function.set_gc_name("mygc"));
  let nul_gc = expect_error(function.set_gc_name("bad\u{0}gc"));
  let nul_gc_kind = nul_gc.kind();
  assert(nul_gc_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(function.gc_name()).as_str(), "mygc");
}

@test
func function_personality_round_trip_and_wrong_module_errors() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "personality-owner"));
  let void_type = expect_type(context.void_type());
  let no_params: [Type; 0] = [];
  let void_fn_type = expect_type(
    context.function_type(void_type, &no_params[..], false),
  );
  let function = expect_function(module.add_function("protected", void_fn_type));
  let protected_entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut protected_builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok(protected_builder.position_at_end(protected_entry));
  match protected_builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  drop(protected_builder);

  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let ptr_type = expect_type(context.pointer_type());
  let pers_params: [Type; 5] = [i32_type, i32_type, i64_type, ptr_type, ptr_type];
  let pers_type = expect_type(
    context.function_type(i32_type, &pers_params[..], false),
  );
  let pers = expect_function(module.add_function("pers", pers_type));
  expect_ok(function.set_personality(pers.as_value()));
  match function.personality() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(pers.as_value())),
    Result::Ok(Option::None) => panic("personality must be reported"),
    Result::Err(_) => panic("personality query must succeed"),
  }
  let ir = expect_ir(&module);
  assert(ir.as_str().contains("personality"));
  assert(ir.as_str().contains("@pers"));

  let other_context = expect_context(Context::new());
  let other_module = expect_module(Module::new(&other_context, "personality-other"));
  let other_void = expect_type(other_context.void_type());
  let other_params: [Type; 0] = [];
  let other_type = expect_type(
    other_context.function_type(other_void, &other_params[..], false),
  );
  let foreign = expect_function(other_module.add_function("foreign", other_type));
  let declaration = expect_function(module.add_function("declaration", void_fn_type));
  assert_error(
    expect_error(declaration.set_personality(pers.as_value())),
    ErrorKind::InvalidArgument,
    "function declaration cannot have a personality",
  );
  assert_error(
    expect_error(function.set_personality(foreign.as_value())),
    ErrorKind::WrongOwner,
    "personality function belongs to a different LLVM module",
  );
  match function.personality() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(pers.as_value())),
    Result::Ok(Option::None) => panic("failed set must preserve personality"),
    Result::Err(_) => panic("personality query must succeed"),
  }

  let other_comdat = match other_module.comdat("foreign_comdat") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign comdat creation must succeed"),
  };
  let mut other_builder = match Builder::new(&other_module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign builder creation must succeed"),
  };
  let foreign_block = match foreign.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("foreign block creation must succeed"),
  };
  expect_ok(other_builder.position_at_end(foreign_block));
  match other_builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("foreign ret void must succeed"),
  }
  drop(other_builder);
  expect_ok(foreign.set_comdat(other_comdat));
  assert_error(
    expect_error(function.set_comdat(other_comdat)),
    ErrorKind::WrongOwner,
    "comdat belongs to a different LLVM module",
  );

  expect_ok(function.clear_personality());
  match function.personality() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("cleared personality must be absent"),
    Result::Err(_) => panic("personality query must succeed"),
  }
}
