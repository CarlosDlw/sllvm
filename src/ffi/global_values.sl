//! Internal LLVM global-value property wrappers.
//!
//! These helpers validate handle kinds and copy LLVM strings before calling
//! LLVM. Public handles enforce ownership, epoch validity, and enum values.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// Requires a live global-value handle (function, alias, IFunc, or global).
internal func require_global_value(value: LLVMValueRef) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 5u32 && kind != 6u32 && kind != 7u32 && kind != 8u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a global value",
    ));
  }
  Result::Ok(())
}

/// Requires a live global-object handle (function or global variable).
internal func require_global_object(value: LLVMValueRef) -> Result<(), Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 5u32 && kind != 8u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a global object",
    ));
  }
  Result::Ok(())
}

/// Requires a live global-variable handle.
internal func require_global_variable(global: LLVMValueRef) -> Result<(), Error> {
  if global.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = match raw_value_kind(global) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind != 8u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "value is not a global variable",
    ));
  }
  Result::Ok(())
}

/// Copies an optional LLVM C string; null means an empty string.
func copy_optional_c_string(pointer: *raw c_char) -> Result<String, Error> {
  if pointer.is_null() {
    match String::from_str("") {
      Result::Ok(text) => {
        return Result::Ok(text);
      }
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    }
  }
  copy_c_string(pointer)
}

/// Reports whether `value` currently has any LLVM use.
internal func raw_value_has_uses(value: LLVMValueRef) -> Result<bool, Error> {
  if value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The value is live; LLVM returns null when its use list is empty.
  let first = unsafe { LLVMGetFirstUse(value) };
  Result::Ok(!first.is_null())
}

/// Requires `value` to belong to `module` when it is a module-owned value,
/// and to `module`'s context when it is a context-owned constant.
internal func require_module_operand(
  value: LLVMValueRef,
  module: LLVMModuleRef,
) -> Result<(), Error> {
  if value.is_null() || module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let context = match raw_module_context(module) {
    Result::Ok(raw) => raw,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match require_value_context(value, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let kind = match raw_value_kind(value) {
    Result::Ok(code) => code,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if kind == 5u32 || kind == 6u32 || kind == 7u32 || kind == 8u32 {
    // Module-owned global values report their parent module.
    let parent = unsafe { LLVMGetGlobalParent(value) };
    if parent as usize != module as usize {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "value belongs to a different LLVM module",
      ));
    }
  }
  Result::Ok(())
}

/// Returns the linkage code of `global`.
internal func raw_get_linkage(global: LLVMValueRef) -> Result<u32, Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; LLVM returns its linkage enum.
  Result::Ok(unsafe { LLVMGetLinkage(global) as u32 })
}

/// Sets the linkage code of `global`.
internal func raw_set_linkage(
  global: LLVMValueRef,
  code: u32,
) -> Result<(), Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live and the code was validated by the public enum.
  unsafe { LLVMSetLinkage(global, code as LLVMLinkage); }
  Result::Ok(())
}

/// Returns the visibility code of `global`.
internal func raw_get_visibility(global: LLVMValueRef) -> Result<u32, Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; LLVM returns its visibility enum.
  Result::Ok(unsafe { LLVMGetVisibility(global) as u32 })
}

/// Sets the visibility code of `global`.
internal func raw_set_visibility(
  global: LLVMValueRef,
  code: u32,
) -> Result<(), Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live and the code was validated by the public enum.
  unsafe { LLVMSetVisibility(global, code as LLVMVisibility); }
  Result::Ok(())
}

/// Returns the DLL storage class code of `global`.
internal func raw_get_dll_storage(
  global: LLVMValueRef,
) -> Result<u32, Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; LLVM returns its storage-class enum.
  Result::Ok(unsafe { LLVMGetDLLStorageClass(global) as u32 })
}

/// Sets the DLL storage class code of `global`.
internal func raw_set_dll_storage(
  global: LLVMValueRef,
  code: u32,
) -> Result<(), Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live and the code was validated by the public enum.
  unsafe { LLVMSetDLLStorageClass(global, code as LLVMDLLStorageClass); }
  Result::Ok(())
}

