//! Global-IFunc properties, resolvers, and validated deletion.

module globals;

use enums::DLLStorageClass;
use enums::Linkage;
use enums::UnnamedAddr;
use enums::Visibility;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use types::Type;
use values::FunctionValue;

impl<'m, 'ctx> GlobalIFunc<'m, 'ctx> {
  /// Returns the linkage of this IFunc.
  public func linkage(self: *GlobalIFunc<'m, 'ctx>) -> Result<Linkage, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_linkage((*self).raw)
  }

  /// Sets the linkage of this IFunc.
  public func set_linkage(
    self: *GlobalIFunc<'m, 'ctx>,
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

  /// Returns the visibility of this IFunc.
  public func visibility(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> Result<Visibility, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_visibility((*self).raw)
  }

  /// Sets the visibility of this IFunc.
  public func set_visibility(
    self: *GlobalIFunc<'m, 'ctx>,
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

  /// Returns the DLL storage class of this IFunc.
  public func dll_storage_class(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> Result<DLLStorageClass, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_dll_storage_class((*self).raw)
  }

  /// Sets the DLL storage class of this IFunc.
  public func set_dll_storage_class(
    self: *GlobalIFunc<'m, 'ctx>,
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

  /// Returns the unnamed-address mode of this IFunc.
  public func unnamed_address(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> Result<UnnamedAddr, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_unnamed_address((*self).raw)
  }

  /// Sets the unnamed-address mode of this IFunc.
  public func set_unnamed_address(
    self: *GlobalIFunc<'m, 'ctx>,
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

  /// Returns the name of this IFunc.
  public func name(self: *GlobalIFunc<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the name of this IFunc.
  public func set_name(
    self: *GlobalIFunc<'m, 'ctx>,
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

  /// Returns the IFunc value type.
  public func value_type(
    self: *GlobalIFunc<'m, 'ctx>,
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

  /// Returns the address space of this IFunc's pointer type.
  public func address_space(
    self: *GlobalIFunc<'m, 'ctx>,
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
        "ifunc value is not a pointer",
      ));
    }
    ffi::raw_pointer_address_space(raw_type)
  }

  /// Reports whether this IFunc is a declaration.
  public func is_declaration(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_global_is_declaration((*self).raw)
  }

  /// Returns the resolver function of this IFunc.
  public func resolver(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> Result<FunctionValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_ifunc_resolver((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(FunctionValue::from_raw(
      raw,
      (*self).owner,
      (*self).context,
      (*self).owner.global_epoch(),
    ))
  }

  /// Replaces the resolver function of this IFunc.
  ///
  /// The resolver must be a function in this module returning a pointer in
  /// the IFunc address space. A resolver from another module returns
  /// `ErrorKind::WrongOwner`; an invalid resolver returns
  /// `ErrorKind::InvalidArgument` before LLVM is called.
  public func set_resolver(
    self: *GlobalIFunc<'m, 'ctx>,
    resolver: FunctionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if resolver.raw_owner_module().raw_handle() as usize
      != (*self).owner.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "resolver belongs to a different LLVM module",
      ));
    }
    ffi::raw_set_ifunc_resolver((*self).raw, resolver.raw_handle())
  }

  /// Deletes this IFunc when it has no uses.
  ///
  /// A used IFunc returns `ErrorKind::InvalidArgument` with
  /// `global ifunc is still used` and remains unchanged. On success every
  /// global-value handle in the module becomes stale.
  public func delete(self: *GlobalIFunc<'m, 'ctx>) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_erase_ifunc((*self).raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).owner.bump_global_epoch();
    Result::Ok(())
  }

  /// Reports whether both handles name the same IFunc.
  public func is_same(
    self: *GlobalIFunc<'m, 'ctx>,
    other: GlobalIFunc<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
