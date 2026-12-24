//! Atomic instruction builders for [`Builder`].
//!
//! Orderings, operations, operand types, and scopes are validated before LLVM
//! is called.

module builder;

use enums::AtomicOrdering;
use enums::AtomicRMWBinOp;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use values::InstructionValue;
use values::PointerValue;
use values::Value;

func require_fence_ordering(ordering: AtomicOrdering) -> Result<u32, Error> {
  let code = match ordering.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code != 4u32 && code != 5u32 && code != 6u32 && code != 7u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "fence ordering must be acquire, release, acquire-release, or sequentially consistent",
    ));
  }
  Result::Ok(code)
}

func require_atomic_rmw_ordering(ordering: AtomicOrdering) -> Result<u32, Error> {
  let code = match ordering.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "atomicrmw ordering cannot be not atomic",
    ));
  }
  if code == 1u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "atomicrmw ordering cannot be unordered",
    ));
  }
  Result::Ok(code)
}

func require_atomic_rmw_value_type(
  operation: AtomicRMWBinOp,
  value_type: ffi::LLVMTypeRef,
) -> Result<(), Error> {
  let code = match operation.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code == 0u32 {
    if !ffi::type_is_integer(value_type)
      && !ffi::type_is_floating(value_type)
      && !ffi::type_is_pointer(value_type)
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "atomicrmw xchg value must be an integer, floating-point, or pointer value",
      ));
    }
    return Result::Ok(());
  }
  if code >= 11u32 && code <= 14u32 || code >= 19u32 && code <= 22u32 {
    if !ffi::type_is_floating(value_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "floating-point atomicrmw requires a floating-point value",
      ));
    }
    return Result::Ok(());
  }
  if !ffi::type_is_integer(value_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer atomicrmw requires an integer value",
    ));
  }
  Result::Ok(())
}

func require_cmpxchg_success_ordering(
  ordering: AtomicOrdering,
) -> Result<u32, Error> {
  let code = match ordering.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code != 2u32 && code != 4u32 && code != 5u32 && code != 6u32 && code != 7u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "cmpxchg success ordering must be monotonic, acquire, release, acquire-release, or sequentially consistent",
    ));
  }
  Result::Ok(code)
}

func require_cmpxchg_failure_ordering(
  success_code: u32,
  ordering: AtomicOrdering,
) -> Result<u32, Error> {
  let code = match ordering.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if code == 5u32 || code == 6u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "cmpxchg failure ordering cannot be release or acquire-release",
    ));
  }
  if code != 2u32 && code != 4u32 && code != 7u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "cmpxchg failure ordering must be monotonic, acquire, or sequentially consistent",
    ));
  }
  let allowed = if code == 7u32 {
    success_code == 7u32
  } else if code == 4u32 {
    success_code == 4u32 || success_code == 6u32 || success_code == 7u32
  } else {
    true
  };
  if !allowed {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "cmpxchg failure ordering cannot be stronger than success ordering",
    ));
  }
  Result::Ok(code)
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds a `fence` instruction.
  ///
  /// `ordering` must be acquire, release, acquire-release, or sequentially
  /// consistent. `sync_scope` 1 selects the system scope and 0 selects
  /// single-thread scope.
  public func build_fence<'b>(
    self: *'b Builder<'m, 'ctx>,
    ordering: AtomicOrdering,
    sync_scope: u32,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if name.len() != 0usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "void fence cannot have a name",
      ));
    }
    let ordering_code = match require_fence_ordering(ordering) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_fence_sync_scope(
      self.raw_handle(),
      ordering_code,
      sync_scope,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `atomicrmw` instruction.
  ///
  /// The pointer must be a scalar pointer and the value must match the
  /// operation category: integer, floating-point, or pointer. Ordering cannot
  /// be not atomic. `sync_scope` 1 selects the system scope and 0 selects
  /// single-thread scope.
  public func build_atomic_rmw<'b>(
    self: *'b Builder<'m, 'ctx>,
    operation: AtomicRMWBinOp,
    pointer: PointerValue<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    ordering: AtomicOrdering,
    sync_scope: u32,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let operation_code = match operation.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let ordering_code = match require_atomic_rmw_ordering(ordering) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_pointer = match require_pointer_handle(self, pointer) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let operand = match require_value_operand(self, value) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match require_atomic_rmw_value_type(operation, operand.1) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_atomic_rmw_sync_scope(
      self.raw_handle(),
      operation_code,
      raw_pointer,
      operand.0,
      ordering_code,
      sync_scope,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `atomic cmpxchg` instruction.
  ///
  /// The pointer must be a scalar pointer. `expected` and `replacement` must
  /// have the same integer or pointer type. The failure ordering must be
  /// monotonic, acquire, or sequentially consistent and cannot be stronger
  /// than the success ordering.
  public func build_atomic_cmpxchg<'b>(
    self: *'b Builder<'m, 'ctx>,
    pointer: PointerValue<'m, 'ctx>,
    expected: Value<'m, 'ctx>,
    replacement: Value<'m, 'ctx>,
    success_ordering: AtomicOrdering,
    failure_ordering: AtomicOrdering,
    options: AtomicCmpXchgOptions,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if name.len() != 0usize {
      match ffi::to_c_string(name) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
    }
    let success_code = match require_cmpxchg_success_ordering(success_ordering) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let failure_code = match require_cmpxchg_failure_ordering(
      success_code,
      failure_ordering,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_pointer = match require_pointer_handle(self, pointer) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let expected_operand = match require_value_operand(self, expected) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let replacement_operand = match require_value_operand(self, replacement) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if expected_operand.1 as usize != replacement_operand.1 as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "cmpxchg replacement type does not match expected type",
      ));
    }
    if !ffi::type_is_integer(expected_operand.1)
      && !ffi::type_is_pointer(expected_operand.1)
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "cmpxchg values must be integers or pointers",
      ));
    }
    let raw = match ffi::raw_build_atomic_cmpxchg_sync_scope(
      self.raw_handle(),
      raw_pointer,
      expected_operand.0,
      replacement_operand.0,
      success_code,
      failure_code,
      options.sync_scope,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match ffi::raw_set_weak(raw, options.weak) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if name.len() != 0usize {
      match ffi::raw_set_value_name(raw, name) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
    }
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
