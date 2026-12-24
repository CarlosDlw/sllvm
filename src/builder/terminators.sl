//! Extended terminator builders for [`Builder`].
//!
//! [`Builder::build_switch`], [`Builder::build_indirectbr`],
//! [`Builder::build_invoke`], [`Builder::build_resume`], and
//! [`Builder::build_callbr`] validate blocks, calls, case values, and
//! destinations before LLVM is called.

module builder;

use blocks::BasicBlock;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;
use types::Type;
use values::ConstantValue;
use values::FunctionValue;
use values::InlineAsmValue;
use values::InstructionValue;
use values::IntValue;
use values::Value;

/// Validates that a terminator destination block belongs to the current
/// function and module.
func validate_terminator_block<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  current_block: ffi::LLVMBasicBlockRef,
  destination: BasicBlock<'m, 'ctx>,
  message: *str,
) -> Result<(), Error> {
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    destination.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "basic block belongs to a different LLVM module",
    ));
  }
  match destination.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let current_function = match ffi::raw_block_parent_function(current_block) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let destination_function = match ffi::raw_block_parent_function(destination.raw_handle()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if current_function as usize != destination_function as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  Result::Ok(())
}

/// Validates call arguments against a raw LLVM function type.
func validate_call_signature<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  raw_function_type: ffi::LLVMTypeRef,
  arguments: *[IntValue<'m, 'ctx>],
  name: *str,
) -> Result<(), Error> {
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
    let argument = arguments[index];
    if !same_module(
      builder.raw_module_owner().raw_handle(),
      argument.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    if index < required_count {
      let argument_type = match argument.value_type() {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let parameter_type = match parameter_types.get(index) {
        Option::Some(value) => *value,
        Option::None => {
          return Result::Err(Error::new(ErrorKind::NullHandle));
        }
      };
      if argument_type.raw_handle() as usize != parameter_type as usize {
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

/// Validates a direct call used by invoke and callbr.
func validate_terminator_call<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  function: FunctionValue<'m, 'ctx>,
  arguments: *[IntValue<'m, 'ctx>],
  name: *str,
) -> Result<(), Error> {
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    function.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "function value belongs to a different LLVM module",
    ));
  }
  let function_type = match function.function_type() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  validate_call_signature(builder, function_type.raw_handle(), arguments, name)
}

/// Validates an inline-assembly callee used by callbr.
func validate_inline_asm_call<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  callee: InlineAsmValue<'ctx>,
  arguments: *[IntValue<'m, 'ctx>],
  name: *str,
) -> Result<(), Error> {
  if builder.raw_context_handle() as usize != callee.context().raw_handle() as usize {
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
  validate_call_signature(builder, function_type.raw_handle(), arguments, name)
}

/// Copies validated integer argument handles into a C array.
func collect_call_arguments<'m, 'ctx>(
  arguments: *[IntValue<'m, 'ctx>],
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
    raw_arguments.push(arguments[index].raw_handle());
    index += 1usize;
  }
  Result::Ok(raw_arguments)
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds a switch terminator on an integer condition.
  ///
  /// `case_values` and `case_blocks` must have the same non-zero length.
  /// Every case value must be an integer constant of the condition type and
  /// must be distinct. Every destination must belong to the current function.
  public func build_switch<'b>(
    self: *'b Builder<'m, 'ctx>,
    condition: IntValue<'m, 'ctx>,
    default_destination: BasicBlock<'m, 'ctx>,
    case_values: *[IntValue<'m, 'ctx>],
    case_blocks: *[BasicBlock<'m, 'ctx>],
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !same_module(
      self.raw_module_owner().raw_handle(),
      condition.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    let condition_type = match condition.value_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_terminator_block(
      self,
      block,
      default_destination,
      "branch destination must be in the same function",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let case_count = case_values.len();
    if case_count == 0usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "switch requires at least one case",
      ));
    }
    if case_count != case_blocks.len() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "switch case values and destinations must have the same length",
      ));
    }
    if case_count > 4_294_967_295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many switch cases",
      ));
    }
    let mut index = 0usize;
    while index < case_count {
      let case_value = case_values[index];
      if !same_module(
        self.raw_module_owner().raw_handle(),
        case_value.raw_owner_module().raw_handle(),
      ) {
        return Result::Err(Error::with_message(
          ErrorKind::WrongOwner,
          "value belongs to a different LLVM module",
        ));
      }
      let case_type = match case_value.value_type() {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let kind = match ffi::raw_value_kind(case_value.raw_handle()) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if kind != 18u32 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "switch case value must be an integer constant",
        ));
      }
      if case_type.raw_handle() as usize != condition_type.raw_handle() as usize {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "switch case value type must match condition type",
        ));
      }
      let mut previous = 0usize;
      while previous < index {
        if case_values[previous].raw_handle() as usize
          == case_value.raw_handle() as usize
        {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "switch case values must be distinct",
          ));
        }
        previous += 1usize;
      }
      match validate_terminator_block(
        self,
        block,
        case_blocks[index],
        "branch destination must be in the same function",
      ) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      index += 1usize;
    }
    let raw_switch = match ffi::raw_build_switch(
      self.raw_handle(),
      condition.raw_handle(),
      default_destination.raw_handle(),
      case_count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    index = 0usize;
    while index < case_count {
      match ffi::raw_add_switch_case(
        raw_switch,
        case_values[index].raw_handle(),
        case_blocks[index].raw_handle(),
      ) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      index += 1usize;
    }
    InstructionValue::from_raw(raw_switch, (*self).owner, (*self).context)
  }

  /// Builds an indirect branch through a pointer address.
  ///
  /// `destinations` must be non-empty, distinct, and in the current function.
  public func build_indirectbr<'b>(
    self: *'b Builder<'m, 'ctx>,
    address: Value<'m, 'ctx>,
    destinations: *[BasicBlock<'m, 'ctx>],
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !same_module(
      self.raw_module_owner().raw_handle(),
      address.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    let address_type = match address.value_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_pointer(address_type.raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "indirectbr address must be a pointer value",
      ));
    }
    let destination_count = destinations.len();
    if destination_count == 0usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "indirectbr requires at least one destination",
      ));
    }
    if destination_count > 4_294_967_295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many indirect branch destinations",
      ));
    }
    let mut index = 0usize;
    while index < destination_count {
      match validate_terminator_block(
        self,
        block,
        destinations[index],
        "branch destination must be in the same function",
      ) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      let mut previous = 0usize;
      while previous < index {
        if destinations[previous].raw_handle() as usize
          == destinations[index].raw_handle() as usize
        {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "indirectbr destinations must be distinct",
          ));
        }
        previous += 1usize;
      }
      index += 1usize;
    }
    let address_handle = match address.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_branch = match ffi::raw_build_indirectbr(
      self.raw_handle(),
      address_handle,
      destination_count,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    index = 0usize;
    while index < destination_count {
      match ffi::raw_add_indirect_destination(
        raw_branch,
        destinations[index].raw_handle(),
      ) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      index += 1usize;
    }
    InstructionValue::from_raw(raw_branch, (*self).owner, (*self).context)
  }

  /// Builds an `invoke` terminator with normal and unwind destinations.
  ///
  /// Argument validation matches [`Builder::build_call`]. The two
  /// destinations must be different blocks in the current function.
  public func build_invoke<'b>(
    self: *'b Builder<'m, 'ctx>,
    function: FunctionValue<'m, 'ctx>,
    arguments: *[IntValue<'m, 'ctx>],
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
    match validate_terminator_call(self, function, arguments, name) {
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
    let function_type = match function.function_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_arguments = match collect_call_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_invoke = match ffi::raw_build_invoke2(
      self.raw_handle(),
      function_type.raw_handle(),
      function.raw_handle(),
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
    InstructionValue::from_raw(raw_invoke, (*self).owner, (*self).context)
  }

  /// Builds a `resume` terminator for an exception value.
  public func build_resume<'b>(
    self: *'b Builder<'m, 'ctx>,
    exception: Value<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let function = match ffi::raw_block_parent_function(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let has_personality = match ffi::raw_has_personality(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !has_personality {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "resume requires a function personality",
      ));
    }
    if !same_module(
      self.raw_module_owner().raw_handle(),
      exception.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    let exception_type = match exception.value_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if ffi::type_is_void(exception_type.raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "resume requires a non-void value",
      ));
    }
    let exception_handle = match exception.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_resume = match ffi::raw_build_resume(
      self.raw_handle(),
      exception_handle,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw_resume, (*self).owner, (*self).context)
  }

  /// Builds a `landingpad` instruction with optional clauses and cleanup.
  ///
  /// `result_type` must be a struct type in the builder's context and the
  /// current function must have a personality function. Each clause must be a
  /// context-owned pointer or array constant in the builder's context. An
  /// empty clause list requires `cleanup` to be true; otherwise LLVM rejects
  /// the instruction during verification.
  public func build_landingpad<'b>(
    self: *'b Builder<'m, 'ctx>,
    result_type: Type<'ctx>,
    cleanup: bool,
    clauses: *[ConstantValue<'ctx>],
    name: *str,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let block = ffi::raw_builder_insert_block(self.raw_handle());
    let function = match ffi::raw_block_parent_function(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let has_personality = match ffi::raw_has_personality(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !has_personality {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "landingpad requires a function personality",
      ));
    }
    match ffi::require_type_context(
      result_type.raw_handle(),
      self.raw_context_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !result_type.is_struct() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "landingpad result type must be a struct type",
      ));
    }
    let clause_count = clauses.len();
    if clause_count == 0usize && !cleanup {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "landingpad requires cleanup or at least one clause",
      ));
    }
    if clause_count > 4_294_967_295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many landingpad clauses",
      ));
    }
    let mut raw_clauses = match Vec::<ffi::LLVMValueRef>::try_with_capacity(clause_count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < clause_count {
      let clause = clauses[index];
      match ffi::require_value_context(
        clause.raw_handle(),
        self.raw_context_handle(),
      ) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      let clause_type = match ffi::raw_value_type(clause.raw_handle()) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if !ffi::type_is_pointer(clause_type) && !ffi::type_is_array(clause_type) {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "landingpad clause must be a pointer or array constant",
        ));
      }
      raw_clauses.push(clause.raw_handle());
      index += 1usize;
    }
    let raw_landingpad = match ffi::raw_build_landingpad(
      self.raw_handle(),
      result_type.raw_handle(),
      clause_count,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    index = 0usize;
    while index < clause_count {
      match ffi::raw_add_landingpad_clause(
        raw_landingpad,
        raw_clauses[index],
      ) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      index += 1usize;
    }
    if cleanup {
      match ffi::raw_set_landingpad_cleanup(raw_landingpad, true) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
    }
    Value::from_raw(raw_landingpad, (*self).owner, (*self).context)
  }

  /// Builds a `callbr` terminator with a default and indirect destinations.
  ///
  /// LLVM accepts only inline assembly or selected LLVM intrinsics as a
  /// `callbr` callee; ordinary functions return `ErrorKind::InvalidArgument`
  /// with `callbr callee must be inline assembly or an LLVM intrinsic`. Use
  /// [`Builder::build_callbr_inline_asm`] for inline assembly. `indirect_blocks`
  /// must be non-empty; every destination must be distinct and in the current
  /// function. Argument validation matches [`Builder::build_call`].
  public func build_callbr<'b>(
    self: *'b Builder<'m, 'ctx>,
    function: FunctionValue<'m, 'ctx>,
    arguments: *[IntValue<'m, 'ctx>],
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
    match validate_terminator_call(self, function, arguments, name) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match validate_terminator_block(
      self,
      block,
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
        self,
        block,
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
    let function_type = match function.function_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_arguments = match collect_call_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_callbr = match ffi::raw_build_callbr(
      self.raw_handle(),
      function_type.raw_handle(),
      function.raw_handle(),
      default_destination.raw_handle(),
      raw_destinations.as_mut_ptr(),
      destination_count,
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw_callbr, (*self).owner, (*self).context)
  }

  /// Builds a `callbr` terminator whose callee is inline assembly.
  ///
  /// The inline assembly must belong to the builder's context, have a label
  /// constraint (`!`) for each indirect destination, and match `arguments`
  /// like [`Builder::build_call`]. Every destination must be distinct and in
  /// the current function.
  public func build_callbr_inline_asm<'b>(
    self: *'b Builder<'m, 'ctx>,
    callee: InlineAsmValue<'ctx>,
    arguments: *[IntValue<'m, 'ctx>],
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
    match validate_inline_asm_call(self, callee, arguments, name) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_terminator_block(
      self,
      block,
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
        self,
        block,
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
    let function_type = match callee.function_type() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut raw_arguments = match collect_call_arguments(arguments) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_callbr = match ffi::raw_build_callbr(
      self.raw_handle(),
      function_type.raw_handle(),
      callee.raw_handle(),
      default_destination.raw_handle(),
      raw_destinations.as_mut_ptr(),
      destination_count,
      raw_arguments.as_mut_ptr(),
      arguments.len(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw_callbr, (*self).owner, (*self).context)
  }
}
