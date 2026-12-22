//! Global-alias properties and validated target updates.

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
use values::Value;

impl<'m, 'ctx> GlobalAlias<'m, 'ctx> {
  /// Returns the linkage of this alias.
  public func linkage(self: *GlobalAlias<'m, 'ctx>) -> Result<Linkage, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_linkage((*self).raw)
  }

  /// Sets the linkage of this alias.
  public func set_linkage(
    self: *GlobalAlias<'m, 'ctx>,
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

  /// Returns the visibility of this alias.
  public func visibility(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> Result<Visibility, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_visibility((*self).raw)
  }

  /// Sets the visibility of this alias.
  public func set_visibility(
    self: *GlobalAlias<'m, 'ctx>,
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

  /// Returns the DLL storage class of this alias.
  public func dll_storage_class(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> Result<DLLStorageClass, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_dll_storage_class((*self).raw)
  }

  /// Sets the DLL storage class of this alias.
  public func set_dll_storage_class(
    self: *GlobalAlias<'m, 'ctx>,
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

  /// Returns the unnamed-address mode of this alias.
  public func unnamed_address(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> Result<UnnamedAddr, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    get_unnamed_address((*self).raw)
  }

  /// Sets the unnamed-address mode of this alias.
  public func set_unnamed_address(
    self: *GlobalAlias<'m, 'ctx>,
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

  /// Returns the name of this alias.
  public func name(self: *GlobalAlias<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the name of this alias.
  public func set_name(
    self: *GlobalAlias<'m, 'ctx>,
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

  /// Returns the aliased value type.
  public func value_type(
    self: *GlobalAlias<'m, 'ctx>,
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

  /// Returns the address space of this alias's pointer type.
  public func address_space(
    self: *GlobalAlias<'m, 'ctx>,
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
        "alias value is not a pointer",
      ));
    }
    ffi::raw_pointer_address_space(raw_type)
  }

  /// Reports whether this alias is a declaration.
  public func is_declaration(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> Result<bool, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_global_is_declaration((*self).raw)
  }

  /// Returns the current aliasee, or `Option::None`.
  public func aliasee(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> Result<Option<Value<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_alias_aliasee((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Value::from_raw(value, (*self).owner, (*self).context) {
          Result::Ok(target) => Result::Ok(Option::Some(target)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Replaces the aliasee.
  ///
  /// The target must be a constant pointer in the alias address space. A
  /// module-owned target must belong to this module; a wrong context returns
  /// `ErrorKind::WrongOwner`. Invalid targets return
  /// `ErrorKind::InvalidArgument` before LLVM is called.
  public func set_aliasee(
    self: *GlobalAlias<'m, 'ctx>,
    aliasee: Value<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match aliasee.raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_set_alias_aliasee((*self).raw, raw)
  }

  /// Reports whether both handles name the same alias.
  public func is_same(
    self: *GlobalAlias<'m, 'ctx>,
    other: GlobalAlias<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
