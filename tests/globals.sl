// Integration tests for globals, aliases, IFuncs, comdats, initializers,
// properties, deletion rules, stale handles, and printed IR.

use sllvm::Builder;
use sllvm::ComdatSelectionKind;
use sllvm::Context;
use sllvm::DLLStorageClass;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::GlobalAlias;
use sllvm::GlobalIFunc;
use sllvm::GlobalVariable;
use sllvm::Linkage;
use sllvm::Module;
use sllvm::ThreadLocalMode;
use sllvm::Type;
use sllvm::UnnamedAddr;
use sllvm::ValueKind;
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

func expect_global<'m, 'ctx>(
  result: Result<GlobalVariable<'m, 'ctx>, Error>,
) -> GlobalVariable<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  }
}

func expect_alias<'m, 'ctx>(
  result: Result<GlobalAlias<'m, 'ctx>, Error>,
) -> GlobalAlias<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("alias creation must succeed"),
  }
}

func expect_ifunc<'m, 'ctx>(
  result: Result<GlobalIFunc<'m, 'ctx>, Error>,
) -> GlobalIFunc<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("ifunc creation must succeed"),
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
    Result::Err(error) => {
      match error.message() {
        Option::Some(message) => panic(message),
        Option::None => panic("operation must succeed"),
      }
    }
  }
}

func expect_ok_label(result: Result<(), Error>, label: *str) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic(label),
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

func print_module(module: *Module) -> String {
  match module.print_to_string() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module printing must succeed"),
  }
}

