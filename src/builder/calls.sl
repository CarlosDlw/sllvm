//! Generic `Value`-argument call and invoke builders for [`Builder`].
//!
//! The typed [`Builder::build_call`], [`Builder::build_invoke`], and
//! [`Builder::build_callbr`] methods remain available for integer-only calls.
//! These methods accept any first-class value operand and also build indirect
//! calls and invokes.

module builder;

use blocks::BasicBlock;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;
use types::Type;
use values::FunctionValue;
use values::InlineAsmValue;
use values::InstructionValue;
use values::Value;

/// Validates a function type and value arguments against it.
func validate_value_call_signature<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  raw_function_type: ffi::LLVMTypeRef,
  arguments: *[Value<'m, 'ctx>],
  name: *str,
) -> Result<(), Error> {
  match ffi::require_type_context(
    raw_function_type,
    builder.raw_context_handle(),
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !ffi::type_is_function(raw_function_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "function value does not have a function type",
    ));
  }
  let return_type = match ffi::raw_function_type_return_type(raw_function_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if ffi::type_is_void(return_type) && name.len() != 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "void call cannot have a name",
    ));
  }
  let required_count = match ffi::raw_function_type_param_count(raw_function_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let is_vararg = match ffi::raw_function_type_is_vararg(raw_function_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let provided_count = arguments.len();
  if provided_count < required_count
    || (!is_vararg && provided_count != required_count)
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "call argument count does not match function signature",
    ));
  }
  let parameter_types = match ffi::raw_function_type_param_types(raw_function_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut index = 0usize;
  while index < provided_count {
    let operand = match require_value_operand(builder, arguments[index]) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_valid_function_return(operand.1)
      || ffi::type_is_void(operand.1)
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "call argument must be a first-class value",
      ));
    }
    if index < required_count {
      let parameter_type = match parameter_types.get(index) {
        Option::Some(value) => *value,
        Option::None => {
          return Result::Err(Error::new(ErrorKind::NullHandle));
        }
      };
      if operand.1 as usize != parameter_type as usize {
        let message = format!(
          "call argument {} type does not match function parameter type",
          index,
        );
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          message.as_str(),
        ));
      }
    }
    index += 1usize;
  }
  Result::Ok(())
}

/// Copies validated value argument handles into a C array.
func collect_value_arguments<'m, 'ctx>(
  arguments: *[Value<'m, 'ctx>],
) -> Result<Vec<ffi::LLVMValueRef>, Error> {
  let count = arguments.len();
  let mut raw_arguments = match Vec::<ffi::LLVMValueRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    let raw = match arguments[index].raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    raw_arguments.push(raw);
    index += 1usize;
  }
  Result::Ok(raw_arguments)
}

/// Validates a direct callee and returns its raw function type.
func validate_direct_callee<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  function: FunctionValue<'m, 'ctx>,
) -> Result<ffi::LLVMTypeRef, Error> {
  match function.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    function.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "function value belongs to a different LLVM module",
    ));
  }
  ffi::raw_function_type_of(function.raw_handle())
}

/// Validates an indirect callee and its explicit function type.
func validate_indirect_callee<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  function_type: Type<'ctx>,
  callee: Value<'m, 'ctx>,
) -> Result<(ffi::LLVMTypeRef, ffi::LLVMValueRef), Error> {
  match ffi::require_type_context(
    function_type.raw_handle(),
    builder.raw_context_handle(),
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !ffi::type_is_function(function_type.raw_handle()) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "indirect call requires a function type",
    ));
  }
  let operand = match require_value_operand(builder, callee) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !ffi::type_is_pointer(operand.1) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "indirect call callee must be a pointer value",
    ));
  }
  Result::Ok((function_type.raw_handle(), operand.0))
}

/// Copies a direct callee's raw handle.
func direct_callee_handle<'m, 'ctx>(
  function: FunctionValue<'m, 'ctx>,
) -> Result<ffi::LLVMValueRef, Error> {
  match function.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(function.raw_handle())
}

