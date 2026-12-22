//! Shared global-value property helpers used by function and global handles.

module globals;

use enums::DLLStorageClass;
use enums::Linkage;
use enums::UnnamedAddr;
use enums::Visibility;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// Requires an alignment of zero (clear) or a power of two.
internal func validate_alignment(bytes: u32) -> Result<(), Error> {
  if bytes != 0u32 && (bytes & (bytes - 1u32)) != 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "alignment must be a power of two or zero",
    ));
  }
  Result::Ok(())
}

internal func get_linkage(raw: ffi::LLVMValueRef) -> Result<Linkage, Error> {
  let code = match ffi::raw_get_linkage(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(Linkage::from_code(code))
}

internal func set_linkage(
  raw: ffi::LLVMValueRef,
  linkage: Linkage,
) -> Result<(), Error> {
  let code = match linkage.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  ffi::raw_set_linkage(raw, code)
}

internal func get_visibility(raw: ffi::LLVMValueRef) -> Result<Visibility, Error> {
  let code = match ffi::raw_get_visibility(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(Visibility::from_code(code))
}

internal func set_visibility(
  raw: ffi::LLVMValueRef,
  visibility: Visibility,
) -> Result<(), Error> {
  let code = match visibility.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  ffi::raw_set_visibility(raw, code)
}

internal func get_dll_storage_class(
  raw: ffi::LLVMValueRef,
) -> Result<DLLStorageClass, Error> {
  let code = match ffi::raw_get_dll_storage(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(DLLStorageClass::from_code(code))
}

internal func set_dll_storage_class(
  raw: ffi::LLVMValueRef,
  storage_class: DLLStorageClass,
) -> Result<(), Error> {
  let code = match storage_class.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  ffi::raw_set_dll_storage(raw, code)
}

internal func get_unnamed_address(
  raw: ffi::LLVMValueRef,
) -> Result<UnnamedAddr, Error> {
  let code = match ffi::raw_get_unnamed_address(raw) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  Result::Ok(UnnamedAddr::from_code(code))
}

internal func set_unnamed_address(
  raw: ffi::LLVMValueRef,
  unnamed_address: UnnamedAddr,
) -> Result<(), Error> {
  let code = match unnamed_address.to_llvm_code() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  ffi::raw_set_unnamed_address(raw, code)
}

internal func get_alignment(raw: ffi::LLVMValueRef) -> Result<u32, Error> {
  ffi::raw_get_alignment(raw)
}

internal func set_alignment(
  raw: ffi::LLVMValueRef,
  bytes: u32,
) -> Result<(), Error> {
  match validate_alignment(bytes) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  ffi::raw_set_alignment(raw, bytes)
}

internal func get_section(raw: ffi::LLVMValueRef) -> Result<String, Error> {
  ffi::raw_get_section(raw)
}

internal func set_section(
  raw: ffi::LLVMValueRef,
  section: *str,
) -> Result<(), Error> {
  ffi::raw_set_section(raw, section)
}
