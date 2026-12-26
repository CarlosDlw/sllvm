//! Function-level global-value properties, calling convention, GC name,
//! personality, and comdat.

module functions;

use enums::CallingConv;
use enums::DLLStorageClass;
use enums::Linkage;
use enums::UnnamedAddr;
use enums::Visibility;
use error::Error;
use error::ErrorKind;
use globals::Comdat;
use std::result::Result;
use std::string::String;
use values::FunctionValue;

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Returns the linkage of this function.
  public func linkage(self: *Function<'m, 'ctx>) -> Result<Linkage, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::get_linkage((*self).raw)
  }

  /// Sets the linkage of this function.
  public func set_linkage(
    self: *Function<'m, 'ctx>,
    linkage: Linkage,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::set_linkage((*self).raw, linkage)
  }

  /// Returns the visibility of this function.
  public func visibility(
    self: *Function<'m, 'ctx>,
  ) -> Result<Visibility, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::get_visibility((*self).raw)
  }

  /// Sets the visibility of this function.
  public func set_visibility(
    self: *Function<'m, 'ctx>,
    visibility: Visibility,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::set_visibility((*self).raw, visibility)
  }

  /// Returns the DLL storage class of this function.
  public func dll_storage_class(
    self: *Function<'m, 'ctx>,
  ) -> Result<DLLStorageClass, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::get_dll_storage_class((*self).raw)
  }

  /// Sets the DLL storage class of this function.
  public func set_dll_storage_class(
    self: *Function<'m, 'ctx>,
    storage_class: DLLStorageClass,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::set_dll_storage_class((*self).raw, storage_class)
  }

  /// Returns the unnamed-address mode of this function.
  public func unnamed_address(
    self: *Function<'m, 'ctx>,
  ) -> Result<UnnamedAddr, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::get_unnamed_address((*self).raw)
  }

  /// Sets the unnamed-address mode of this function.
  public func set_unnamed_address(
    self: *Function<'m, 'ctx>,
    unnamed_address: UnnamedAddr,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::set_unnamed_address((*self).raw, unnamed_address)
  }

  /// Returns the preferred alignment in bytes; zero means default.
  public func alignment(
    self: *Function<'m, 'ctx>,
  ) -> Result<u32, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::get_alignment((*self).raw)
  }

  /// Sets the preferred alignment in bytes; zero clears the explicit value.
  public func set_alignment(
    self: *Function<'m, 'ctx>,
    bytes: u32,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::set_alignment((*self).raw, bytes)
  }

  /// Returns the section name, or an empty string when unset.
  public func section(
    self: *Function<'m, 'ctx>,
  ) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::get_section((*self).raw)
  }

  /// Sets the section name; an empty string clears it.
  public func set_section(
    self: *Function<'m, 'ctx>,
    section: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    globals::set_section((*self).raw, section)
  }

  /// Returns the calling convention of this function.
  public func calling_convention(
    self: *Function<'m, 'ctx>,
  ) -> Result<CallingConv, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_get_calling_convention((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(CallingConv::from_code(code))
  }

  /// Sets the calling convention of this function.
  public func set_calling_convention(
    self: *Function<'m, 'ctx>,
    calling_convention: CallingConv,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match calling_convention.to_llvm_code() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_set_calling_convention((*self).raw, code)
  }

  /// Returns the garbage-collector strategy name, or an empty string.
  public func gc_name(
    self: *Function<'m, 'ctx>,
  ) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_gc_name((*self).raw)
  }

  /// Sets the garbage-collector strategy name; an empty string clears it.
  public func set_gc_name(
    self: *Function<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_gc_name((*self).raw, name)
  }

  /// Returns the personality function, or `Option::None`.
  public func personality(
    self: *Function<'m, 'ctx>,
  ) -> Result<Option<FunctionValue<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_get_personality((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        Result::Ok(Option::Some(FunctionValue::from_raw(
          value,
          (*self).raw_module(),
          (*self).raw_context_owner(),
          (*self).raw_module().global_epoch(),
        )))
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Sets the personality function.
  ///
  /// The personality function must belong to this module; another module's
  /// function returns `ErrorKind::WrongOwner` with
  /// `personality function belongs to a different LLVM module` and leaves the
  /// current personality unchanged. A stale function or personality handle
  /// returns `ErrorKind::InvalidArgument` before LLVM is called.
  public func set_personality(
    self: *Function<'m, 'ctx>,
    personality: FunctionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match personality.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if personality.raw_owner_module().raw_handle() as usize
      != (*self).raw_module().raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "personality function belongs to a different LLVM module",
      ));
    }
    ffi::raw_set_personality((*self).raw, personality.raw_handle())
  }

  /// Clears the personality function.
  public func clear_personality(
    self: *Function<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_clear_personality((*self).raw)
  }

  /// Returns the comdat attached to this function, or `Option::None`.
  public func comdat(
    self: *Function<'m, 'ctx>,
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
        match Comdat::from_raw(value, (*self).raw_module()) {
          Result::Ok(comdat) => Result::Ok(Option::Some(comdat)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Attaches `comdat` to this function.
  public func set_comdat(
    self: *Function<'m, 'ctx>,
    comdat: Comdat<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match comdat.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if comdat.raw_owner_module().raw_handle() as usize
      != (*self).raw_module().raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "comdat belongs to a different LLVM module",
      ));
    }
    ffi::raw_set_comdat((*self).raw, comdat.raw_handle())
  }

  /// Clears the comdat attached to this function.
  public func clear_comdat(
    self: *Function<'m, 'ctx>,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_clear_comdat((*self).raw)
  }

  /// Adds a target-dependent function attribute.
  ///
  /// Common names include `target-cpu`, `target-features`, `target-abi`, and
  /// `tune-cpu`. An empty value is allowed and produces a boolean attribute.
  /// A handle whose module global-value epoch changed returns
  /// `ErrorKind::InvalidArgument` with `function is no longer valid`; an
  /// empty name returns `InvalidArgument` with
  /// `target-dependent attribute name must not be empty`; an interior zero
  /// byte in the name or value returns `ErrorKind::NulInString` before LLVM is
  /// called.
  public func add_target_dependent_attr(
    self: *Function<'m, 'ctx>,
    name: *str,
    value: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_add_target_dependent_function_attr(
      (*self).raw,
      name,
      value,
    )
  }
}
