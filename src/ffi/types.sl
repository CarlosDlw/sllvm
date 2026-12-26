//! Internal LLVM type creation, validation, and printing wrappers.
//!
//! LLVM types are context-owned and context-uniqued. Every wrapper keeps
//! null checks and exact C ABI spellings here; public validation checks
//! ownership and LLVM preconditions before calling these functions.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

/// LLVM's maximum integer and byte bit width (`IntegerType::MAX_INT_BITS`).
const MAX_INTEGER_WIDTH: u32 = 8_388_608u32;

/// `LLVMTypeKind` values used by validation.
const KIND_VOID: u32 = 0u32;
const KIND_HALF: u32 = 1u32;
const KIND_FLOAT: u32 = 2u32;
const KIND_DOUBLE: u32 = 3u32;
const KIND_X86_FP80: u32 = 4u32;
const KIND_FP128: u32 = 5u32;
const KIND_PPC_FP128: u32 = 6u32;
const KIND_LABEL: u32 = 7u32;
const KIND_INTEGER: u32 = 8u32;
const KIND_FUNCTION: u32 = 9u32;
const KIND_STRUCT: u32 = 10u32;
const KIND_ARRAY: u32 = 11u32;
const KIND_POINTER: u32 = 12u32;
const KIND_VECTOR: u32 = 13u32;
const KIND_METADATA: u32 = 14u32;
const KIND_TOKEN: u32 = 16u32;
const KIND_SCALABLE_VECTOR: u32 = 17u32;
const KIND_BFLOAT: u32 = 18u32;
const KIND_TARGET_EXT: u32 = 20u32;
const KIND_BYTE: u32 = 21u32;

internal func ensure_type(raw: LLVMTypeRef) -> Result<LLVMTypeRef, Error> {
  if raw.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(raw)
}

/// Creates a void type in `context`.
internal func raw_void_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMVoidTypeInContext(context) })
}

/// Creates a label type in `context`.
internal func raw_label_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMLabelTypeInContext(context) })
}

/// Creates a metadata type in `context`.
internal func raw_metadata_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMMetadataTypeInContext(context) })
}

/// Creates a token type in `context`.
internal func raw_token_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMTokenTypeInContext(context) })
}

/// Creates an X86 AMX tile type in `context`.
internal func raw_x86_amx_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMX86AMXTypeInContext(context) })
}

/// Creates a byte type of `bits` bits in `context`.
///
/// LLVM requires `1 <= bits <= 8388608`; an out-of-range width returns
/// `InvalidArgument` before reaching LLVM.
internal func raw_byte_type(
  context: LLVMContextRef,
  bits: u32,
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if bits == 0u32 || bits > MAX_INTEGER_WIDTH {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "byte bit width must be between 1 and 8388608",
    ));
  }
  // The width is within LLVM's supported range and the context is live.
  ensure_type(unsafe { LLVMByteTypeInContext(context, bits as c_uint) })
}

/// Creates an integer type of `bits` bits in `context`.
///
/// LLVM requires `1 <= bits <= 8388608`; an out-of-range width returns
/// `InvalidArgument` before reaching LLVM.
internal func raw_integer_type(
  context: LLVMContextRef,
  bits: u32,
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if bits == 0u32 || bits > MAX_INTEGER_WIDTH {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "integer bit width must be between 1 and 8388608",
    ));
  }
  // The width is within LLVM's supported range and the context is live.
  ensure_type(unsafe { LLVMIntTypeInContext(context, bits as c_uint) })
}

/// Creates a 16-bit half-precision floating-point type in `context`.
internal func raw_half_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMHalfTypeInContext(context) })
}

/// Creates a 16-bit brain floating-point type in `context`.
internal func raw_bfloat_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMBFloatTypeInContext(context) })
}

/// Creates a 32-bit floating-point type in `context`.
internal func raw_float_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMFloatTypeInContext(context) })
}

/// Creates a 64-bit floating-point type in `context`.
internal func raw_double_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMDoubleTypeInContext(context) })
}

/// Creates an 80-bit x87 floating-point type in `context`.
internal func raw_x86_fp80_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMX86FP80TypeInContext(context) })
}

