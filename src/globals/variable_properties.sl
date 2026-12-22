//! Global-variable properties, initializers, and validated deletion.

module globals;

use enums::DLLStorageClass;
use enums::Linkage;
use enums::ThreadLocalMode;
use enums::UnnamedAddr;
use enums::Visibility;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use types::Type;
use values::Value;

impl<'m, 'ctx> GlobalVariable<'m, 'ctx> {
  /// Returns the linkage of this global variable.
  public func linkage(self: *GlobalVariable<'m, 'ctx>) -> Result<Linkage, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_linkage((*self).raw)
  }

  /// Sets the linkage of this global variable.
  public func set_linkage(
    self: *GlobalVariable<'m, 'ctx>,
    linkage: Linkage,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    set_linkage((*self).raw, linkage)
  }

  /// Returns the visibility of this global variable.
  public func visibility(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<Visibility, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_visibility((*self).raw)
  }

  /// Sets the visibility of this global variable.
  public func set_visibility(
    self: *GlobalVariable<'m, 'ctx>,
    visibility: Visibility,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    set_visibility((*self).raw, visibility)
  }

  /// Returns the DLL storage class of this global variable.
  public func dll_storage_class(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<DLLStorageClass, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_dll_storage_class((*self).raw)
  }

  /// Sets the DLL storage class of this global variable.
  public func set_dll_storage_class(
    self: *GlobalVariable<'m, 'ctx>,
    storage_class: DLLStorageClass,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    set_dll_storage_class((*self).raw, storage_class)
  }

  /// Returns the unnamed-address mode of this global variable.
  public func unnamed_address(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<UnnamedAddr, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_unnamed_address((*self).raw)
  }

  /// Sets the unnamed-address mode of this global variable.
  public func set_unnamed_address(
    self: *GlobalVariable<'m, 'ctx>,
    unnamed_address: UnnamedAddr,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    set_unnamed_address((*self).raw, unnamed_address)
  }

  /// Returns the preferred alignment in bytes; zero means default.
  public func alignment(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<u32, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_alignment((*self).raw)
  }

  /// Sets the preferred alignment in bytes; zero clears the explicit value.
  public func set_alignment(
    self: *GlobalVariable<'m, 'ctx>,
    bytes: u32,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    set_alignment((*self).raw, bytes)
  }

  /// Returns the section name, or an empty string when unset.
  public func section(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_section((*self).raw)
  }

  /// Sets the section name; an empty string clears it.
  public func set_section(
    self: *GlobalVariable<'m, 'ctx>,
    section: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    set_section((*self).raw, section)
  }

  /// Returns the name of this global variable.
  public func name(self: *GlobalVariable<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the name of this global variable.
  public func set_name(
    self: *GlobalVariable<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Returns the element type of this global variable.
  public func value_type(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_global_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Returns the address space of this global variable's pointer type.
  public func address_space(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<u32, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_pointer(raw_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "global variable value is not a pointer",
      ));
    }
    ffi::raw_pointer_address_space(raw_type)
  }

  /// Reports whether this global variable is a declaration (no initializer).
  public func is_declaration(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_global_is_declaration((*self).raw)
  }

  /// Reports whether this global variable is constant.
  public func is_constant(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_is_global_constant((*self).raw)
  }

  /// Sets whether this global variable is constant.
  public func set_constant(
    self: *GlobalVariable<'m, 'ctx>,
    is_constant: bool,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_global_constant((*self).raw, is_constant)
  }

  /// Reports whether this global variable is thread-local.
  public func is_thread_local(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_is_thread_local((*self).raw)
  }

  /// Returns the thread-local mode of this global variable.
  public func thread_local_mode(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<ThreadLocalMode, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_get_thread_local_mode((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(ThreadLocalMode::from_code(code))
  }

  /// Sets the thread-local mode of this global variable.
  public func set_thread_local_mode(
    self: *GlobalVariable<'m, 'ctx>,
    mode: ThreadLocalMode,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match mode.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_set_thread_local_mode((*self).raw, code)
  }

  /// Reports whether this global variable is externally initialized.
  public func is_externally_initialized(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_is_externally_initialized((*self).raw)
  }

  /// Sets whether this global variable is externally initialized.
  public func set_externally_initialized(
    self: *GlobalVariable<'m, 'ctx>,
    is_externally_initialized: bool,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_externally_initialized(
      (*self).raw,
      is_externally_initialized,
    )
  }

  /// Returns the initializer, or `Option::None` for a declaration.
  public func initializer(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<Option<Value<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_get_initializer((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Value::from_raw(value, (*self).owner, (*self).context) {
          Result::Ok(initializer) => Result::Ok(Option::Some(initializer)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Sets the constant initializer of this global variable.
  ///
  /// The initializer must be a constant in the module's context with exactly
  /// this global variable's value type. A module-owned initializer must belong
  /// to this module. Rejected values return a typed error before LLVM is
  /// called.
  public func set_initializer(
    self: *GlobalVariable<'m, 'ctx>,
    initializer: Value<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match initializer.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match ffi::require_module_operand(raw, (*self).owner.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::raw_value_is_constant(raw) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "initializer must be a constant",
      ));
    }
    let global_type = match ffi::raw_global_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let initializer_type = match ffi::raw_value_type(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if global_type as usize != initializer_type as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "initializer type does not match global variable type",
      ));
    }
    ffi::raw_set_initializer((*self).raw, raw)
  }

  /// Clears the initializer, turning this global variable into a declaration.
  public func clear_initializer(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_clear_initializer((*self).raw)
  }

  /// Returns the comdat attached to this global variable, or `Option::None`.
  public func comdat(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<Option<Comdat<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_get_comdat((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Comdat::from_raw(value, (*self).owner) {
          Result::Ok(comdat) => Result::Ok(Option::Some(comdat)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Attaches `comdat` to this global variable.
  public func set_comdat(
    self: *GlobalVariable<'m, 'ctx>,
    comdat: Comdat<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if comdat.raw_owner_module().raw_handle() as usize
      != (*self).owner.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "comdat belongs to a different LLVM module",
      ));
    }
    ffi::raw_set_comdat((*self).raw, comdat.raw_handle())
  }

  /// Clears the comdat attached to this global variable.
  public func clear_comdat(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_clear_comdat((*self).raw)
  }

  /// Deletes this global variable when it has no uses.
  ///
  /// A used global variable returns `ErrorKind::InvalidArgument` with
  /// `global variable is still used` and remains unchanged. On success every
  /// global-value handle in the module becomes stale.
  public func delete(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_delete_global((*self).raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).owner.bump_global_epoch();
    Result::Ok(())
  }

  /// Reports whether both handles name the same global variable.
  public func is_same(
    self: *GlobalVariable<'m, 'ctx>,
    other: GlobalVariable<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
