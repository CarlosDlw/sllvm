//! Internal wrappers for scalable vectors and target extension types.
//!
//! Target extension construction validates the parameter counts that LLVM
//! assumes for recognized target extension names before calling LLVM, because
//! `LLVMTargetExtTypeInContext` aborts on a mismatched count. Queries validate
//! the handle and target extension kind before reaching LLVM.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

const MAX_C_UINT: usize = 4_294_967_295usize;

func validate_target_ext_params(
  name: *str,
  type_count: u32,
  int_count: u32,
) -> Result<(), Error> {
  if name == "aarch64.svcount" {
    if type_count != 0u32 || int_count != 0u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "target extension type aarch64.svcount must have no parameters",
      ));
    }
  }
  if name == "riscv.vector.tuple" {
    if type_count != 1u32 || int_count != 1u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "target extension type riscv.vector.tuple must have one type parameter and one integer parameter",
      ));
    }
  }
  if name == "amdgcn.named.barrier" {
    if type_count != 0u32 || int_count != 1u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "target extension type amdgcn.named.barrier must have no type parameters and one integer parameter",
      ));
    }
  }
  if name == "amdgpu.stridemark" {
    if type_count != 0u32 || int_count > 1u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "target extension type amdgpu.stridemark must have no type parameters and at most one integer parameter",
      ));
    }
  }
  Result::Ok(())
}

/// Creates a scalable vector type with `element_count` elements per vscale.
internal func raw_scalable_vector_type(
  element_type: LLVMTypeRef,
  element_count: u32,
) -> Result<LLVMTypeRef, Error> {
  if element_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if element_count == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "vector element count must be greater than zero",
    ));
  }
  if !type_is_valid_vector_element(element_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "vector element type must be an integer, floating-point, pointer, or byte type",
    ));
  }
  // The element handle is live and the caller validated the vector rules.
  ensure_type(unsafe {
    LLVMScalableVectorType(element_type, element_count as c_uint)
  })
}

/// Creates a target extension type in `context`.
///
/// Recognized target extension names enforce their exact LLVM parameter-count
/// rules; unknown names accept any parameter combination.
internal func raw_target_ext_type(
  context: LLVMContextRef,
  name: *str,
  type_params: *raw mut LLVMTypeRef,
  type_param_count: u32,
  int_params: *[u32],
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let int_count = int_params.len();
  if int_count > MAX_C_UINT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many target extension integer parameters",
    ));
  }
  match validate_target_ext_params(name, type_param_count, int_count as u32) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if type_param_count != 0u32 {
    if type_params.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "target extension type parameter array is null",
      ));
    }
    // `type_params` covers exactly `type_param_count` readable handles.
    let params: *[LLVMTypeRef] = unsafe {
      raw_view((type_params as *raw LLVMTypeRef).with_len(
        type_param_count as usize,
      ))
    };
    let mut index = 0usize;
    while index < type_param_count as usize {
      let param = params[index];
      if param.is_null() {
        return Result::Err(Error::new(ErrorKind::NullHandle));
      }
      match require_type_context(param, context) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      index += 1usize;
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut raw_ints = match Vec::<c_uint>::try_with_capacity(int_count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut int_index = 0usize;
  while int_index < int_count {
    raw_ints.push(int_params[int_index] as c_uint);
    int_index += 1usize;
  }
  let raw_type_params: *raw mut LLVMTypeRef = if type_param_count != 0u32 {
    type_params
  } else {
    0usize as *raw mut LLVMTypeRef
  };
  let raw_int_params: *raw mut c_uint = if int_count != 0usize {
    raw_ints.as_mut_ptr()
  } else {
    0usize as *raw mut c_uint
  };
  // The context, C name, parameter arrays, and handles stay live for the
  // call; every parameter count fits a C unsigned.
  let raw = unsafe {
    LLVMTargetExtTypeInContext(
      context,
      c_name.as_c_char_ptr(),
      raw_type_params,
      type_param_count as c_uint,
      raw_int_params,
      int_count as c_uint,
    )
  };
  ensure_type(raw)
}

/// Returns the name of a target extension type.
internal func raw_target_ext_name(ty: LLVMTypeRef) -> Result<String, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_target_ext(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a target extension type",
    ));
  }
  // The target extension type is live; LLVM returns a borrowed C string.
  let pointer = unsafe { LLVMGetTargetExtTypeName(ty) };
  if pointer.is_null() {
    return Result::Ok(String::new());
  }
  copy_c_string(pointer)
}

/// Returns the type parameters of a target extension type.
internal func raw_target_ext_type_params(
  ty: LLVMTypeRef,
) -> Result<Vec<LLVMTypeRef>, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_target_ext(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a target extension type",
    ));
  }
  // The target extension type is live; LLVM returns its type-parameter count.
  let count = unsafe {
    LLVMGetTargetExtTypeNumTypeParams(ty) as usize
  };
  let mut params = match Vec::<LLVMTypeRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    // The type and index are valid; LLVM returns the borrowed type parameter.
    let param = unsafe {
      LLVMGetTargetExtTypeTypeParam(ty, index as c_uint)
    };
    if param.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    params.push(param);
    index += 1usize;
  }
  Result::Ok(params)
}

/// Returns the integer parameters of a target extension type.
internal func raw_target_ext_int_params(
  ty: LLVMTypeRef,
) -> Result<Vec<u32>, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_target_ext(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a target extension type",
    ));
  }
  // The target extension type is live; LLVM returns its integer-parameter
  // count.
  let count = unsafe {
    LLVMGetTargetExtTypeNumIntParams(ty) as usize
  };
  let mut params = match Vec::<u32>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    // The type and index are valid; LLVM returns the integer parameter.
    let param = unsafe {
      LLVMGetTargetExtTypeIntParam(ty, index as c_uint) as u32
    };
    params.push(param);
    index += 1usize;
  }
  Result::Ok(params)
}
