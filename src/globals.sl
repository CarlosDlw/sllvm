//! LLVM global variables, aliases, IFuncs, and comdats owned by a [`Module`].
//!
//! Each handle is `Copy` and tied to the module region. Deleting a global
//! variable or IFunc advances the module global-value epoch, invalidating every
//! global-value handle created before the deletion; stale handles are rejected
//! before any LLVM pointer is dereferenced.

module globals;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;

/// A borrowed handle to a global variable in a module.
public struct GlobalVariable<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  internal context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for GlobalVariable<'m, 'ctx> {}

impl<'m, 'ctx> Clone for GlobalVariable<'m, 'ctx> {
  func clone(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> GlobalVariable<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> GlobalVariable<'m, 'ctx> {
  /// Wraps a live global-variable handle and captures the module epoch.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<GlobalVariable<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    match ffi::require_global_variable(raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok(GlobalVariable {
      raw: raw,
      owner: owner,
      context: context,
      epoch: owner.global_epoch(),
    })
  }

  /// Rejects a handle whose global value was deleted.
  internal func ensure_current(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "global value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this global variable.
  internal func raw_owner_module(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the context owner pointer of this global variable.
  internal func raw_context_owner(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> *'ctx Context {
    (*self).context
  }

  /// Returns this global variable as a generic [`Value`] handle.
  public func to_value(
    self: *GlobalVariable<'m, 'ctx>,
  ) -> Result<values::Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    values::Value::from_raw(
      (*self).raw,
      (*self).owner,
      (*self).context,
    )
  }
}

/// A borrowed handle to a global alias in a module.
public struct GlobalAlias<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for GlobalAlias<'m, 'ctx> {}

impl<'m, 'ctx> Clone for GlobalAlias<'m, 'ctx> {
  func clone(self: *GlobalAlias<'m, 'ctx>) -> GlobalAlias<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> GlobalAlias<'m, 'ctx> {
  /// Wraps a live global-alias handle and captures the module epoch.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<GlobalAlias<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    match ffi::require_global_alias(raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok(GlobalAlias {
      raw: raw,
      owner: owner,
      context: context,
      epoch: owner.global_epoch(),
    })
  }

  /// Rejects a handle whose global value was deleted.
  internal func ensure_current(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "global value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this alias.
  internal func raw_owner_module(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the context owner pointer of this alias.
  internal func raw_context_owner(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> *'ctx Context {
    (*self).context
  }

  /// Returns this alias as a generic [`Value`] handle.
  public func to_value(
    self: *GlobalAlias<'m, 'ctx>,
  ) -> Result<values::Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    values::Value::from_raw(
      (*self).raw,
      (*self).owner,
      (*self).context,
    )
  }
}

/// A borrowed handle to a global IFunc in a module.
public struct GlobalIFunc<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for GlobalIFunc<'m, 'ctx> {}

impl<'m, 'ctx> Clone for GlobalIFunc<'m, 'ctx> {
  func clone(self: *GlobalIFunc<'m, 'ctx>) -> GlobalIFunc<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> GlobalIFunc<'m, 'ctx> {
  /// Wraps a live global-IFunc handle and captures the module epoch.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<GlobalIFunc<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    match ffi::require_global_ifunc(raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok(GlobalIFunc {
      raw: raw,
      owner: owner,
      context: context,
      epoch: owner.global_epoch(),
    })
  }

  /// Rejects a handle whose global value was deleted.
  internal func ensure_current(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "global value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM value handle for internal operations.
  internal func raw_handle(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this IFunc.
  internal func raw_owner_module(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the context owner pointer of this IFunc.
  internal func raw_context_owner(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> *'ctx Context {
    (*self).context
  }

  /// Returns this IFunc as a generic [`Value`] handle.
  public func to_value(
    self: *GlobalIFunc<'m, 'ctx>,
  ) -> Result<values::Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    values::Value::from_raw(
      (*self).raw,
      (*self).owner,
      (*self).context,
    )
  }
}

/// A borrowed handle to a module-owned comdat.
public struct Comdat<'m, 'ctx> {
  raw: ffi::LLVMComdatRef,
  owner: *'m Module<'ctx>,
  epoch: u64,
}

impl<'m, 'ctx> Copy for Comdat<'m, 'ctx> {}

impl<'m, 'ctx> Clone for Comdat<'m, 'ctx> {
  func clone(self: *Comdat<'m, 'ctx>) -> Comdat<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> Comdat<'m, 'ctx> {
  /// Wraps a live comdat handle owned by `owner`.
  internal func from_raw(
    raw: ffi::LLVMComdatRef,
    owner: *'m Module<'ctx>,
  ) -> Result<Comdat<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    Result::Ok(Comdat {
      raw: raw,
      owner: owner,
      epoch: owner.global_epoch(),
    })
  }

  /// Rejects a comdat handle created before a module global-value epoch
  /// change.
  internal func ensure_current(
    self: *Comdat<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "comdat is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM comdat handle for internal operations.
  internal func raw_handle(self: *Comdat<'m, 'ctx>) -> ffi::LLVMComdatRef {
    (*self).raw
  }

  /// Returns the module that owns this comdat.
  internal func raw_owner_module(
    self: *Comdat<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Reports whether both handles name the same comdat.
  public func is_same(
    self: *Comdat<'m, 'ctx>,
    other: Comdat<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}