/// Creates a 128-bit IEEE floating-point type in `context`.
internal func raw_fp128_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMFP128TypeInContext(context) })
}

/// Creates a 128-bit PowerPC floating-point type in `context`.
internal func raw_ppc_fp128_type(context: LLVMContextRef) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and takes no type arguments.
  ensure_type(unsafe { LLVMPPCFP128TypeInContext(context) })
}

/// Creates an opaque pointer type in `address_space` within `context`.
internal func raw_pointer_type(
  context: LLVMContextRef,
  address_space: u32,
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The context is live and the address space is an unsigned C integer.
  ensure_type(unsafe {
    LLVMPointerTypeInContext(context, address_space as c_uint)
  })
}

/// Creates a function type from already validated handles.
internal func raw_function_type(
  return_type: LLVMTypeRef,
  param_types: *raw mut LLVMTypeRef,
  param_count: u32,
  is_vararg: bool,
) -> Result<LLVMTypeRef, Error> {
  if return_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if param_count != 0u32 && param_types.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "function parameter array is null",
    ));
  }
  let flag: LLVMBool = if is_vararg { 1 } else { 0 };
  // The return handle is live, every parameter handle is live for
  // `param_count` entries, and the count fits in a C unsigned.
  ensure_type(unsafe {
    LLVMFunctionType(
      return_type,
      param_types,
      param_count as c_uint,
      flag,
    )
  })
}

/// Creates a literal struct type from already validated field handles.
internal func raw_struct_type(
  context: LLVMContextRef,
  element_types: *raw mut LLVMTypeRef,
  element_count: u32,
  packed: bool,
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if element_count != 0u32 && element_types.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "struct element array is null",
    ));
  }
  let flag: LLVMBool = if packed { 1 } else { 0 };
  // The context is live, every element handle is live for `element_count`
  // entries, and the count fits in a C unsigned.
  ensure_type(unsafe {
    LLVMStructTypeInContext(
      context,
      element_types,
      element_count as c_uint,
      flag,
    )
  })
}

/// Creates a named opaque struct type in `context`.
internal func raw_opaque_struct_type(
  context: LLVMContextRef,
  name: *str,
) -> Result<LLVMTypeRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context is live and the C name is NUL-terminated and owned by
  // `c_name` for the duration of the call.
  ensure_type(unsafe {
    LLVMStructCreateNamed(context, c_name.as_c_char_ptr())
  })
}

/// Creates an array type with `element_count` elements.
internal func raw_array_type(
  element_type: LLVMTypeRef,
  element_count: u64,
) -> Result<LLVMTypeRef, Error> {
  if element_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The element handle is live and belongs to a live context; the public
  // caller validated that the element type is sized.
  ensure_type(unsafe { LLVMArrayType2(element_type, element_count) })
}

/// Creates a fixed-width vector type with `element_count` elements.
internal func raw_vector_type(
  element_type: LLVMTypeRef,
  element_count: u32,
) -> Result<LLVMTypeRef, Error> {
  if element_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The element handle is live and belongs to a live context; the public
  // caller validated the count and element kind.
  ensure_type(unsafe {
    LLVMVectorType(element_type, element_count as c_uint)
  })
}

/// Verifies that `ty` is a non-null type owned by `context`.
internal func require_type_context(
  ty: LLVMTypeRef,
  context: LLVMContextRef,
) -> Result<(), Error> {
  if ty.is_null() || context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // Both handles are live; LLVM reports the type's owning context.
  let owner = unsafe { LLVMGetTypeContext(ty) };
  if owner.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if owner as usize != context as usize {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "type belongs to a different LLVM context",
    ));
  }
  Result::Ok(())
}

/// Returns the raw `LLVMTypeKind` value of a live type.
internal func type_kind(ty: LLVMTypeRef) -> u32 {
  if ty.is_null() {
    return KIND_VOID;
  }
  // The caller validated the handle; LLVM returns the type kind value.
  unsafe { LLVMGetTypeKind(ty) as u32 }
}