/// Validates callbr destinations and returns their raw handles.
func validate_callbr_destinations<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  current_block: ffi::LLVMBasicBlockRef,
  default_destination: BasicBlock<'m, 'ctx>,
  indirect_destinations: *[BasicBlock<'m, 'ctx>],
) -> Result<Vec<ffi::LLVMBasicBlockRef>, Error> {
  match validate_terminator_block(
    builder,
    current_block,
    default_destination,
    "branch destination must be in the same function",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let destination_count = indirect_destinations.len();
  if destination_count == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "callbr requires at least one indirect destination",
    ));
  }
  if destination_count > 4_294_967_295usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many callbr indirect destinations",
    ));
  }
  let mut raw_destinations = match Vec::<ffi::LLVMBasicBlockRef>::try_with_capacity(destination_count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < destination_count {
    let destination = indirect_destinations[index];
    match validate_terminator_block(
      builder,
      current_block,
      destination,
      "branch destination must be in the same function",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if destination.raw_handle() as usize
      == default_destination.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "callbr destinations must be distinct",
      ));
    }
    let mut previous = 0usize;
    while previous < index {
      if indirect_destinations[previous].raw_handle() as usize
        == destination.raw_handle() as usize
      {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "callbr destinations must be distinct",
        ));
      }
      previous += 1usize;
    }
    raw_destinations.push(destination.raw_handle());
    index += 1usize;
  }
  Result::Ok(raw_destinations)
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds a direct call with arbitrary first-class value arguments.
  public func build_call_with_values<'b>(
    self: *'b Builder<'m, 'ctx>,
    function: FunctionValue<'m, 'ctx>,
    arguments: *[Value<'m, 'ctx>],
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let function_type = match validate_direct_callee(self, function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_value_call_signature(
      self,
      function_type,
      arguments,
      name,
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let callee = match direct_callee_handle(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_arguments = match collect_value_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_call(
      self.raw_handle(),
      function_type,
      callee,
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an indirect call through a scalar pointer callee.
  ///
  /// `function_type` is the type of the called function. The callee must be a
  /// scalar pointer in the builder's module.
  public func build_indirect_call<'b>(
    self: *'b Builder<'m, 'ctx>,
    function_type: Type<'ctx>,
    callee: Value<'m, 'ctx>,
    arguments: *[Value<'m, 'ctx>],
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let callee_info = match validate_indirect_callee(self, function_type, callee) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_value_call_signature(self, callee_info.0, arguments, name) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raw_arguments = match collect_value_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_call(
      self.raw_handle(),
      callee_info.0,
      callee_info.1,
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `invoke` with arbitrary first-class value arguments.
  public func build_invoke_with_values<'b>(
    self: *'b Builder<'m, 'ctx>,
    function: FunctionValue<'m, 'ctx>,
    arguments: *[Value<'m, 'ctx>],
    then_block: BasicBlock<'m, 'ctx>,
    catch_block: BasicBlock<'m, 'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let function_type = match validate_direct_callee(self, function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_value_call_signature(
      self,
      function_type,
      arguments,
      name,
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_terminator_block(
      self,
      block,
      then_block,
      "branch destination must be in the same function",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_terminator_block(
      self,
      block,
      catch_block,
      "branch destination must be in the same function",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if then_block.raw_handle() as usize == catch_block.raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "invoke then and catch destinations must be different",
      ));
    }
    let callee = match direct_callee_handle(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_arguments = match collect_value_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_invoke2(
      self.raw_handle(),
      function_type,
      callee,
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      then_block.raw_handle(),
      catch_block.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an indirect `invoke` through a scalar pointer callee.
  public func build_indirect_invoke<'b>(
    self: *'b Builder<'m, 'ctx>,
    function_type: Type<'ctx>,
    callee: Value<'m, 'ctx>,
    arguments: *[Value<'m, 'ctx>],
    then_block: BasicBlock<'m, 'ctx>,
    catch_block: BasicBlock<'m, 'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let callee_info = match validate_indirect_callee(self, function_type, callee) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_value_call_signature(self, callee_info.0, arguments, name) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_terminator_block(
      self,
      block,
      then_block,
      "branch destination must be in the same function",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_terminator_block(
      self,
      block,
      catch_block,
      "branch destination must be in the same function",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if then_block.raw_handle() as usize == catch_block.raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "invoke then and catch destinations must be different",
      ));
    }
    let mut raw_arguments = match collect_value_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_invoke2(
      self.raw_handle(),
      callee_info.0,
      callee_info.1,
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      then_block.raw_handle(),
      catch_block.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `callbr` with arbitrary first-class value arguments.
  public func build_callbr_with_values<'b>(
    self: *'b Builder<'m, 'ctx>,
    function: FunctionValue<'m, 'ctx>,
    arguments: *[Value<'m, 'ctx>],
    default_destination: BasicBlock<'m, 'ctx>,
    indirect_destinations: *[BasicBlock<'m, 'ctx>],
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let callee_name = match function.name() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !callee_name.as_str().starts_with("llvm.") {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "callbr callee must be inline assembly or an LLVM intrinsic",
      ));
    }
    let function_type = match validate_direct_callee(self, function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_value_call_signature(
      self,
      function_type,
      arguments,
      name,
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let mut raw_destinations = match validate_callbr_destinations(
      self,
      block,
      default_destination,
      indirect_destinations,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let callee = match direct_callee_handle(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_arguments = match collect_value_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_callbr(
      self.raw_handle(),
      function_type,
      callee,
      default_destination.raw_handle(),
      raw_destinations.as_mut_ptr(),
      indirect_destinations.len(),
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `callbr` with an inline-assembly callee and value arguments.
  public func build_callbr_inline_asm_with_values<'b>(
    self: *'b Builder<'m, 'ctx>,
    callee: InlineAsmValue<'ctx>,
    arguments: *[Value<'m, 'ctx>],
    default_destination: BasicBlock<'m, 'ctx>,
    indirect_destinations: *[BasicBlock<'m, 'ctx>],
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if self.raw_context_handle() as usize != callee.context().raw_handle() as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "inline assembly belongs to a different LLVM context",
      ));
    }
    let function_type = match callee.function_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_value_call_signature(
      self,
      function_type.raw_handle(),
      arguments,
      name,
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let constraints = match callee.constraints() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !constraints.as_str().contains("!") {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "callbr inline assembly requires a label constraint",
      ));
    }
    let mut raw_destinations = match validate_callbr_destinations(
      self,
      block,
      default_destination,
      indirect_destinations,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_arguments = match collect_value_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_callbr(
      self.raw_handle(),
      function_type.raw_handle(),
      callee.raw_handle(),
      default_destination.raw_handle(),
      raw_destinations.as_mut_ptr(),
      indirect_destinations.len(),
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
