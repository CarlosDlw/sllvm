//! Internal LLVM TargetData creation, disposal, and layout-query wrappers.
//!
//! TargetData values are always owned and context-independent. Every query
//! validates handles, fixed-size type categories, struct bounds, and enum
//! codes before calling LLVM, because the C queries assert or terminate on
//! unsized, opaque, or scalable inputs.

@cfg(feature("llvm_23_1"))
module ffi;

use enums::ByteOrder;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

// LLVMTypeKind codes rejected by fixed-size layout queries.
const TD_KIND_VOID: u32 = 0u32;
const TD_KIND_LABEL: u32 = 7u32;
const TD_KIND_FUNCTION: u32 = 9u32;
const TD_KIND_METADATA: u32 = 14u32;
const TD_KIND_TOKEN: u32 = 16u32;
const TD_KIND_SCALABLE_VECTOR: u32 = 17u32;
const TD_KIND_X86_AMX: u32 = 19u32;

extern "c" {
  // llvm-c/Target.h — target data
  func LLVMGetModuleDataLayout(module: LLVMModuleRef) -> LLVMTargetDataRef;
  func LLVMCreateTargetData(string_rep: *raw c_char) -> LLVMTargetDataRef;
  func LLVMDisposeTargetData(td: LLVMTargetDataRef);
  func LLVMCopyStringRepOfTargetData(td: LLVMTargetDataRef) -> *raw mut c_char;
  func LLVMByteOrder(td: LLVMTargetDataRef) -> LLVMByteOrdering;
  func LLVMPointerSize(td: LLVMTargetDataRef) -> c_uint;
  func LLVMPointerSizeForAS(td: LLVMTargetDataRef, address_space: c_uint) -> c_uint;
  func LLVMIntPtrTypeInContext(
    context: LLVMContextRef,
    td: LLVMTargetDataRef,
  ) -> LLVMTypeRef;
  func LLVMIntPtrTypeForASInContext(
    context: LLVMContextRef,
    td: LLVMTargetDataRef,
    address_space: c_uint,
  ) -> LLVMTypeRef;
  func LLVMSizeOfTypeInBits(td: LLVMTargetDataRef, ty: LLVMTypeRef) -> u64;
  func LLVMStoreSizeOfType(td: LLVMTargetDataRef, ty: LLVMTypeRef) -> u64;
  func LLVMABISizeOfType(td: LLVMTargetDataRef, ty: LLVMTypeRef) -> u64;
  func LLVMABIAlignmentOfType(td: LLVMTargetDataRef, ty: LLVMTypeRef) -> c_uint;
  func LLVMCallFrameAlignmentOfType(
    td: LLVMTargetDataRef,
    ty: LLVMTypeRef,
  ) -> c_uint;
  func LLVMPreferredAlignmentOfType(
    td: LLVMTargetDataRef,
    ty: LLVMTypeRef,
  ) -> c_uint;
  func LLVMPreferredAlignmentOfGlobal(
    td: LLVMTargetDataRef,
    global_var: LLVMValueRef,
  ) -> c_uint;
  func LLVMElementAtOffset(
    td: LLVMTargetDataRef,
    struct_ty: LLVMTypeRef,
    offset: u64,
  ) -> c_uint;
  func LLVMOffsetOfElement(
    td: LLVMTargetDataRef,
    struct_ty: LLVMTypeRef,
    element: c_uint,
  ) -> u64;
}

/// Rejects null and non-fixed-size types before an LLVM layout query.
///
/// Void, function, label, metadata, token, x86_amx, scalable vectors, opaque
/// structs, and any other unsized type return `InvalidArgument` with
/// `type is not a fixed-size type`; LLVM asserts or terminates on several of
/// these inputs.
func validate_fixed_size_type(ty: LLVMTypeRef) -> Result<(), Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let kind = type_kind(ty);
  if kind == TD_KIND_VOID
    || kind == TD_KIND_LABEL
    || kind == TD_KIND_FUNCTION
    || kind == TD_KIND_METADATA
    || kind == TD_KIND_TOKEN
    || kind == TD_KIND_SCALABLE_VECTOR
    || kind == TD_KIND_X86_AMX {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a fixed-size type",
    ));
  }
  if !type_is_sized(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a fixed-size type",
    ));
  }
  Result::Ok(())
}

/// Converts a raw `LLVMByteOrdering` code into a typed byte order.
///
/// Only the two codes defined by LLVM 23.1 are accepted; any other value
/// returns `InvalidArgument` with `byte order code is not supported`.
internal func byte_order_from_code(code: u32) -> Result<ByteOrder, Error> {
  match code {
    0u32 => Result::Ok(ByteOrder::BigEndian),
    1u32 => Result::Ok(ByteOrder::LittleEndian),
    _ => Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "byte order code is not supported",
    )),
  }
}

