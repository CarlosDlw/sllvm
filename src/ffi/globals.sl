//! Internal LLVM global variable, alias, and IFunc creation and lookup wrappers.
//!
//! Every wrapper validates handles, context ownership, type categories, and
//! LLVM preconditions before calling LLVM. Module epochs and public handle
//! validity are enforced by the public layer.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Reports whether `ty` is a valid global-variable value type.
func valid_global_variable_type(ty: LLVMTypeRef) -> bool {
  let kind = type_kind(ty);
  // LLVM rejects void, function, label, metadata, token, and x86_amx here.
  kind != 0u32 && kind != 7u32 && kind != 9u32 && kind != 14u32
    && kind != 16u32 && kind != 19u32
}

/// Reports whether `ty` is a valid alias or IFunc value type.
func valid_alias_type(ty: LLVMTypeRef) -> bool {
  let kind = type_kind(ty);
  // Function types are valid for aliases and IFuncs; void and marker types are not.
  kind != 0u32 && kind != 7u32 && kind != 14u32 && kind != 16u32
    && kind != 19u32
}

/// Validates a global value type against `module` and the allowed category.
func validate_global_type(
  module: LLVMModuleRef,
  value_type: LLVMTypeRef,
  allow_function_type: bool,
) -> Result<LLVMContextRef, Error> {
  if module.is_null() || value_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let context = match raw_module_context(module) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_type_context(value_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if allow_function_type {
    if !valid_alias_type(value_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "type is not a valid global alias type",
      ));
    }
  } else if !valid_global_variable_type(value_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a valid global variable type",
    ));
  }
  Result::Ok(context)
}

/// Validates an alias or IFunc target against `module`.
func validate_alias_target(
  target: LLVMValueRef,
  module: LLVMModuleRef,
  context: LLVMContextRef,
  address_space: u32,
) -> Result<(), Error> {
  if target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_module_operand(target, module) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !raw_value_is_constant(target) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "alias target must be a constant",
    ));
  }
  let target_type = match raw_value_type(target) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_pointer(target_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "alias target must be a pointer",
    ));
  }
  let target_space = match raw_pointer_address_space(target_type) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if target_space != address_space {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "alias target must be a pointer in the alias address space",
    ));
  }
  let _ = context;
  Result::Ok(())
}

/// Validates a resolver function for an IFunc in `module`.
func validate_ifunc_resolver(
  resolver: LLVMValueRef,
  module: LLVMModuleRef,
  address_space: u32,
) -> Result<(), Error> {
  if resolver.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(resolver) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 5u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ifunc resolver must be a function",
    ));
  }
  match require_module_operand(resolver, module) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let return_type = match raw_function_return_type(resolver) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_pointer(return_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ifunc resolver must return a pointer",
    ));
  }
  let return_space = match raw_pointer_address_space(return_type) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if return_space != address_space {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ifunc resolver return type address space does not match the ifunc",
    ));
  }
  Result::Ok(())
}

/// Creates a global variable named `name` in `module`.
internal func raw_add_global(
  module: LLVMModuleRef,
  value_type: LLVMTypeRef,
  name: *str,
  address_space: u32,
) -> Result<LLVMValueRef, Error> {
  match validate_global_type(module, value_type, false) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module and value type are live and in the same context; the name
  // buffer stays alive for the call.
  let global = unsafe {
    LLVMAddGlobalInAddressSpace(
      module,
      value_type,
      c_name.as_c_char_ptr(),
      address_space as c_uint,
    )
  };
  if global.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(global)
}

/// Looks up a global variable by exact name in `module`.
internal func raw_named_global(
  module: LLVMModuleRef,
  name: *str,
) -> Result<Option<LLVMValueRef>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the name is NUL-terminated for the lookup.
  let global = unsafe { LLVMGetNamedGlobal(module, c_name.as_c_char_ptr()) };
  if global.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(global))
}

/// Counts the global variables in `module`.
internal func raw_global_count(module: LLVMModuleRef) -> usize {
  if module.is_null() {
    return 0usize;
  }
  let mut count = 0usize;
  // The module and yielded handles are live during iteration.
  let mut current = unsafe { LLVMGetFirstGlobal(module) };
  while !current.is_null() {
    count += 1usize;
    current = unsafe { LLVMGetNextGlobal(current) };
  }
  count
}

