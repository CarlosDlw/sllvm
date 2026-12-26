//! Internal LLVM function, parameter, and value-name wrappers.
//!
//! Functions are module-owned values; these wrappers borrow live handles and
//! return owned Seal strings when reading names. Creation validates context
//! ownership and function-type kind before reaching LLVM.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// Creates a function `name` with `function_type` in `module`.
internal func raw_add_function(
  module: LLVMModuleRef,
  context: LLVMContextRef,
  name: *str,
  function_type: LLVMTypeRef,
) -> Result<LLVMValueRef, Error> {
  if module.is_null() || context.is_null() || function_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_type_context(function_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !type_is_function(function_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a function type",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live, the type belongs to its context, and the name buffer
  // stays alive for the call.
  let function = unsafe {
    LLVMAddFunction(module, c_name.as_c_char_ptr(), function_type)
  };
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(function)
}

/// Returns the number of functions declared or defined in `module`.
internal func raw_function_count(module: LLVMModuleRef) -> usize {
  if module.is_null() {
    return 0usize;
  }
  let mut count = 0usize;
  // The module and every yielded function handle are live during iteration.
  let mut current = unsafe { LLVMGetFirstFunction(module) };
  while !current.is_null() {
    count += 1usize;
    current = unsafe { LLVMGetNextFunction(current) };
  }
  count
}

/// Returns the function at `index`, or a null handle when out of range.
internal func raw_function_at(
  module: LLVMModuleRef,
  index: usize,
) -> LLVMValueRef {
  if module.is_null() {
    return 0usize as LLVMValueRef;
  }
  let mut current = unsafe { LLVMGetFirstFunction(module) };
  let mut position = 0usize;
  // The module and every yielded function handle are live during iteration.
  while !current.is_null() {
    if position == index {
      return current;
    }
    position += 1usize;
    current = unsafe { LLVMGetNextFunction(current) };
  }
  0usize as LLVMValueRef
}

/// Looks up a function by exact name in `module`.
///
/// A missing function is `Option::None`; an interior NUL in `name` is
/// `NulInString`.
internal func raw_named_function(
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
  let function = unsafe { LLVMGetNamedFunction(module, c_name.as_c_char_ptr()) };
  if function.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(function))
}

/// Returns the raw `LLVMCallConv` code of a live function.
internal func raw_function_call_conv(
  function: LLVMValueRef,
) -> Result<u32, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The function handle is live; LLVM returns its calling-convention code.
  let convention = unsafe { LLVMGetFunctionCallConv(function) as u32 };
  Result::Ok(convention)
}

/// Reports whether `function` is a declaration with no basic blocks.
internal func raw_function_is_declaration(function: LLVMValueRef) -> bool {
  if function.is_null() {
    return true;
  }
  // The function handle is live; any non-zero status means declaration.
  let flag = unsafe { LLVMIsDeclaration(function) };
  flag != 0
}

/// Returns the function type of `function`.
internal func raw_function_type_of(
  function: LLVMValueRef,
) -> Result<LLVMTypeRef, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The function handle is live and belongs to a live context.
  let ty = unsafe { LLVMGlobalGetValueType(function) };
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(ty)
}

/// Returns the type of a value handle.
internal func raw_value_type(value: LLVMValueRef) -> Result<LLVMTypeRef, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The value handle is live and belongs to a live context.
  let ty = unsafe { LLVMTypeOf(value) };
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(ty)
}

/// Copies the name of a value handle into a Seal `String`.
internal func raw_get_value_name(value: LLVMValueRef) -> Result<String, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut length: size_t = 0usize;
  // The value is live and the out-parameter receives its exact byte length.
  let pointer = unsafe {
    LLVMGetValueName2(value, &mut length as *raw mut size_t)
  };
  copy_c_string_length(pointer, length)
}

/// Sets the name of a value handle from `name`.
internal func raw_set_value_name(
  value: LLVMValueRef,
  name: *str,
) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match raw_value_supports_name(value) {
    Result::Ok(true) => {}
    Result::Ok(false) => {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value does not support naming",
      ));
    }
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
  // The value is live, its kind supports naming, and the name buffer stays
  // alive for the call.
  unsafe {
    LLVMSetValueName2(value, c_name.as_c_char_ptr(), c_name.len() as size_t);
  }
  Result::Ok(())
}

/// Returns the return type of `function`.
internal func raw_function_return_type(
  function: LLVMValueRef,
) -> Result<LLVMTypeRef, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The function handle is live and produces a function type.
  let function_type = unsafe { LLVMGlobalGetValueType(function) };
  if function_type.is_null() || !type_is_function(function_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "function value does not have a function type",
    ));
  }
  // The function type handle is live; LLVM returns its return type.
  let return_type = unsafe { LLVMGetReturnType(function_type) };
  if return_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(return_type)
}

/// Returns the number of fixed parameters in `function_type`.
internal func raw_function_type_param_count(
  function_type: LLVMTypeRef,
) -> Result<usize, Error> {
  if function_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_function(function_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a function type",
    ));
  }
  // The function type handle is live; LLVM returns the fixed parameter count.
  let count = unsafe { LLVMCountParamTypes(function_type) as usize };
  Result::Ok(count)
}

/// Reports whether `function_type` accepts variable arguments.
internal func raw_function_type_is_vararg(
  function_type: LLVMTypeRef,
) -> Result<bool, Error> {
  if function_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_function(function_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a function type",
    ));
  }
  // The function type handle is live; any non-zero status means vararg.
  let flag = unsafe { LLVMIsFunctionVarArg(function_type) };
  Result::Ok(flag != 0)
}

/// Returns the fixed parameter types of `function_type` in order.
internal func raw_function_type_param_types(
  function_type: LLVMTypeRef,
) -> Result<Vec<LLVMTypeRef>, Error> {
  let count = match raw_function_type_param_count(function_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut types: Vec<LLVMTypeRef> = match Vec::<LLVMTypeRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    types.push(0usize as LLVMTypeRef);
    index += 1usize;
  }
  if count > 0usize {
    // The function type is live and the vector owns `count` initialized
    // destination slots for LLVM to fill.
    unsafe { LLVMGetParamTypes(function_type, types.as_mut_ptr()); }
  }
  Result::Ok(types)
}

/// Returns the number of parameters of `function`.
internal func raw_function_param_count(function: LLVMValueRef) -> usize {
  if function.is_null() {
    return 0usize;
  }
  // The function handle is live; LLVM returns the argument count.
  unsafe { LLVMCountParams(function) as usize }
}

/// Returns the parameter at `index` in `function`.
internal func raw_function_param(
  function: LLVMValueRef,
  index: u32,
) -> Result<LLVMValueRef, Error> {
  if function.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The caller validated `index` against the live function's parameter count.
  let parameter = unsafe { LLVMGetParam(function, index as c_uint) };
  if parameter.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(parameter)
}