/// Reports whether LLVM considers `ty` a sized type.
internal func type_is_sized(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  // The caller validated the handle; any non-zero status means sized.
  let flag = unsafe { LLVMTypeIsSized(ty) };
  flag != 0
}

/// Reports whether `ty` is a function type.
internal func type_is_function(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_FUNCTION
}

/// Reports whether `ty` is an integer type.
internal func type_is_integer(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_INTEGER
}

/// Reports whether `ty` is the void type.
internal func type_is_void(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_VOID
}

/// Reports whether `ty` is the double-precision floating-point type.
internal func type_is_double(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_DOUBLE
}

/// Reports whether `ty` is the `i1` integer type.
internal func type_is_i1(ty: LLVMTypeRef) -> bool {
  if ty.is_null() || type_kind(ty) != KIND_INTEGER {
    return false;
  }
  // The handle is a live integer type; LLVM returns its bit width.
  let width = unsafe { LLVMGetIntTypeWidth(ty) as u32 };
  width == 1u32
}

/// Reports whether `ty` is an array, fixed vector, or scalable vector type.
internal func type_is_sequential(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  let kind = type_kind(ty);
  kind == KIND_ARRAY || kind == KIND_VECTOR || kind == KIND_SCALABLE_VECTOR
}

/// Reports whether `ty` is a fixed or scalable vector type.
internal func type_is_vector(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  let kind = type_kind(ty);
  kind == KIND_VECTOR || kind == KIND_SCALABLE_VECTOR
}

/// Reports whether `ty` is an array type.
internal func type_is_array(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_ARRAY
}

/// Reports whether `ty` is a struct type.
internal func type_is_struct(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_STRUCT
}

/// Reports whether `ty` is a pointer type.
internal func type_is_pointer(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_POINTER
}

/// Reports whether `ty` is a target extension type.
internal func type_is_target_ext(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_TARGET_EXT
}

/// Reports whether `ty` is a byte type.
internal func type_is_byte(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  type_kind(ty) == KIND_BYTE
}

/// Reports whether `ty` is a valid function return type.
internal func type_is_valid_function_return(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  let kind = type_kind(ty);
  kind != KIND_LABEL
    && kind != KIND_FUNCTION
    && kind != KIND_METADATA
    && kind != KIND_TOKEN
}

/// Reports whether `ty` is a valid function parameter type.
internal func type_is_valid_function_param(ty: LLVMTypeRef) -> bool {
  if ty.is_null() || !type_is_sized(ty) {
    return false;
  }
  let kind = type_kind(ty);
  kind != KIND_VOID
    && kind != KIND_LABEL
    && kind != KIND_FUNCTION
    && kind != KIND_METADATA
    && kind != KIND_TOKEN
}

/// Reports whether `ty` is a valid literal struct element type.
internal func type_is_valid_struct_element(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  let kind = type_kind(ty);
  kind != KIND_VOID
    && kind != KIND_LABEL
    && kind != KIND_METADATA
    && kind != KIND_FUNCTION
    && kind != KIND_TOKEN
}

/// Reports whether `ty` is a valid array element type.
internal func type_is_valid_array_element(ty: LLVMTypeRef) -> bool {
  type_is_sized(ty)
}

/// Reports whether `ty` is a valid fixed vector element type.
internal func type_is_valid_vector_element(ty: LLVMTypeRef) -> bool {
  if ty.is_null() {
    return false;
  }
  let kind = type_kind(ty);
  kind == KIND_INTEGER
    || kind == KIND_BYTE
    || kind == KIND_POINTER
    || kind == KIND_HALF
    || kind == KIND_FLOAT
    || kind == KIND_DOUBLE
    || kind == KIND_X86_FP80
    || kind == KIND_FP128
    || kind == KIND_PPC_FP128
    || kind == KIND_BFLOAT
}

/// Copies `LLVMPrintTypeToString` output and disposes the LLVM allocation.
internal func raw_print_type_to_string(ty: LLVMTypeRef) -> Result<String, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The type handle is live; LLVM returns an owned C message that
  // `take_llvm_message` copies and disposes on every path.
  let message = unsafe { LLVMPrintTypeToString(ty) };
  take_llvm_message(message)
}
