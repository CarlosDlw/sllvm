//! Constants, terminators, and calls for [`Builder`].
//!
//! Every method validates ownership, types, and terminator rules before the
//! FFI layer calls LLVM.

module builder;

use blocks::BasicBlock;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;
use types::Type;
use values::FloatValue;
use values::FunctionValue;
use values::InstructionValue;
use values::IntValue;

func current_return_type(
  block: ffi::LLVMBasicBlockRef,
) -> Result<ffi::LLVMTypeRef, Error> {
  let function = match ffi::raw_block_parent_function(block) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  ffi::raw_function_return_type(function)
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Creates an integer constant in the builder's context.
  ///
  /// `integer_type` must be an integer type in the builder's context; a
  /// foreign context returns `ErrorKind::WrongOwner` and a non-integer type
  /// returns `ErrorKind::InvalidArgument` with `type is not an integer type`.
  /// The low bits of `value` that fit `integer_type` are used; negative values
  /// set LLVM's sign-extension flag for widths above 64 bits. The returned
  /// constant handle borrows the builder's module.
  public func int_constant<'b>(
    self: *'b Builder<'m, 'ctx>,
    integer_type: Type<'ctx>,
    value: i64,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match ffi::require_type_context(
      integer_type.raw_handle(),
      self.raw_context_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::type_is_integer(integer_type.raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "type is not an integer type",
      ));
    }
    let raw = match ffi::raw_int_constant(
      integer_type.raw_handle(),
      value as u64,
      value < 0,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    IntValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `ret void` terminator.
  ///
  /// The current function must return `void`; otherwise the operation returns
  /// `ErrorKind::InvalidArgument` with `function return type is not void`.
  /// A missing position or an already terminated block returns
  /// `ErrorKind::InvalidArgument`.
  public func build_ret_void<'b>(
    self: *'b Builder<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let return_type = match current_return_type(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_void(return_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "function return type is not void",
      ));
    }
    let raw = match ffi::raw_build_ret_void(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `ret value` terminator for an integer value.
  ///
  /// A void function returns `ErrorKind::InvalidArgument` with
  /// `function return type is void; use build_ret_void`. A value from another
  /// module returns `ErrorKind::WrongOwner`; a mismatched value type returns
  /// `ErrorKind::InvalidArgument` with
  /// `return value type does not match function return type`.
  public func build_ret<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: IntValue<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let return_type = match current_return_type(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if ffi::type_is_void(return_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "function return type is void; use build_ret_void",
      ));
    }
    if !same_module(
      self.raw_module_owner().raw_handle(),
      value.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    let value_type = match ffi::raw_value_type(value.raw_handle()) {
      Result::Ok(value_type) => value_type,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if value_type as usize != return_type as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "return value type does not match function return type",
      ));
    }
    let raw = match ffi::raw_build_ret(self.raw_handle(), value.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `ret value` terminator for a floating-point value.
  ///
  /// A void function returns `ErrorKind::InvalidArgument` with
  /// `function return type is void; use build_ret_void`. A value from another
  /// module returns `ErrorKind::WrongOwner`; a mismatched value type returns
  /// `ErrorKind::InvalidArgument` with
  /// `return value type does not match function return type`.
  public func build_ret_float<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: FloatValue<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let return_type = match current_return_type(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if ffi::type_is_void(return_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "function return type is void; use build_ret_void",
      ));
    }
    if !same_module(
      self.raw_module_owner().raw_handle(),
      value.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
    let value_type = match value.value_type() {
      Result::Ok(ty) => ty,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if value_type.raw_handle() as usize != return_type as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "return value type does not match function return type",
      ));
    }
    let raw = match ffi::raw_build_ret(self.raw_handle(), value.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `unreachable` terminator.
  ///
  /// A missing position or an already terminated block returns
  /// `ErrorKind::InvalidArgument`.
  public func build_unreachable<'b>(
    self: *'b Builder<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_terminator_position() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_unreachable(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an unconditional branch to `destination`.
  ///
  /// A destination from another module returns `ErrorKind::WrongOwner`; a
  /// destination in another function returns `ErrorKind::InvalidArgument` with
  /// `branch destination must be in the same function`.
  public func build_br<'b>(
    self: *'b Builder<'m, 'ctx>,
    destination: BasicBlock<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let block = match self.ensure_terminator_position() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !same_module(
      self.raw_module_owner().raw_handle(),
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
    let current_function = match ffi::raw_block_parent_function(block) {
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
        "branch destination must be in the same function",
      ));
    }
    let raw = match ffi::raw_build_br(self.raw_handle(), destination.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a conditional branch on an `i1` condition.
  ///
  /// A condition from another module returns `ErrorKind::WrongOwner`; a
  /// non-`i1` condition returns `ErrorKind::InvalidArgument` with
  /// `condition must be an i1 integer value`. Both destinations must belong to
  /// the same function and module as the current block.
  public func build_condbr<'b>(
    self: *'b Builder<'m, 'ctx>,
    condition: IntValue<'m, 'ctx>,
    then_block: BasicBlock<'m, 'ctx>,
    else_block: BasicBlock<'m, 'ctx>,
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
    let condition_type = match ffi::raw_value_type(condition.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_i1(condition_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "condition must be an i1 integer value",
      ));
    }
    if !same_module(
      self.raw_module_owner().raw_handle(),
      then_block.raw_owner_module().raw_handle(),
    ) || !same_module(
      self.raw_module_owner().raw_handle(),
      else_block.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "basic block belongs to a different LLVM module",
      ));
    }
    match then_block.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match else_block.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let current_function = match ffi::raw_block_parent_function(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let then_function = match ffi::raw_block_parent_function(then_block.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let else_function = match ffi::raw_block_parent_function(else_block.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if current_function as usize != then_function as usize
      || current_function as usize != else_function as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "branch destination must be in the same function",
      ));
    }
    let raw = match ffi::raw_build_cond_br(
      self.raw_handle(),
      condition.raw_handle(),
      then_block.raw_handle(),
      else_block.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a call instruction to `function`.
  ///
  /// `arguments` contains integer values from the same module. A callee from
  /// another module returns `ErrorKind::WrongOwner` with
  /// `function value belongs to a different LLVM module`. The fixed argument
  /// count and types must match the function signature; a count mismatch
  /// returns `ErrorKind::InvalidArgument` with
  /// `call argument count does not match function signature`, and a type
  /// mismatch returns `ErrorKind::InvalidArgument` with
  /// `call argument N type does not match function parameter type`.
  /// A void-returning callee requires an empty `name`; a non-empty name
  /// returns `ErrorKind::InvalidArgument` with
  /// `void call cannot have a name`.
  public func build_call<'b>(
    self: *'b Builder<'m, 'ctx>,
    function: FunctionValue<'m, 'ctx>,
    arguments: *[IntValue<'m, 'ctx>],
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !same_module(
      self.raw_module_owner().raw_handle(),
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
    let raw_function_type = function_type.raw_handle();
    if !ffi::type_is_function(raw_function_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "function value does not have a function type",
      ));
    }
    let return_type = match ffi::raw_function_return_type(function.raw_handle()) {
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
        self.raw_module_owner().raw_handle(),
        argument.raw_owner_module().raw_handle(),
      ) {
        return Result::Err(Error::with_message(
          ErrorKind::WrongOwner,
          "value belongs to a different LLVM module",
        ));
      }
      if index < required_count {
        let argument_type = match ffi::raw_value_type(argument.raw_handle()) {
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
        if argument_type as usize != parameter_type as usize {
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
    let mut raw_arguments: Vec<ffi::LLVMValueRef> = match Vec::<ffi::LLVMValueRef>::try_with_capacity(provided_count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    index = 0usize;
    while index < provided_count {
      raw_arguments.push(arguments[index].raw_handle());
      index += 1usize;
    }
    let raw = match ffi::raw_build_call(
      self.raw_handle(),
      raw_function_type,
      function.raw_handle(),
      raw_arguments.as_mut_ptr(),
      provided_count,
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