/// Returns the global variable at `index`, or null when out of range.
internal func raw_global_at(
  module: LLVMModuleRef,
  index: usize,
) -> LLVMValueRef {
  if module.is_null() {
    return 0usize as LLVMValueRef;
  }
  let mut current = unsafe { LLVMGetFirstGlobal(module) };
  let mut position = 0usize;
  // The module and yielded handles are live during iteration.
  while !current.is_null() {
    if position == index {
      return current;
    }
    position += 1usize;
    current = unsafe { LLVMGetNextGlobal(current) };
  }
  0usize as LLVMValueRef
}

/// Looks up or creates a comdat in `module`.
internal func raw_module_comdat(
  module: LLVMModuleRef,
  name: *str,
) -> Result<LLVMComdatRef, Error> {
  raw_get_or_insert_comdat(module, name)
}

/// Returns the value type of a global variable, alias, IFunc, or function.
internal func raw_global_value_type(
  value: LLVMValueRef,
) -> Result<LLVMTypeRef, Error> {
  match require_global_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; LLVM returns its value type.
  let ty = unsafe { LLVMGlobalGetValueType(value) };
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(ty)
}

/// Reports whether a global variable, alias, or IFunc is a declaration.
internal func raw_global_is_declaration(
  value: LLVMValueRef,
) -> Result<bool, Error> {
  match require_global_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; any non-zero status means declaration.
  let flag = unsafe { LLVMIsDeclaration(value) };
  Result::Ok(flag != 0)
}

/// Returns the initializer of `global`, or `Option::None`.
internal func raw_get_initializer(
  global: LLVMValueRef,
) -> Result<Option<LLVMValueRef>, Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global variable is live; LLVM returns null when it has no initializer.
  let initializer = unsafe { LLVMGetInitializer(global) };
  if initializer.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(initializer))
}

/// Sets the initializer of `global`.
internal func raw_set_initializer(
  global: LLVMValueRef,
  initializer: LLVMValueRef,
) -> Result<(), Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if initializer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_value_context(initializer, raw_value_context(global)?) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(initializer) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind == 5u32 || kind == 6u32 || kind == 7u32 || kind == 8u32 {
    let parent = unsafe { LLVMGetGlobalParent(initializer) };
    let global_parent = unsafe { LLVMGetGlobalParent(global) };
    if parent as usize != global_parent as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "initializer belongs to a different LLVM module",
      ));
    }
  }
  if !raw_value_is_constant(initializer) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "initializer must be a constant",
    ));
  }
  // Both values are live and belong to the same module context.
  unsafe { LLVMSetInitializer(global, initializer); }
  Result::Ok(())
}

/// Clears the initializer of `global`.
internal func raw_clear_initializer(global: LLVMValueRef) -> Result<(), Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Passing null clears the initializer in LLVM's C API.
  unsafe { LLVMSetInitializer(global, 0usize as LLVMValueRef); }
  Result::Ok(())
}

/// Reports whether `global` is a constant global variable.
internal func raw_is_global_constant(
  global: LLVMValueRef,
) -> Result<bool, Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global variable is live; any non-zero status means constant.
  let flag = unsafe { LLVMIsGlobalConstant(global) };
  Result::Ok(flag != 0)
}

/// Sets whether `global` is a constant global variable.
internal func raw_set_global_constant(
  global: LLVMValueRef,
  is_constant: bool,
) -> Result<(), Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let flag: LLVMBool = if is_constant { 1 } else { 0 };
  // The global variable is live; LLVM updates its constant flag.
  unsafe { LLVMSetGlobalConstant(global, flag); }
  Result::Ok(())
}

/// Reports whether `global` is thread-local.
internal func raw_is_thread_local(global: LLVMValueRef) -> Result<bool, Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global variable is live; any non-zero status means thread-local.
  let flag = unsafe { LLVMIsThreadLocal(global) };
  Result::Ok(flag != 0)
}

/// Returns the thread-local mode code of `global`.
internal func raw_get_thread_local_mode(
  global: LLVMValueRef,
) -> Result<u32, Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global variable is live; LLVM returns its thread-local mode enum.
  Result::Ok(unsafe { LLVMGetThreadLocalMode(global) as u32 })
}