/// Returns the unnamed-address code of `global`.
internal func raw_get_unnamed_address(
  global: LLVMValueRef,
) -> Result<u32, Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; LLVM returns its unnamed-address enum.
  Result::Ok(unsafe { LLVMGetUnnamedAddress(global) as u32 })
}

/// Sets the unnamed-address code of `global`.
internal func raw_set_unnamed_address(
  global: LLVMValueRef,
  code: u32,
) -> Result<(), Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live and the code was validated by the public enum.
  unsafe { LLVMSetUnnamedAddress(global, code as LLVMUnnamedAddr); }
  Result::Ok(())
}

/// Returns the preferred alignment of `value` in bytes.
internal func raw_get_alignment(value: LLVMValueRef) -> Result<u32, Error> {
  match require_global_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; LLVM returns its alignment in bytes.
  Result::Ok(unsafe { LLVMGetAlignment(value) as u32 })
}

/// Sets the preferred alignment of `value` in bytes.
internal func raw_set_alignment(
  value: LLVMValueRef,
  bytes: u32,
) -> Result<(), Error> {
  match require_global_value(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live and the public layer validated the alignment.
  unsafe { LLVMSetAlignment(value, bytes as c_uint); }
  Result::Ok(())
}

/// Returns the section of `global`, or an empty string when unset.
internal func raw_get_section(global: LLVMValueRef) -> Result<String, Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global value is live; LLVM returns a borrowed string or null.
  let pointer = unsafe { LLVMGetSection(global) };
  copy_optional_c_string(pointer)
}

/// Sets the section of `global`; an empty string clears it.
internal func raw_set_section(
  global: LLVMValueRef,
  section: *str,
) -> Result<(), Error> {
  match require_global_value(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_section = match to_c_string(section) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The global value is live and the section stays alive for the call.
  unsafe { LLVMSetSection(global, c_section.as_c_char_ptr()); }
  Result::Ok(())
}

/// Returns the comdat attached to a global object, or `Option::None`.
internal func raw_get_comdat(
  value: LLVMValueRef,
) -> Result<Option<LLVMComdatRef>, Error> {
  match require_global_object(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global object is live; LLVM returns null when no comdat is set.
  let comdat = unsafe { LLVMGetComdat(value) };
  if comdat.is_null() {
    return Result::Ok(Option::None);
  }
  Result::Ok(Option::Some(comdat))
}

/// Attaches `comdat` to a global object.
internal func raw_set_comdat(
  value: LLVMValueRef,
  comdat: LLVMComdatRef,
) -> Result<(), Error> {
  match require_global_object(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if comdat.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The global object and comdat are live and belong to the same module.
  unsafe { LLVMSetComdat(value, comdat); }
  Result::Ok(())
}

/// Clears the comdat of a global object.
internal func raw_clear_comdat(value: LLVMValueRef) -> Result<(), Error> {
  match require_global_object(value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // Passing null clears the comdat in LLVM's C API.
  unsafe { LLVMSetComdat(value, 0usize as LLVMComdatRef); }
  Result::Ok(())
}

/// Returns the selection kind code of `comdat`.
internal func raw_get_comdat_selection_kind(
  comdat: LLVMComdatRef,
) -> Result<u32, Error> {
  if comdat.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The comdat is owned by a live module; LLVM returns its enum.
  Result::Ok(unsafe { LLVMGetComdatSelectionKind(comdat) as u32 })
}

/// Sets the selection kind code of `comdat`.
internal func raw_set_comdat_selection_kind(
  comdat: LLVMComdatRef,
  code: u32,
) -> Result<(), Error> {
  if comdat.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The comdat is live and the code was validated by the public enum.
  unsafe {
    LLVMSetComdatSelectionKind(comdat, code as LLVMComdatSelectionKind);
  }
  Result::Ok(())
}

/// Looks up or creates the comdat named `name` in `module`.
internal func raw_get_or_insert_comdat(
  module: LLVMModuleRef,
  name: *str,
) -> Result<LLVMComdatRef, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The module is live and the name buffer stays alive for the call.
  let comdat = unsafe {
    LLVMGetOrInsertComdat(module, c_name.as_c_char_ptr())
  };
  if comdat.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(comdat)
}