/// Creates an owned target data from `layout`.
///
/// An interior zero byte returns `NulInString`; non-printable ASCII, quotes,
/// and backslashes return `InvalidArgument`; malformed layouts return
/// `InvalidArgument` with LLVM's parser message. The layout is validated
/// through the same temporary-module parser as module data-layout setters
/// before `LLVMCreateTargetData` is called. An empty layout selects LLVM's
/// default layout.
internal func raw_create_target_data(
  layout: *str,
) -> Result<LLVMTargetDataRef, Error> {
  let c_layout = match to_c_string(layout) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_data_layout(layout) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The layout is validated and the C buffer stays alive for the call.
  let raw = unsafe { LLVMCreateTargetData(c_layout.as_c_char_ptr()) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Disposes a live TargetData. A null handle is ignored defensively.
internal func raw_dispose_target_data(td: LLVMTargetDataRef) {
  if !td.is_null() {
    // The handle is owned by the public wrapper and is disposed once.
    unsafe { LLVMDisposeTargetData(td); }
  }
}

/// Copies the string representation of `td`.
///
/// A null handle returns `NullHandle`. LLVM returns an owned message that
/// `take_llvm_message` copies and disposes on every path.
internal func raw_copy_target_data_layout_string(
  td: LLVMTargetDataRef,
) -> Result<String, Error> {
  if td.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The handle is live; LLVM returns an owned message.
  let message = unsafe { LLVMCopyStringRepOfTargetData(td) };
  take_llvm_message(message)
}

/// Creates an independent TargetData snapshot of a live module's layout.
///
/// `LLVMGetModuleDataLayout` returns a borrowed pointer to the module's
/// internal `DataLayout` and is never disposed. The snapshot copies its
/// string representation and constructs a new owned `LLVMDataLayout`, so
/// later module layout changes or module disposal do not affect it.
internal func raw_target_data_from_module(
  module: LLVMModuleRef,
) -> Result<LLVMTargetDataRef, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live; LLVM returns a borrowed internal layout handle.
  let borrowed = unsafe { LLVMGetModuleDataLayout(module) };
  if borrowed.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let text = match raw_copy_target_data_layout_string(borrowed) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_text = match to_c_string(text.as_str()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The snapshot text is a canonical layout string; the C buffer stays alive
  // for the call.
  let raw = unsafe { LLVMCreateTargetData(c_text.as_c_char_ptr()) };
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Returns the byte order of `td`.
internal func raw_target_data_byte_order(
  td: LLVMTargetDataRef,
) -> Result<ByteOrder, Error> {
  if td.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The handle is live; LLVM returns its byte-ordering code.
  let code = unsafe { LLVMByteOrder(td) as u32 };
  byte_order_from_code(code)
}

/// Returns the pointer size of `td` in bytes.
internal func raw_target_data_pointer_size(
  td: LLVMTargetDataRef,
) -> Result<u32, Error> {
  if td.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The handle is live; LLVM returns the default pointer size in bytes.
  let size = unsafe { LLVMPointerSize(td) as u32 };
  Result::Ok(size)
}

/// Returns the pointer size of `td` in `address_space`, in bytes.
internal func raw_target_data_pointer_size_for_address_space(
  td: LLVMTargetDataRef,
  address_space: u32,
) -> Result<u32, Error> {
  if td.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The handle is live and the address space is an unsigned C integer.
  let size = unsafe {
    LLVMPointerSizeForAS(td, address_space as c_uint) as u32
  };
  Result::Ok(size)
}

/// Returns the context-owned integer type with the pointer size of `td`.
internal func raw_target_data_intptr_type_in_context(
  context: LLVMContextRef,
  td: LLVMTargetDataRef,
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() || td.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context and handle are live; LLVM returns a context-owned type.
  let raw = unsafe { LLVMIntPtrTypeInContext(context, td) };
  ensure_type(raw)
}

/// Returns the context-owned integer type with the pointer size of `td` in
/// `address_space`.
internal func raw_target_data_intptr_type_for_as_in_context(
  context: LLVMContextRef,
  td: LLVMTargetDataRef,
  address_space: u32,
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() || td.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both handles are live and the address space is an unsigned C integer;
  // LLVM returns a context-owned type.
  let raw = unsafe {
    LLVMIntPtrTypeForASInContext(context, td, address_space as c_uint)
  };
  ensure_type(raw)
}

/// Returns the size of `ty` in bits under `td`.
internal func raw_target_data_size_in_bits(
  td: LLVMTargetDataRef,
  ty: LLVMTypeRef,
) -> Result<u64, Error> {
  if td.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_fixed_size_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle and fixed-size type are live; LLVM returns the bit size.
  let bits = unsafe { LLVMSizeOfTypeInBits(td, ty) };
  Result::Ok(bits)
}

/// Returns the store size of `ty` in bytes under `td`.
internal func raw_target_data_store_size(
  td: LLVMTargetDataRef,
  ty: LLVMTypeRef,
) -> Result<u64, Error> {
  if td.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_fixed_size_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle and fixed-size type are live; LLVM returns the store size.
  let bytes = unsafe { LLVMStoreSizeOfType(td, ty) };
  Result::Ok(bytes)
}

/// Returns the ABI size of `ty` in bytes under `td`.
internal func raw_target_data_abi_size(
  td: LLVMTargetDataRef,
  ty: LLVMTypeRef,
) -> Result<u64, Error> {
  if td.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_fixed_size_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle and fixed-size type are live; LLVM returns the ABI size.
  let bytes = unsafe { LLVMABISizeOfType(td, ty) };
  Result::Ok(bytes)
}

/// Returns the ABI alignment of `ty` in bytes under `td`.
internal func raw_target_data_abi_alignment(
  td: LLVMTargetDataRef,
  ty: LLVMTypeRef,
) -> Result<u32, Error> {
  if td.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_fixed_size_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle and fixed-size type are live; LLVM returns the alignment.
  let alignment = unsafe { LLVMABIAlignmentOfType(td, ty) as u32 };
  Result::Ok(alignment)
}

/// Returns the call-frame alignment of `ty` in bytes under `td`.
internal func raw_target_data_call_frame_alignment(
  td: LLVMTargetDataRef,
  ty: LLVMTypeRef,
) -> Result<u32, Error> {
  if td.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_fixed_size_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle and fixed-size type are live; LLVM returns the alignment.
  let alignment = unsafe { LLVMCallFrameAlignmentOfType(td, ty) as u32 };
  Result::Ok(alignment)
}

/// Returns the preferred alignment of `ty` in bytes under `td`.
internal func raw_target_data_preferred_alignment(
  td: LLVMTargetDataRef,
  ty: LLVMTypeRef,
) -> Result<u32, Error> {
  if td.is_null() || ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match validate_fixed_size_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle and fixed-size type are live; LLVM returns the alignment.
  let alignment = unsafe { LLVMPreferredAlignmentOfType(td, ty) as u32 };
  Result::Ok(alignment)
}

/// Returns the preferred alignment of a live global variable under `td`.
internal func raw_target_data_preferred_global_alignment(
  td: LLVMTargetDataRef,
  global_var: LLVMValueRef,
) -> Result<u32, Error> {
  if td.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_global_variable(global_var) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let value_type = match raw_global_value_type(global_var) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match validate_fixed_size_type(value_type) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The handle and live global variable are compatible; LLVM returns the
  // preferred alignment.
  let alignment = unsafe {
    LLVMPreferredAlignmentOfGlobal(td, global_var) as u32
  };
  Result::Ok(alignment)
}

/// Returns the struct element index that contains `offset` under `td`.
///
/// Non-struct and non-fixed-size types return `InvalidArgument`; an offset
/// greater than or equal to the struct ABI size returns `InvalidArgument`
/// with `offset is outside the struct size`.
internal func raw_target_data_element_at_offset(
  td: LLVMTargetDataRef,
  struct_ty: LLVMTypeRef,
  offset: u64,
) -> Result<u32, Error> {
  if td.is_null() || struct_ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(struct_ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  match validate_fixed_size_type(struct_ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The fixed-size struct is live; LLVM computes its ABI size in bytes.
  let abi_size = unsafe { LLVMABISizeOfType(td, struct_ty) };
  if offset >= abi_size {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "offset is outside the struct size",
    ));
  }
  // The offset is inside the struct; LLVM returns its element index.
  let index = unsafe { LLVMElementAtOffset(td, struct_ty, offset) as u32 };
  Result::Ok(index)
}

/// Returns the byte offset of element `index` in `struct_ty` under `td`.
///
/// Non-struct and non-fixed-size types return `InvalidArgument`; an index
/// greater than or equal to the element count returns `InvalidArgument` with
/// `struct element index is out of range`.
internal func raw_target_data_offset_of_element(
  td: LLVMTargetDataRef,
  struct_ty: LLVMTypeRef,
  index: u32,
) -> Result<u64, Error> {
  if td.is_null() || struct_ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(struct_ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  match validate_fixed_size_type(struct_ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The fixed-size struct is live; LLVM returns its element count.
  let count = unsafe { LLVMCountStructElementTypes(struct_ty) as u32 };
  if index >= count {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "struct element index is out of range",
    ));
  }
  // The index is in range; LLVM returns the element byte offset.
  let offset = unsafe { LLVMOffsetOfElement(td, struct_ty, index as c_uint) };
  Result::Ok(offset)
}
