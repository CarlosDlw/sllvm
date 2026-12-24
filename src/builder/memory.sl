//! Stack, heap, load, and store builders for [`Builder`].
//!
//! Every method validates the insertion point, type ownership, operand module,
//! alignment, and atomic orderings before LLVM is called.

module builder;

use error::Error;
use error::ErrorKind;
use globals::GlobalVariable;
use std::result::Result;
use types::Type;
use values::InstructionValue;
use values::IntValue;
use values::PointerValue;
use values::Value;

func apply_load_options(
  raw: ffi::LLVMValueRef,
  options: LoadOptions,
  ordering_code: u32,
) -> Result<(), Error> {
  if options.is_volatile {
    match ffi::raw_set_memory_volatile(raw, true) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if ordering_code != 0u32 {
    match ffi::raw_set_memory_ordering(raw, ordering_code) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_set_atomic_sync_scope(raw, options.sync_scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if options.alignment != 0u32 {
    match ffi::raw_set_instruction_alignment(raw, options.alignment) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  Result::Ok(())
}

func apply_store_options(
  raw: ffi::LLVMValueRef,
  options: StoreOptions,
  ordering_code: u32,
) -> Result<(), Error> {
  if options.is_volatile {
    match ffi::raw_set_memory_volatile(raw, true) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if ordering_code != 0u32 {
    match ffi::raw_set_memory_ordering(raw, ordering_code) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_set_atomic_sync_scope(raw, options.sync_scope) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if options.alignment != 0u32 {
    match ffi::raw_set_instruction_alignment(raw, options.alignment) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  Result::Ok(())
}

func require_array_count<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  count: IntValue<'m, 'ctx>,
) -> Result<ffi::LLVMValueRef, Error> {
  if !same_module(
    builder.raw_module_owner().raw_handle(),
    count.raw_owner_module().raw_handle(),
  ) {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "value belongs to a different LLVM module",
    ));
  }
  Result::Ok(count.raw_handle())
}

func build_load_handle<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  load_type: Type<'ctx>,
  pointer: PointerValue<'m, 'ctx>,
  options: LoadOptions,
  name: *str,
) -> Result<ffi::LLVMValueRef, Error> {
  match builder.ensure_insertable() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_type = match require_sized_type(
    builder,
    load_type,
    "load type must be a sized first-class type",
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw_pointer = match require_pointer_handle(builder, pointer) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let ordering_code = match validate_load_options(options) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw = match ffi::raw_build_load2(
    builder.raw_handle(),
    raw_type,
    raw_pointer,
    name,
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match apply_load_options(raw, options, ordering_code) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(raw)
}

func build_store_handle<'m, 'ctx>(
  builder: *Builder<'m, 'ctx>,
  value: Value<'m, 'ctx>,
  pointer: PointerValue<'m, 'ctx>,
  options: StoreOptions,
) -> Result<ffi::LLVMValueRef, Error> {
  match builder.ensure_insertable() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let operand = match require_value_operand(builder, value) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if !ffi::type_is_valid_function_param(operand.1) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "store value must be a sized first-class type",
    ));
  }
  let raw_pointer = match require_pointer_handle(builder, pointer) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let ordering_code = match validate_store_options(options) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw = match ffi::raw_build_store(
    builder.raw_handle(),
    operand.0,
    raw_pointer,
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match apply_store_options(raw, options, ordering_code) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(raw)
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Allocates one instance of `allocated_type` on the stack.
  ///
  /// The type must belong to the builder's context and be a sized first-class
  /// type. A foreign context returns `ErrorKind::WrongOwner`.
  public func build_alloca<'b>(
    self: *'b Builder<'m, 'ctx>,
    allocated_type: Type<'ctx>,
    name: *str,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match require_sized_type(
      self,
      allocated_type,
      "alloca type must be a sized first-class type",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_alloca(self.raw_handle(), raw_type, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    PointerValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Allocates `count` instances of `allocated_type` on the stack.
  public func build_array_alloca<'b>(
    self: *'b Builder<'m, 'ctx>,
    allocated_type: Type<'ctx>,
    count: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match require_sized_type(
      self,
      allocated_type,
      "alloca type must be a sized first-class type",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_count = match require_array_count(self, count) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_array_alloca(
      self.raw_handle(),
      raw_type,
      raw_count,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    PointerValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Allocates one instance of `allocated_type` on the heap with `malloc`.
  public func build_malloc<'b>(
    self: *'b Builder<'m, 'ctx>,
    allocated_type: Type<'ctx>,
    name: *str,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match require_sized_type(
      self,
      allocated_type,
      "malloc type must be a sized first-class type",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_malloc(self.raw_handle(), raw_type, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    PointerValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Allocates `count` instances of `allocated_type` on the heap.
  public func build_array_malloc<'b>(
    self: *'b Builder<'m, 'ctx>,
    allocated_type: Type<'ctx>,
    count: IntValue<'m, 'ctx>,
    name: *str,
  ) -> Result<PointerValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match require_sized_type(
      self,
      allocated_type,
      "malloc type must be a sized first-class type",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_count = match require_array_count(self, count) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_array_malloc(
      self.raw_handle(),
      raw_type,
      raw_count,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    PointerValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `free` call for `pointer`.
  public func build_free<'b>(
    self: *'b Builder<'m, 'ctx>,
    pointer: PointerValue<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_pointer = match require_pointer_handle(self, pointer) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_free(self.raw_handle(), raw_pointer) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a non-atomic, non-volatile load of `load_type` from `pointer`.
  public func build_load<'b>(
    self: *'b Builder<'m, 'ctx>,
    load_type: Type<'ctx>,
    pointer: PointerValue<'m, 'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let raw = match build_load_handle(
      self,
      load_type,
      pointer,
      LoadOptions::new(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a load of `load_type` from `pointer` with explicit options.
  public func build_load_with_options<'b>(
    self: *'b Builder<'m, 'ctx>,
    load_type: Type<'ctx>,
    pointer: PointerValue<'m, 'ctx>,
    options: LoadOptions,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let raw = match build_load_handle(self, load_type, pointer, options, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a non-atomic, non-volatile store of `value` into `pointer`.
  public func build_store<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    pointer: PointerValue<'m, 'ctx>,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let raw = match build_store_handle(
      self,
      value,
      pointer,
      StoreOptions::new(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a store of `value` into `pointer` with explicit options.
  public func build_store_with_options<'b>(
    self: *'b Builder<'m, 'ctx>,
    value: Value<'m, 'ctx>,
    pointer: PointerValue<'m, 'ctx>,
    options: StoreOptions,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    let raw = match build_store_handle(self, value, pointer, options) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a module-level private global string and returns its variable.
  ///
  /// LLVM appends a NUL byte to `text`. A NUL byte inside either string is
  /// rejected before LLVM is called.
  public func build_global_string<'b>(
    self: *'b Builder<'m, 'ctx>,
    text: *str,
    name: *str,
  ) -> Result<GlobalVariable<'m, 'ctx>, Error> {
    let raw = match ffi::raw_build_global_string(self.raw_handle(), text, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    GlobalVariable::from_raw(raw, (*self).owner, (*self).context)
  }
}