/// Sets the thread-local mode code of `global`.
internal func raw_set_thread_local_mode(
  global: LLVMValueRef,
  code: u32,
) -> Result<(), Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global variable is live and the public enum validated the code.
  unsafe { LLVMSetThreadLocalMode(global, code as LLVMThreadLocalMode); }
  Result::Ok(())
}

/// Reports whether `global` is externally initialized.
internal func raw_is_externally_initialized(
  global: LLVMValueRef,
) -> Result<bool, Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global variable is live; any non-zero status means externally initialized.
  let flag = unsafe { LLVMIsExternallyInitialized(global) };
  Result::Ok(flag != 0)
}

/// Sets whether `global` is externally initialized.
internal func raw_set_externally_initialized(
  global: LLVMValueRef,
  is_externally_initialized: bool,
) -> Result<(), Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let flag: LLVMBool = if is_externally_initialized { 1 } else { 0 };
  // The global variable is live; LLVM updates its flag.
  unsafe { LLVMSetExternallyInitialized(global, flag); }
  Result::Ok(())
}

/// Deletes an unused global variable.
internal func raw_delete_global(global: LLVMValueRef) -> Result<(), Error> {
  match require_global_variable(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if raw_value_has_uses(global)? {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "global variable is still used",
    ));
  }
  // The global variable is live and has no uses; LLVM deletes it once.
  unsafe { LLVMDeleteGlobal(global); }
  Result::Ok(())
}

/// Creates a global alias named `name` in `module`.
internal func raw_add_alias(
  module: LLVMModuleRef,
  value_type: LLVMTypeRef,
  address_space: u32,
  aliasee: LLVMValueRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  let context = match validate_global_type(module, value_type, true) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_alias_target(aliasee, module, context, address_space) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module, type, and target are live and compatible; the name buffer
  // stays alive for the call.
  let alias = unsafe {
    LLVMAddAlias2(
      module,
      value_type,
      address_space as c_uint,
      aliasee,
      c_name.as_c_char_ptr(),
    )
  };
  if alias.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(alias)
}

/// Looks up a global alias by exact name in `module`.
internal func raw_named_alias(
  module: LLVMModuleRef,
  name: *str,
) -> Result<Option<LLVMValueRef>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the name buffer stays alive for the call.
  let alias = unsafe {
    LLVMGetNamedGlobalAlias(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if alias.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(alias))
}

/// Counts the global aliases in `module`.
internal func raw_alias_count(module: LLVMModuleRef) -> usize {
  if module.is_null() {
    return 0usize;
  }
  let mut count = 0usize;
  // The module and yielded handles are live during iteration.
  let mut current = unsafe { LLVMGetFirstGlobalAlias(module) };
  while !current.is_null() {
    count += 1usize;
    current = unsafe { LLVMGetNextGlobalAlias(current) };
  }
  count
}

/// Returns the global alias at `index`, or null when out of range.
internal func raw_alias_at(module: LLVMModuleRef, index: usize) -> LLVMValueRef {
  if module.is_null() {
    return 0usize as LLVMValueRef;
  }
  let mut current = unsafe { LLVMGetFirstGlobalAlias(module) };
  let mut position = 0usize;
  // The module and yielded handles are live during iteration.
  while !current.is_null() {
    if position == index {
      return current;
    }
    position += 1usize;
    current = unsafe { LLVMGetNextGlobalAlias(current) };
  }
  0usize as LLVMValueRef
}

/// Requires a live global-alias handle.
internal func require_global_alias(alias: LLVMValueRef) -> Result<(), Error> {
  if alias.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(alias) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 6u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a global alias",
    ));
  }
  Result::Ok(())
}

/// Returns the target of `alias`, or `Option::None`.
internal func raw_alias_aliasee(
  alias: LLVMValueRef,
) -> Result<Option<LLVMValueRef>, Error> {
  match require_global_alias(alias) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The alias is live; LLVM returns its aliasee or null.
  let target = unsafe { LLVMAliasGetAliasee(alias) };
  if target.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(target))
}

