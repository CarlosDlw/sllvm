//! Module debug state: debug-info metadata versions, DWARF version module
//! flags, and debug-info stripping.

module debug;

use enums::ModuleFlagBehavior;
use error::Error;
use error::ErrorKind;
use metadata::Metadata;
use modules::Module;
use std::result::Result;

/// The debug metadata version defined by the LLVM 23.1 baseline.
public const DEBUG_METADATA_VERSION: u32 = 3u32;

/// Returns the debug metadata version defined by the loaded LLVM library.
public func debug_metadata_version() -> u32 {
  ffi::raw_debug_metadata_version()
}

func debug_module_flag_u32<'ctx>(
  metadata: Metadata<'ctx>,
) -> Result<u32, Error> {
  let value = match metadata.as_value() {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let text = match value.print_to_string() {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let parsed = match debug_parse_constant_i64(text.as_str()) {
    Result::Ok(item) => item,
    Result::Err(_) => {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "module flag value is not an i32 constant",
      ));
    }
  };
  if parsed < 0i64 || parsed > 4294967295i64 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "module flag value is not an i32 constant",
    ));
  }
  Result::Ok(parsed as u32)
}

func debug_module_i32_metadata<'ctx>(
  module: *mut Module<'ctx>,
  value: u32,
) -> Result<Metadata<'ctx>, Error> {
  let context = (*module).context();
  let raw_context = (*module).raw_context();
  let int_type = match ffi::raw_integer_type(raw_context, 32u32) {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let constant = match ffi::raw_const_int(
    raw_context,
    int_type,
    value as u64,
    false,
  ) {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let raw_metadata = match ffi::raw_constant_as_metadata(raw_context, constant) {
    Result::Ok(item) => item,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Metadata::from_raw(raw_metadata, context)
}

impl<'ctx> Module<'ctx> {
  /// Returns the module's debug-info metadata version, or zero when the module
  /// has no `Debug Info Version` module flag.
  public func debug_metadata_version(self: *Module<'ctx>) -> Result<u32, Error> {
    ffi::raw_module_debug_metadata_version(self.raw_handle())
  }

  /// Returns the `Debug Info Version` module flag, if present.
  public func debug_info_version(
    self: *Module<'ctx>,
  ) -> Result<Option<u32>, Error> {
    let metadata = match self.module_flag("Debug Info Version") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match metadata {
      Option::None => Result::Ok(Option::None),
      Option::Some(value) => {
        let version = match debug_module_flag_u32(value) {
          Result::Ok(item) => item,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(version))
      }
    }
  }

  /// Sets the `Debug Info Version` module flag.
  ///
  /// The version must match the loaded LLVM debug metadata version; otherwise
  /// this returns `ErrorKind::InvalidArgument` with
  /// `debug info version must match LLVM debug metadata version`. Setting the
  /// same version again is a no-op; a different already-present version
  /// returns `ErrorKind::InvalidArgument` with
  /// `module debug info version is already set`.
  public func set_debug_info_version(
    self: *mut Module<'ctx>,
    version: u32,
  ) -> Result<(), Error> {
    if version != ffi::raw_debug_metadata_version() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug info version must match LLVM debug metadata version",
      ));
    }
    let existing = match self.debug_info_version() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match existing {
      Option::Some(value) => {
        if value == version {
          return Result::Ok(());
        }
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "module debug info version is already set",
        ));
      }
      Option::None => {}
    }
    let metadata = match debug_module_i32_metadata(self, version) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    self.add_module_flag(
      ModuleFlagBehavior::Warning,
      "Debug Info Version",
      metadata,
    )
  }

  /// Returns the `Dwarf Version` module flag, if present.
  public func dwarf_version(self: *Module<'ctx>) -> Result<Option<u32>, Error> {
    let metadata = match self.module_flag("Dwarf Version") {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match metadata {
      Option::None => Result::Ok(Option::None),
      Option::Some(value) => {
        let version = match debug_module_flag_u32(value) {
          Result::Ok(item) => item,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        Result::Ok(Option::Some(version))
      }
    }
  }

  /// Sets the `Dwarf Version` module flag.
  ///
  /// `version` must be greater than zero; zero returns
  /// `ErrorKind::InvalidArgument` with
  /// `DWARF version must be greater than zero`. Setting the same version again
  /// is a no-op; a different already-present version returns
  /// `ErrorKind::InvalidArgument` with `module DWARF version is already set`.
  public func set_dwarf_version(
    self: *mut Module<'ctx>,
    version: u32,
  ) -> Result<(), Error> {
    if version == 0u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "DWARF version must be greater than zero",
      ));
    }
    let existing = match self.dwarf_version() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match existing {
      Option::Some(value) => {
        if value == version {
          return Result::Ok(());
        }
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "module DWARF version is already set",
        ));
      }
      Option::None => {}
    }
    let metadata = match debug_module_i32_metadata(self, version) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    self.add_module_flag(
      ModuleFlagBehavior::Override,
      "Dwarf Version",
      metadata,
    )
  }

  /// Strips debug information from the module and reports whether it changed.
  public func strip_debug_info(
    self: *mut Module<'ctx>,
  ) -> Result<bool, Error> {
    ffi::raw_strip_module_debug_info(self.raw_handle())
  }
}
