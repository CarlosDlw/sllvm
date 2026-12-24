//! Module flags and typed module flag behaviors.

module metadata;

use context::Context;
use enums::ModuleFlagBehavior;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// One module flag entry returned by [`Module::module_flags`].
public struct ModuleFlag<'ctx> {
  /// The linking behavior of the flag.
  public behavior: ModuleFlagBehavior,
  /// The flag key, owned by this value.
  public key: String,
  raw_value: ffi::LLVMMetadataRef,
  context: *'ctx Context,
}

impl<'ctx> ModuleFlag<'ctx> {
  /// Returns the flag metadata value.
  public func value(self: *ModuleFlag<'ctx>) -> Result<Metadata<'ctx>, Error> {
    Metadata::from_raw((*self).raw_value, (*self).context)
  }
}

impl<'ctx> Module<'ctx> {
  /// Adds a module flag to this module.
  ///
  /// `key` must be non-empty, must not start with `!`, and must have no
  /// interior zero byte; an empty key returns `ErrorKind::InvalidArgument`
  /// with `module flag key must not be empty`, a leading `!` returns
  /// `ErrorKind::InvalidArgument` with
  /// `module flag key must not start with '!'`, and an interior zero returns
  /// `ErrorKind::NulInString`. Adding a key that already exists appends
  /// another entry, matching LLVM. `value` must belong to this module's
  /// context; a foreign context returns `ErrorKind::WrongOwner`. `Append` and
  /// `AppendUnique` require an MDNode value and otherwise return
  /// `ErrorKind::InvalidArgument` with
  /// `append module flag value must be an MDNode`. Unknown behavior codes
  /// return `ErrorKind::InvalidArgument` with
  /// `module flag behavior code is not supported`.
  public func add_module_flag(
    self: *mut Module<'ctx>,
    behavior: ModuleFlagBehavior,
    key: *str,
    value: Metadata<'ctx>,
  ) -> Result<(), Error> {
    let context: *'ctx Context = (*self).owner;
    let behavior_code = match behavior.to_llvm_code() {
      Result::Ok(code) => code,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match require_metadata_context(context, value) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match behavior {
      ModuleFlagBehavior::Append => {
        if !metadata_is_node(value) {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "append module flag value must be an MDNode",
          ));
        }
      }
      ModuleFlagBehavior::AppendUnique => {
        if !metadata_is_node(value) {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "append module flag value must be an MDNode",
          ));
        }
      }
      _ => {}
    }
    ffi::raw_add_module_flag(
      (*self).raw_handle(),
      behavior_code,
      key,
      value.raw_handle(),
    )
  }

  /// Returns the metadata value of the module flag `key`, or `Option::None`
  /// when the flag is absent. When duplicate keys exist, the first matching
  /// entry is returned.
  ///
  /// The key must be non-empty, must not start with `!`, and must have no
  /// interior zero byte; validation matches [`Module::add_module_flag`].
  public func module_flag(
    self: *Module<'ctx>,
    key: *str,
  ) -> Result<Option<Metadata<'ctx>>, Error> {
    let raw = match ffi::raw_module_flag(self.raw_handle(), key) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => match Metadata::from_raw(
        value,
        (*self).owner,
      ) {
        Result::Ok(metadata) => Result::Ok(Option::Some(metadata)),
        Result::Err(error) => Result::Err(error),
      },
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Copies all module flag entries in module order.
  public func module_flags(
    self: *Module<'ctx>,
  ) -> Result<Vec<ModuleFlag<'ctx>>, Error> {
    let raw_flags = match ffi::raw_module_flags(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raw_flags.len();
    let mut flags = match Vec::<ModuleFlag<'ctx>>::try_with_capacity(count) {
      Result::Ok(items) => items,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let context: *'ctx Context = (*self).owner;
    let mut index = 0usize;
    while index < count {
      let behavior = ModuleFlagBehavior::from_code(raw_flags[index].behavior);
      let key = match String::from_str(raw_flags[index].key.as_str()) {
        Result::Ok(copy) => copy,
        Result::Err(_) => {
          return Result::Err(Error::new(ErrorKind::AllocationFailed));
        }
      };
      flags.push(ModuleFlag {
        behavior: behavior,
        key: key,
        raw_value: raw_flags[index].value,
        context: context,
      });
      index += 1usize;
    }
    Result::Ok(flags)
  }
}