/// Replaces the target of `alias`.
internal func raw_set_alias_aliasee(
  alias: LLVMValueRef,
  aliasee: LLVMValueRef,
) -> Result<(), Error> {
  match require_global_alias(alias) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if aliasee.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let module = unsafe { LLVMGetGlobalParent(alias) };
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let context = match raw_module_context(module) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let alias_type = match raw_value_type(alias) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_pointer(alias_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "alias value is not a pointer",
    ));
  }
  let address_space = match raw_pointer_address_space(alias_type) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_alias_target(aliasee, module, context, address_space) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Both values are live and compatible; LLVM updates the target once.
  unsafe { LLVMAliasSetAliasee(alias, aliasee); }
  Result::Ok(())
}

/// Creates a global IFunc named `name` in `module`.
internal func raw_add_ifunc(
  module: LLVMModuleRef,
  name: *str,
  value_type: LLVMTypeRef,
  address_space: u32,
  resolver: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  match validate_global_type(module, value_type, true) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match validate_ifunc_resolver(resolver, module, address_space) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module, type, and resolver are live and compatible; the name buffer
  // stays alive for the call.
  let ifunc = unsafe {
    LLVMAddGlobalIFunc(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      value_type,
      address_space as c_uint,
      resolver,
    )
  };
  if ifunc.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(ifunc)
}

/// Looks up a global IFunc by exact name in `module`.
internal func raw_named_ifunc(
  module: LLVMModuleRef,
  name: *str,
) -> Result<Option<LLVMValueRef>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the name buffer stays alive for the call.
  let ifunc = unsafe {
    LLVMGetNamedGlobalIFunc(
      module,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if ifunc.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(ifunc))
}

/// Counts the global IFuncs in `module`.
internal func raw_ifunc_count(module: LLVMModuleRef) -> usize {
  if module.is_null() {
    return 0usize;
  }
  let mut count = 0usize;
  // The module and yielded handles are live during iteration.
  let mut current = unsafe { LLVMGetFirstGlobalIFunc(module) };
  while !current.is_null() {
    count += 1usize;
    current = unsafe { LLVMGetNextGlobalIFunc(current) };
  }
  count
}

/// Returns the global IFunc at `index`, or null when out of range.
internal func raw_ifunc_at(module: LLVMModuleRef, index: usize) -> LLVMValueRef {
  if module.is_null() {
    return 0usize as LLVMValueRef;
  }
  let mut current = unsafe { LLVMGetFirstGlobalIFunc(module) };
  let mut position = 0usize;
  // The module and yielded handles are live during iteration.
  while !current.is_null() {
    if position == index {
      return current;
    }
    position += 1usize;
    current = unsafe { LLVMGetNextGlobalIFunc(current) };
  }
  0usize as LLVMValueRef
}

/// Requires a live global-IFunc handle.
internal func require_global_ifunc(ifunc: LLVMValueRef) -> Result<(), Error> {
  if ifunc.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(ifunc) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 7u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a global ifunc",
    ));
  }
  Result::Ok(())
}

/// Returns the resolver function of `ifunc`.
internal func raw_ifunc_resolver(
  ifunc: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  match require_global_ifunc(ifunc) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The IFunc is live; LLVM returns its resolver function.
  let resolver = unsafe { LLVMGetGlobalIFuncResolver(ifunc) };
  if resolver.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "global ifunc has no resolver",
    ));
  }
  Result::Ok(resolver)
}

/// Replaces the resolver function of `ifunc`.
internal func raw_set_ifunc_resolver(
  ifunc: LLVMValueRef,
  resolver: LLVMValueRef,
) -> Result<(), Error> {
  match require_global_ifunc(ifunc) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let module = unsafe { LLVMGetGlobalParent(ifunc) };
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let ifunc_type = match raw_value_type(ifunc) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !type_is_pointer(ifunc_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "ifunc value is not a pointer",
    ));
  }
  let address_space = match raw_pointer_address_space(ifunc_type) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_ifunc_resolver(resolver, module, address_space) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Both values are live and compatible; LLVM updates the resolver once.
  unsafe { LLVMSetGlobalIFuncResolver(ifunc, resolver); }
  Result::Ok(())
}

/// Deletes an unused global IFunc.
internal func raw_erase_ifunc(ifunc: LLVMValueRef) -> Result<(), Error> {
  match require_global_ifunc(ifunc) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if raw_value_has_uses(ifunc)? {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "global ifunc is still used",
    ));
  }
  // The IFunc is live and has no uses; LLVM erases it once.
  unsafe { LLVMEraseGlobalIFunc(ifunc); }
  Result::Ok(())
}