@test
func global_variables_round_trip_properties_and_errors() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "globals-basic"));
  let i32_type = expect_type(context.int32_type());
  let i64_type = expect_type(context.int64_type());
  let void_type = expect_type(context.void_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(void_type, &params[..], false),
  );

  let global = expect_global(module.add_global("g", i32_type));
  assert_eq!(expect_string(global.name()).as_str(), "g");
  let global_type = expect_type(global.value_type());
  assert_eq!(expect_string(global_type.print_to_string()).as_str(), "i32");
  assert_eq!(expect_value(global.address_space()), 0u32);
  assert(expect_value(global.is_declaration()));
  assert(!expect_value(global.is_constant()));
  assert(!expect_value(global.is_thread_local()));
  assert(expect_value(global.thread_local_mode()) == ThreadLocalMode::NotThreadLocal);
  assert(!expect_value(global.is_externally_initialized()));
  match global.initializer() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("new global must have no initializer"),
    Result::Err(_) => panic("initializer query must succeed"),
  }

  let forty_two = expect_value(context.const_int(i32_type, 42u64, false));
  let initializer = expect_value(module.value_of_constant(forty_two));
  expect_ok(global.set_initializer(initializer));
  assert(!expect_value(global.is_declaration()));
  match global.initializer() {
    Result::Ok(Option::Some(value)) => {
      assert(expect_value(value.kind()) == ValueKind::ConstantInt);
      assert(expect_value(value.print_to_string()).as_str().contains("42"));
    }
    Result::Ok(Option::None) => panic("initializer must be reported"),
    Result::Err(_) => panic("initializer query must succeed"),
  }

  expect_ok(global.set_constant(true));
  expect_ok(global.set_linkage(Linkage::Internal));
  expect_ok(global.set_visibility(Visibility::Hidden));
  expect_ok(global.set_unnamed_address(UnnamedAddr::GlobalUnnamedAddr));
  expect_ok(global.set_alignment(16u32));
  expect_ok(global.set_section(".data.g"));
  expect_ok(global.set_thread_local_mode(ThreadLocalMode::GeneralDynamic));
  expect_ok(global.set_externally_initialized(true));

  assert(expect_value(global.is_constant()));
  assert(expect_value(global.linkage()) == Linkage::Internal);
  assert(expect_value(global.visibility()) == Visibility::Hidden);
  assert(expect_value(global.unnamed_address()) == UnnamedAddr::GlobalUnnamedAddr);
  assert_eq!(expect_value(global.alignment()), 16u32);
  assert_eq!(expect_string(global.section()).as_str(), ".data.g");
  assert(expect_value(global.is_thread_local()));
  assert(expect_value(global.thread_local_mode()) == ThreadLocalMode::GeneralDynamic);
  assert(expect_value(global.is_externally_initialized()));

  let comdat = match module.comdat("g_comdat") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("comdat creation must succeed"),
  };
  expect_ok(comdat.set_selection_kind(ComdatSelectionKind::SameSize));
  expect_ok(global.set_comdat(comdat));
  match global.comdat() {
    Result::Ok(Option::Some(attached)) => assert(attached.is_same(comdat)),
    Result::Ok(Option::None) => panic("attached comdat must be reported"),
    Result::Err(_) => panic("comdat query must succeed"),
  }

  let ir = expect_ir(&module);
  let text = ir.as_str();
  assert(text.contains("@g = "));
  assert(text.contains("internal"));
  assert(text.contains("hidden"));
  assert(text.contains("thread_local"));
  assert(text.contains("externally_initialized"));
  assert(text.contains("unnamed_addr"));
  assert(text.contains("constant i32 42"));
  assert(text.contains("align 16"));
  assert(text.contains("section \".data.g\""));
  assert(text.contains("comdat"));

  let wrong_initializer = expect_value(context.const_int(i64_type, 1u64, false));
  let wrong_value = expect_value(module.value_of_constant(wrong_initializer));
  assert_error(
    expect_error(global.set_initializer(wrong_value)),
    ErrorKind::InvalidArgument,
    "initializer type does not match global variable type",
  );
  match global.initializer() {
    Result::Ok(Option::Some(value)) => {
      assert(expect_value(value.print_to_string()).as_str().contains("42"));
    }
    Result::Ok(Option::None) => panic("failed set must preserve initializer"),
    Result::Err(_) => panic("initializer query must succeed"),
  }

  let other_module = expect_module(Module::new(&context, "globals-other"));
  let other_global = expect_global(other_module.add_global("other_g", i32_type));
  assert_error(
    expect_error(global.set_initializer(expect_value(other_global.to_value()))),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );

  let identity_params: [Type; 1] = [i32_type];
  let identity_fn_type = expect_type(
    context.function_type(i32_type, &identity_params[..], false),
  );
  let identity = expect_function(module.add_function("identity", identity_fn_type));
  let parameter = match identity.param(0usize) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("parameter lookup must succeed"),
  };
  assert_error(
    expect_error(global.set_initializer(expect_value(parameter.to_value()))),
    ErrorKind::InvalidArgument,
    "initializer must be a constant",
  );

  assert_error(
    expect_error(module.add_global("bad\u{0}name", i32_type)),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
  let nul_name = expect_error(global.set_name("bad\u{0}name"));
  let nul_name_kind = nul_name.kind();
  assert(nul_name_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(global.name()).as_str(), "g");
  let nul_section = expect_error(global.set_section("bad\u{0}section"));
  let nul_section_kind = nul_section.kind();
  assert(nul_section_kind == ErrorKind::NulInString);
  assert_eq!(expect_string(global.section()).as_str(), ".data.g");

  assert_error(
    expect_error(module.add_global("void_global", void_type)),
    ErrorKind::InvalidArgument,
    "type is not a valid global variable type",
  );
  assert_error(
    expect_error(module.add_global("fn_global", function_type)),
    ErrorKind::InvalidArgument,
    "type is not a valid global variable type",
  );
  let foreign_context = expect_context(Context::new());
  let foreign_i32 = expect_type(foreign_context.int32_type());
  assert_error(
    expect_error(module.add_global("foreign_global", foreign_i32)),
    ErrorKind::WrongOwner,
    "type belongs to a different LLVM context",
  );

  let spaced = expect_global(module.add_global_in_address_space("spaced", i32_type, 5u32));
  assert_eq!(expect_value(spaced.address_space()), 5u32);
  assert(expect_ir(&module).as_str().contains("addrspace(5)"));

  assert_eq!(module.global_count(), 2usize);
  match module.global_at(0usize) {
    Option::Some(value) => assert(value.is_same(global)),
    Option::None => panic("global_at(0) must find the first global"),
  }
  match module.global_at(1usize) {
    Option::Some(value) => assert(value.is_same(spaced)),
    Option::None => panic("global_at(1) must find the second global"),
  }
  match module.global_at(2usize) {
    Option::None => {}
    Option::Some(_) => panic("out-of-range global_at must be absent"),
  }
  match module.named_global("g") {
    Result::Ok(Option::Some(value)) => assert(value.is_same(global)),
    Result::Ok(Option::None) => panic("named_global must find g"),
    Result::Err(_) => panic("named_global must succeed"),
  }
  match module.named_global("missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing global must be absent"),
    Result::Err(_) => panic("named_global must succeed"),
  }

  expect_ok(global.clear_comdat());
  match global.comdat() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("cleared comdat must be absent"),
    Result::Err(_) => panic("comdat query must succeed"),
  }
  expect_ok(global.clear_initializer());
  assert(expect_value(global.is_declaration()));
  match global.initializer() {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("cleared initializer must be absent"),
    Result::Err(_) => panic("initializer query must succeed"),
  }

  let stale = expect_value(global.to_value());
  expect_ok(global.delete());
  assert_error(
    expect_error(global.name()),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  assert_error(
    expect_error(stale.kind()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error(global.delete()),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  assert_eq!(module.global_count(), 1usize);
  match module.named_global("g") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("deleted global must be absent"),
    Result::Err(_) => panic("named_global must succeed"),
  }
  match module.global_at(0usize) {
    Option::Some(value) => assert(expect_string(value.name()).as_str() == "spaced"),
    Option::None => panic("remaining global must be reachable"),
  }
  assert(expect_ir(&module).as_str().contains("@spaced"));
}

@test
func aliases_targets_uses_and_stale_handles() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "aliases-basic"));
  let i32_type = expect_type(context.int32_type());
  let void_type = expect_type(context.void_type());
  let pointer_type = expect_type(context.pointer_type());

  let seven = expect_value(context.const_int(i32_type, 7u64, false));
  let eight = expect_value(context.const_int(i32_type, 8u64, false));
  let target = expect_global(module.add_global("target", i32_type));
  expect_ok_label(target.set_initializer(expect_value(module.value_of_constant(seven))), "target init");
  let target2 = expect_global(module.add_global("target2", i32_type));
  expect_ok_label(target2.set_initializer(expect_value(module.value_of_constant(eight))), "target2 init");

  let holder = expect_global(module.add_global("holder", pointer_type));
  expect_ok_label(holder.set_initializer(expect_value(target.to_value())), "holder init");
  assert_error(
    expect_error(target.delete()),
    ErrorKind::InvalidArgument,
    "global variable is still used",
  );
  assert_eq!(expect_string(target.name()).as_str(), "target");

  let alias = expect_alias(module.add_alias("a", i32_type, expect_value(target.to_value())));
  assert_eq!(expect_string(alias.name()).as_str(), "a");
  let alias_type = expect_type(alias.value_type());
  assert_eq!(expect_string(alias_type.print_to_string()).as_str(), "i32");
  assert_eq!(expect_value(alias.address_space()), 0u32);
  match alias.aliasee() {
    Result::Ok(Option::Some(value)) => {
      assert(expect_value(value.kind()) == ValueKind::GlobalVariable);
      assert(value.is_same(expect_value(target.to_value())));
    }
    Result::Ok(Option::None) => panic("alias must expose its aliasee"),
    Result::Err(_) => panic("aliasee query must succeed"),
  }

  expect_ok_label(alias.set_linkage(Linkage::WeakAny), "alias linkage");
  expect_ok_label(alias.set_visibility(Visibility::Protected), "alias visibility");
  expect_ok_label(alias.set_unnamed_address(UnnamedAddr::LocalUnnamedAddr), "alias unnamed");
  expect_ok_label(alias.set_dll_storage_class(DLLStorageClass::Default), "alias dll");
  assert(expect_value(alias.linkage()) == Linkage::WeakAny);
  assert(expect_value(alias.visibility()) == Visibility::Protected);
  assert(expect_value(alias.unnamed_address()) == UnnamedAddr::LocalUnnamedAddr);
  assert(expect_value(alias.dll_storage_class()) == DLLStorageClass::Default);

  let first_ir = expect_ir(&module);
  let first_text = first_ir.as_str();
  assert(first_text.contains("@holder = global ptr @target"));
  assert(first_text.contains("@a = weak protected local_unnamed_addr alias i32, ptr @target"));

  expect_ok_label(alias.set_aliasee(expect_value(target2.to_value())), "alias set aliasee");
  match alias.aliasee() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(expect_value(target2.to_value()))),
    Result::Ok(Option::None) => panic("updated alias must expose its aliasee"),
    Result::Err(_) => panic("aliasee query must succeed"),
  }
  let second_text = expect_ir(&module);
  assert(second_text.as_str().contains("@a = weak protected local_unnamed_addr alias i32, ptr @target2"));
  assert_error(
    expect_error(target2.delete()),
    ErrorKind::InvalidArgument,
    "global variable is still used",
  );

  let one = expect_value(context.const_int(i32_type, 1u64, false));
  let int_value = expect_value(module.value_of_constant(one));
  assert_error(
    expect_error(alias.set_aliasee(int_value)),
    ErrorKind::InvalidArgument,
    "alias target must be a pointer",
  );
  let target5 = expect_global(module.add_global_in_address_space("target5", i32_type, 5u32));
  expect_ok_label(target5.set_initializer(expect_value(module.value_of_constant(one))), "target5 init");
  assert_error(
    expect_error(alias.set_aliasee(expect_value(target5.to_value()))),
    ErrorKind::InvalidArgument,
    "alias target must be a pointer in the alias address space",
  );
  match alias.aliasee() {
    Result::Ok(Option::Some(value)) => assert(value.is_same(expect_value(target2.to_value()))),
    Result::Ok(Option::None) => panic("failed set must preserve aliasee"),
    Result::Err(_) => panic("aliasee query must succeed"),
  }

  let alias5 = expect_alias(
    module.add_alias_in_address_space("a5", i32_type, 5u32, expect_value(target5.to_value())),
  );
  assert_eq!(expect_value(alias5.address_space()), 5u32);
  let spaced_ir = expect_ir(&module);
  assert(spaced_ir.as_str().contains("addrspace(5)"));

  assert_error(
    expect_error(module.add_alias("bad_alias", void_type, expect_value(target.to_value()))),
    ErrorKind::InvalidArgument,
    "type is not a valid global alias type",
  );
  assert_error(
    expect_error(module.add_alias("bad_target", i32_type, int_value)),
    ErrorKind::InvalidArgument,
    "alias target must be a pointer",
  );
  assert_error(
    expect_error(module.add_alias("bad\u{0}alias", i32_type, expect_value(target.to_value()))),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );

  let void_params: [Type; 0] = [];
  let void_fn_type = expect_type(
    context.function_type(void_type, &void_params[..], false),
  );
  let function = expect_function(module.add_function("callee", void_fn_type));
  let callee_entry = match function.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  };
  let mut callee_builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("builder creation must succeed"),
  };
  expect_ok_label(callee_builder.position_at_end(callee_entry), "callee position");
  match callee_builder.build_ret_void() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("ret void must succeed"),
  }
  drop(callee_builder);
  let function_alias = expect_alias(
    module.add_alias("callee_alias", void_fn_type, expect_value(function.to_value())),
  );
  let fn_alias_type = expect_type(function_alias.value_type());
  assert_eq!(expect_string(fn_alias_type.print_to_string()).as_str(), "void ()");
  let fn_ir = expect_ir(&module);
  assert(fn_ir.as_str().contains("@callee_alias = alias void (), ptr @callee"));

  assert_eq!(module.alias_count(), 3usize);
  match module.alias_at(1usize) {
    Option::Some(value) => assert(value.is_same(alias5)),
    Option::None => panic("alias_at(1) must find a5"),
  }
  match module.alias_at(3usize) {
    Option::None => {}
    Option::Some(_) => panic("out-of-range alias_at must be absent"),
  }
  match module.named_alias("a") {
    Result::Ok(Option::Some(value)) => assert(value.is_same(alias)),
    Result::Ok(Option::None) => panic("named_alias must find a"),
    Result::Err(_) => panic("named_alias must succeed"),
  }
  match module.named_alias("missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing alias must be absent"),
    Result::Err(_) => panic("named_alias must succeed"),
  }

  let target_value = expect_value(target.to_value());
  expect_ok_label(holder.clear_initializer(), "holder clear");
  expect_ok_label(target.delete(), "target delete");
  assert_error(
    expect_error(alias.name()),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  assert_error(
    expect_error(alias.aliasee()),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  assert_error(
    expect_error(target_value.kind()),
    ErrorKind::InvalidArgument,
    "value is no longer valid",
  );
  assert_error(
    expect_error(alias5.name()),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  match module.named_alias("a5") {
    Result::Ok(Option::Some(value)) => {
      assert_eq!(expect_string(value.name()).as_str(), "a5")
    }
    Result::Ok(Option::None) => panic("remaining a5 must be found"),
    Result::Err(_) => panic("named_alias must succeed"),
  }
  let refreshed_alias = match module.named_alias("a") {
    Result::Ok(Option::Some(value)) => value,
    Result::Ok(Option::None) => panic("remaining alias must be found"),
    Result::Err(_) => panic("named_alias must succeed"),
  };
  assert_eq!(expect_string(refreshed_alias.name()).as_str(), "a");
  match refreshed_alias.aliasee() {
    Result::Ok(Option::Some(value)) => {
      assert(expect_value(value.kind()) == ValueKind::GlobalVariable);
      assert_eq!(expect_string(value.name()).as_str(), "target2");
    }
    Result::Ok(Option::None) => panic("refreshed alias must expose aliasee"),
    Result::Err(_) => panic("aliasee query must succeed"),
  }
  assert(expect_ir(&module).as_str().contains("@a = weak protected"));
}

@test
func ifuncs_and_comdats_cover_creation_lookup_resolvers_and_deletion() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "ifuncs-basic"));
  let i32_type = expect_type(context.int32_type());
  let void_type = expect_type(context.void_type());
  let pointer_type = expect_type(context.pointer_type());
  let pointer5_type = expect_type(context.pointer_type_with_address_space(5u32));
  let no_params: [Type; 0] = [];

  let ifunc_type = expect_type(
    context.function_type(i32_type, &no_params[..], false),
  );
  let resolver_type = expect_type(
    context.function_type(pointer_type, &no_params[..], false),
  );
  let resolver = expect_function(module.add_function("resolver", resolver_type));
  let resolver2 = expect_function(module.add_function("resolver2", resolver_type));
  let bad_resolver_type = expect_type(
    context.function_type(i32_type, &no_params[..], false),
  );
  let bad_resolver = expect_function(module.add_function("bad_resolver", bad_resolver_type));
  let resolver5_type = expect_type(
    context.function_type(pointer5_type, &no_params[..], false),
  );
  let resolver5 = expect_function(module.add_function("resolver5", resolver5_type));

  let ifunc = expect_ifunc(module.add_ifunc("ifn", ifunc_type, resolver.as_value()));
  assert_eq!(expect_string(ifunc.name()).as_str(), "ifn");
  let value_type = expect_type(ifunc.value_type());
  assert_eq!(expect_string(value_type.print_to_string()).as_str(), "i32 ()");
  assert_eq!(expect_value(ifunc.address_space()), 0u32);
  assert(!expect_value(ifunc.is_declaration()));
  match ifunc.resolver() {
    Result::Ok(value) => assert(value.is_same(resolver.as_value())),
    Result::Err(_) => panic("resolver query must succeed"),
  }
  expect_ok(ifunc.set_resolver(resolver2.as_value()));
  match ifunc.resolver() {
    Result::Ok(value) => assert(value.is_same(resolver2.as_value())),
    Result::Err(_) => panic("resolver query must succeed"),
  }
  expect_ok(ifunc.set_linkage(Linkage::WeakAny));
  expect_ok(ifunc.set_visibility(Visibility::Protected));
  expect_ok(ifunc.set_unnamed_address(UnnamedAddr::GlobalUnnamedAddr));
  assert(expect_value(ifunc.linkage()) == Linkage::WeakAny);
  assert(expect_value(ifunc.visibility()) == Visibility::Protected);
  assert(expect_value(ifunc.unnamed_address()) == UnnamedAddr::GlobalUnnamedAddr);

  let ir = print_module(&module);
  let text = ir.as_str();
  assert(text.contains("@ifn = weak protected ifunc i32 (), ptr @resolver2"));

  assert_error(
    expect_error(module.add_ifunc("bad", ifunc_type, bad_resolver.as_value())),
    ErrorKind::InvalidArgument,
    "ifunc resolver must return a pointer",
  );
  assert_error(
    expect_error(module.add_ifunc("spaced_bad", ifunc_type, resolver5.as_value())),
    ErrorKind::InvalidArgument,
    "ifunc resolver return type address space does not match the ifunc",
  );
  assert_error(
    expect_error(module.add_ifunc("void_ifunc", void_type, resolver.as_value())),
    ErrorKind::InvalidArgument,
    "type is not a valid global alias type",
  );
  assert_error(
    expect_error(module.add_ifunc("bad\u{0}ifunc", ifunc_type, resolver.as_value())),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );

  let ifunc5 = expect_ifunc(
    module.add_ifunc_in_address_space("ifn5", ifunc_type, 5u32, resolver5.as_value()),
  );
  assert_eq!(expect_value(ifunc5.address_space()), 5u32);
  match ifunc5.resolver() {
    Result::Ok(value) => assert(value.is_same(resolver5.as_value())),
    Result::Err(_) => panic("resolver query must succeed"),
  }
  assert(print_module(&module).as_str().contains("ifn5"));

  let other_module = expect_module(Module::new(&context, "ifuncs-other"));
  let other_resolver_type = expect_type(
    context.function_type(pointer_type, &no_params[..], false),
  );
  let other_resolver = expect_function(
    other_module.add_function("other_resolver", other_resolver_type),
  );
  assert_error(
    expect_error(ifunc.set_resolver(other_resolver.as_value())),
    ErrorKind::WrongOwner,
    "resolver belongs to a different LLVM module",
  );
  assert_error(
    expect_error(module.add_ifunc("foreign_resolver", ifunc_type, other_resolver.as_value())),
    ErrorKind::WrongOwner,
    "value belongs to a different LLVM module",
  );

  let holder = expect_global(module.add_global("ifn_holder", pointer_type));
  expect_ok(holder.set_initializer(expect_value(ifunc.to_value())));
  assert_error(
    expect_error(ifunc.delete()),
    ErrorKind::InvalidArgument,
    "global ifunc is still used",
  );
  assert_eq!(expect_string(ifunc.name()).as_str(), "ifn");
  expect_ok(holder.clear_initializer());
  expect_ok(ifunc.delete());
  assert_error(
    expect_error(ifunc.name()),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  assert_error(
    expect_error(ifunc.delete()),
    ErrorKind::InvalidArgument,
    "global value is no longer valid",
  );
  match module.named_ifunc("ifn") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("deleted ifunc must be absent"),
    Result::Err(_) => panic("named_ifunc must succeed"),
  }
  match module.named_ifunc("ifn5") {
    Result::Ok(Option::Some(value)) => expect_ok(value.delete()),
    Result::Ok(Option::None) => panic("ifn5 must be found"),
    Result::Err(_) => panic("named_ifunc must succeed"),
  }

  let other_ifunc = expect_ifunc(
    module.add_ifunc("ifn_other", ifunc_type, resolver.as_value()),
  );
  assert_eq!(module.ifunc_count(), 1usize);
  match module.ifunc_at(0usize) {
    Option::Some(value) => assert(value.is_same(other_ifunc)),
    Option::None => panic("ifunc_at(0) must find the remaining ifunc"),
  }
  match module.ifunc_at(1usize) {
    Option::None => {}
    Option::Some(_) => panic("out-of-range ifunc_at must be absent"),
  }
  match module.named_ifunc("missing") {
    Result::Ok(Option::None) => {}
    Result::Ok(Option::Some(_)) => panic("missing ifunc must be absent"),
    Result::Err(_) => panic("named_ifunc must succeed"),
  }

  let comdat_first = match module.comdat("group") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("comdat creation must succeed"),
  };
  let comdat_second = match module.comdat("group") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("comdat lookup must succeed"),
  };
  let comdat_other = match module.comdat("other_group") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("comdat creation must succeed"),
  };
  assert(comdat_first.is_same(comdat_second));
  assert(!comdat_first.is_same(comdat_other));
  assert(expect_value(comdat_first.selection_kind()) == ComdatSelectionKind::Any);
  expect_ok(comdat_first.set_selection_kind(ComdatSelectionKind::ExactMatch));
  assert(expect_value(comdat_first.selection_kind()) == ComdatSelectionKind::ExactMatch);
  assert(expect_value(comdat_second.selection_kind()) == ComdatSelectionKind::ExactMatch);
  assert_error(
    expect_error(module.comdat("bad\u{0}comdat")),
    ErrorKind::NulInString,
    "interior zero byte at position 3",
  );
}
