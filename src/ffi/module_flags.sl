//! Internal module flag copy, query, and mutation wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// One copied module flag entry with its LLVM metadata handle.
struct RawModuleFlag {
  internal behavior: u32,
  internal key: String,
  internal value: LLVMMetadataRef,
}

func copy_module_flags(
  entries: LLVMModuleFlagEntryPtr,
  count: usize,
) -> Result<Vec<RawModuleFlag>, Error> {
  let mut flags = match Vec::<RawModuleFlag>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    // The entry array is live and `index` is within `count`.
    let behavior = unsafe {
      LLVMModuleFlagEntriesGetFlagBehavior(entries, index as c_uint)
    } as u32;
    let mut key_length: size_t = 0usize;
    // The entry array is live; LLVM returns the exact key byte length.
    let key_pointer = unsafe {
      LLVMModuleFlagEntriesGetKey(
        entries,
        index as c_uint,
        &mut key_length as *raw mut size_t,
      )
    };
    let key = match copy_c_string_length(key_pointer, key_length) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    // The entry array is live; entry metadata belongs to the module context.
    let value = unsafe {
      LLVMModuleFlagEntriesGetMetadata(entries, index as c_uint)
    };
    if value.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    flags.push(RawModuleFlag {
      behavior: behavior,
      key: key,
      value: value,
    });
    index += 1usize;
  }
  Result::Ok(flags)
}

/// Copies all module flag entries of `module` in module order.
internal func raw_module_flags(
  module: LLVMModuleRef,
) -> Result<Vec<RawModuleFlag>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let mut count: size_t = 0usize;
  // The module is live and the out-parameter receives the entry count.
  let entries = unsafe {
    LLVMCopyModuleFlagsMetadata(module, &mut count as *raw mut size_t)
  };
  let total = count as usize;
  if entries.is_null() {
    if total == 0usize {
      return Result::Ok(Vec::<RawModuleFlag>::new());
    }
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let result: Result<Vec<RawModuleFlag>, Error> = if total > MAX_CONSTANT_COUNT {
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many module flags",
    ))
  } else {
    copy_module_flags(entries, total)
  };
  // The entry array is owned by this function and disposed exactly once.
  unsafe { LLVMDisposeModuleFlagsMetadata(entries); }
  result
}

/// Returns one module flag metadata value, or `None` when the key is absent.
internal func raw_module_flag(
  module: LLVMModuleRef,
  key: *str,
) -> Result<Option<LLVMMetadataRef>, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_key = match metadata_name_c_string(key, "module flag key") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and `c_key` carries the exact key length.
  let value = unsafe {
    LLVMGetModuleFlag(module, c_key.as_c_char_ptr(), c_key.len() as size_t)
  };
  if value.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(value))
}

/// Adds a module flag with a validated behavior code.
internal func raw_add_module_flag(
  module: LLVMModuleRef,
  behavior: u32,
  key: *str,
  value: LLVMMetadataRef,
) -> Result<(), Error> {
  if module.is_null() || value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if behavior > 5u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "module flag behavior code is not supported",
    ));
  }
  let c_key = match metadata_name_c_string(key, "module flag key") {
    Result::Ok(copy) => copy,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if (behavior == 4u32 || behavior == 5u32)
    && !metadata_kind_is_mdnode(raw_metadata_kind(value))
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "append module flag value must be an MDNode",
    ));
  }
  // The module is live, `c_key` carries the exact key length, and `value` is
  // a live metadata handle owned by the module context.
  unsafe {
    LLVMAddModuleFlag(
      module,
      behavior as LLVMModuleFlagBehavior,
      c_key.as_c_char_ptr(),
      c_key.len() as size_t,
      value,
    );
  }
  Result::Ok(())
}
