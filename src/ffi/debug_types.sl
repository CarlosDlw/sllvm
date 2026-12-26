//! Internal LLVM 23.1 C wrappers for debug types, debug type arrays, debug
//! module state, and composite replacement.
//!
//! Every wrapper validates handles, metadata kinds, tags, flags, counts, and
//! strings before calling LLVM. Invalid inputs return typed `Error` values.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

const DI_KIND_DI_SUBRANGE: u32 = 9u32;
const DI_KIND_DI_ENUMERATOR: u32 = 10u32;
const DI_KIND_DI_MDTUPLE: u32 = 4u32;
const DI_KIND_DI_GENERIC_SUBRANGE: u32 = 33u32;

const DW_TAG_CLASS: u32 = 2u32;
const DW_TAG_ENUMERATION: u32 = 4u32;
const DW_TAG_STRUCTURE: u32 = 19u32;
const DW_TAG_UNION: u32 = 23u32;
const DW_TAG_CONST_TYPE: u32 = 0x26u32;
const DW_TAG_VOLATILE_TYPE: u32 = 0x35u32;
const DW_TAG_RESTRICT_TYPE: u32 = 0x37u32;
const DW_TAG_ATOMIC_TYPE: u32 = 0x47u32;
const DW_TAG_REFERENCE_TYPE: u32 = 0x10u32;
const DW_TAG_RVALUE_REFERENCE_TYPE: u32 = 0x42u32;

extern "c" {
  // llvm-c/DebugInfo.h — debug type construction
  func LLVMDIBuilderCreateUnspecifiedType(
    builder: LLVMDIBuilderRef,
    name: *raw c_char,
    name_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreatePointerType(
    builder: LLVMDIBuilderRef,
    pointee: LLVMMetadataRef,
    size_in_bits: u64,
    align_in_bits: u32,
    address_space: c_uint,
    name: *raw c_char,
    name_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateQualifiedType(
    builder: LLVMDIBuilderRef,
    tag: c_uint,
    ty: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateReferenceType(
    builder: LLVMDIBuilderRef,
    tag: c_uint,
    ty: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateTypedef(
    builder: LLVMDIBuilderRef,
    ty: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line: c_uint,
    scope: LLVMMetadataRef,
    align_in_bits: u32,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateMemberType(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line: c_uint,
    size_in_bits: u64,
    align_in_bits: u32,
    offset_in_bits: u64,
    flags: LLVMDIFlags,
    ty: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateBitFieldMemberType(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line: c_uint,
    size_in_bits: u64,
    offset_in_bits: u64,
    storage_offset_in_bits: u64,
    flags: LLVMDIFlags,
    ty: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateMemberPointerType(
    builder: LLVMDIBuilderRef,
    pointee: LLVMMetadataRef,
    class_type: LLVMMetadataRef,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: LLVMDIFlags,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateInheritance(
    builder: LLVMDIBuilderRef,
    ty: LLVMMetadataRef,
    base_ty: LLVMMetadataRef,
    base_offset: u64,
    vptr_offset: c_uint,
    flags: LLVMDIFlags,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateStructType(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line: c_uint,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: LLVMDIFlags,
    derived_from: LLVMMetadataRef,
    elements: *raw mut LLVMMetadataRef,
    num_elements: c_uint,
    runtime_lang: c_uint,
    vtable_holder: LLVMMetadataRef,
    unique_id: *raw c_char,
    unique_id_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateClassType(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line: c_uint,
    size_in_bits: u64,
    align_in_bits: u32,
    offset_in_bits: u64,
    flags: LLVMDIFlags,
    derived_from: LLVMMetadataRef,
    elements: *raw mut LLVMMetadataRef,
    num_elements: c_uint,
    vtable_holder: LLVMMetadataRef,
    template_params: LLVMMetadataRef,
    unique_id: *raw c_char,
    unique_id_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateUnionType(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line: c_uint,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: LLVMDIFlags,
    elements: *raw mut LLVMMetadataRef,
    num_elements: c_uint,
    runtime_lang: c_uint,
    unique_id: *raw c_char,
    unique_id_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateArrayType(
    builder: LLVMDIBuilderRef,
    size_in_bits: u64,
    align_in_bits: u32,
    ty: LLVMMetadataRef,
    subscripts: *raw mut LLVMMetadataRef,
    num_subscripts: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateVectorType(
    builder: LLVMDIBuilderRef,
    size_in_bits: u64,
    align_in_bits: u32,
    ty: LLVMMetadataRef,
    subscripts: *raw mut LLVMMetadataRef,
    num_subscripts: c_uint,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateEnumerationType(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    file: LLVMMetadataRef,
    line: c_uint,
    size_in_bits: u64,
    align_in_bits: u32,
    elements: *raw mut LLVMMetadataRef,
    num_elements: c_uint,
    class_ty: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateSubrangeType(
    builder: LLVMDIBuilderRef,
    scope: LLVMMetadataRef,
    name: *raw c_char,
    name_len: size_t,
    line: c_uint,
    file: LLVMMetadataRef,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: LLVMDIFlags,
    base_ty: LLVMMetadataRef,
    lower_bound: LLVMMetadataRef,
    upper_bound: LLVMMetadataRef,
    stride: LLVMMetadataRef,
    bias: LLVMMetadataRef,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateEnumerator(
    builder: LLVMDIBuilderRef,
    name: *raw c_char,
    name_len: size_t,
    value: i64,
    is_unsigned: LLVMBool,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateEnumeratorOfArbitraryPrecision(
    builder: LLVMDIBuilderRef,
    name: *raw c_char,
    name_len: size_t,
    size_in_bits: u64,
    words: *raw u64,
    is_unsigned: LLVMBool,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderGetOrCreateSubrange(
    builder: LLVMDIBuilderRef,
    lower_bound: i64,
    count: i64,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateForwardDecl(
    builder: LLVMDIBuilderRef,
    tag: c_uint,
    name: *raw c_char,
    name_len: size_t,
    scope: LLVMMetadataRef,
    file: LLVMMetadataRef,
    line: c_uint,
    runtime_lang: c_uint,
    size_in_bits: u64,
    align_in_bits: u32,
    unique_id: *raw c_char,
    unique_id_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderCreateReplaceableCompositeType(
    builder: LLVMDIBuilderRef,
    tag: c_uint,
    name: *raw c_char,
    name_len: size_t,
    scope: LLVMMetadataRef,
    file: LLVMMetadataRef,
    line: c_uint,
    runtime_lang: c_uint,
    size_in_bits: u64,
    align_in_bits: u32,
    flags: LLVMDIFlags,
    unique_id: *raw c_char,
    unique_id_len: size_t,
  ) -> LLVMMetadataRef;
  func LLVMDIBuilderGetOrCreateTypeArray(
    builder: LLVMDIBuilderRef,
    data: *raw mut LLVMMetadataRef,
    num_elements: size_t,
  ) -> LLVMMetadataRef;
  func LLVMMetadataReplaceAllUsesWith(
    temp: LLVMMetadataRef,
    replacement: LLVMMetadataRef,
  );

  // llvm-c/DebugInfo.h — debug module state
  func LLVMDebugMetadataVersion() -> c_uint;
  func LLVMGetModuleDebugMetadataVersion(module: LLVMModuleRef) -> c_uint;
  func LLVMStripModuleDebugInfo(module: LLVMModuleRef) -> LLVMBool;
}

func require_composite_tag(tag: u32) -> Result<(), Error> {
  if tag != DW_TAG_CLASS
    && tag != DW_TAG_ENUMERATION
    && tag != DW_TAG_STRUCTURE
    && tag != DW_TAG_UNION
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "composite type tag is not supported",
    ));
  }
  Result::Ok(())
}

func require_di_metadata_array_non_null(
  pointer: *raw mut LLVMMetadataRef,
  count: usize,
  message: *str,
) -> Result<(), Error> {
  if count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  if count > 0usize && pointer.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message,
    ));
  }
  Result::Ok(())
}

func require_di_type_array(
  pointer: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<(), Error> {
  match require_di_metadata_array_non_null(
    pointer,
    count,
    "debug type array is invalid",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count == 0usize {
    return Result::Ok(());
  }
  let slice: *[LLVMMetadataRef] = unsafe {
    raw_view((pointer as *raw LLVMMetadataRef).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    let entry = slice[index];
    if entry.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug type array element must not be null",
      ));
    }
    match require_di_type(entry) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    index += 1usize;
  }
  Result::Ok(())
}

func require_di_composite_elements(
  pointer: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<(), Error> {
  match require_di_metadata_array_non_null(
    pointer,
    count,
    "composite type elements are invalid",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count == 0usize {
    return Result::Ok(());
  }
  let slice: *[LLVMMetadataRef] = unsafe {
    raw_view((pointer as *raw LLVMMetadataRef).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    let entry = slice[index];
    if entry.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "composite type element must not be null",
      ));
    }
    match require_di_kind(entry, DI_KIND_DI_DERIVED_TYPE, "DIDerivedType") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    index += 1usize;
  }
  Result::Ok(())
}

func require_di_enum_elements(
  pointer: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<(), Error> {
  match require_di_metadata_array_non_null(
    pointer,
    count,
    "enumeration elements are invalid",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count == 0usize {
    return Result::Ok(());
  }
  let slice: *[LLVMMetadataRef] = unsafe {
    raw_view((pointer as *raw LLVMMetadataRef).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    let entry = slice[index];
    if entry.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "enumeration element must not be null",
      ));
    }
    match require_di_kind(entry, DI_KIND_DI_ENUMERATOR, "DIEnumerator") {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    index += 1usize;
  }
  Result::Ok(())
}

func require_di_subscripts(
  pointer: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<(), Error> {
  match require_di_metadata_array_non_null(
    pointer,
    count,
    "array subscripts are invalid",
  ) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count == 0usize {
    return Result::Ok(());
  }
  let slice: *[LLVMMetadataRef] = unsafe {
    raw_view((pointer as *raw LLVMMetadataRef).with_len(count))
  };
  let mut index = 0usize;
  while index < count {
    let entry = slice[index];
    if entry.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "array subscript must not be null",
      ));
    }
    let kind = match require_di_metadata_kind(entry) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if kind != DI_KIND_DI_SUBRANGE && kind != DI_KIND_DI_GENERIC_SUBRANGE {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "array subscript is not a DISubrange",
      ));
    }
    index += 1usize;
  }
  Result::Ok(())
}

/// Creates an unspecified debug type.
internal func raw_di_builder_create_unspecified_type(
  builder: LLVMDIBuilderRef,
  name: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateUnspecifiedType(
      builder,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a pointer debug type.
internal func raw_di_builder_create_pointer_type(
  builder: LLVMDIBuilderRef,
  pointee: LLVMMetadataRef,
  size_in_bits: u64,
  align_in_bits: u32,
  address_space: u32,
  name: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(pointee) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreatePointerType(
      builder,
      pointee,
      size_in_bits,
      align_in_bits,
      address_space as c_uint,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a qualified (const, volatile, restrict, or atomic) debug type.
internal func raw_di_builder_create_qualified_type(
  builder: LLVMDIBuilderRef,
  tag: u32,
  ty: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if tag != DW_TAG_CONST_TYPE
    && tag != DW_TAG_VOLATILE_TYPE
    && tag != DW_TAG_RESTRICT_TYPE
    && tag != DW_TAG_ATOMIC_TYPE
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "qualified type tag is not supported",
    ));
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderCreateQualifiedType(builder, tag as c_uint, ty)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a C++ reference or rvalue-reference debug type.
internal func raw_di_builder_create_reference_type(
  builder: LLVMDIBuilderRef,
  tag: u32,
  ty: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if tag != DW_TAG_REFERENCE_TYPE && tag != DW_TAG_RVALUE_REFERENCE_TYPE {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "reference type tag is not supported",
    ));
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderCreateReferenceType(builder, tag as c_uint, ty)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a typedef debug type.
internal func raw_di_builder_create_typedef(
  builder: LLVMDIBuilderRef,
  ty: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  scope: LLVMMetadataRef,
  align_in_bits: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateTypedef(
      builder,
      ty,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line as c_uint,
      scope,
      align_in_bits,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a structure, class, or union member debug type.
internal func raw_di_builder_create_member_type(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  size_in_bits: u64,
  align_in_bits: u32,
  offset_in_bits: u64,
  flags: u32,
  ty: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateMemberType(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line as c_uint,
      size_in_bits,
      align_in_bits,
      offset_in_bits,
      flags,
      ty,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a bit-field member debug type.
internal func raw_di_builder_create_bit_field_member_type(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  size_in_bits: u64,
  offset_in_bits: u64,
  storage_offset_in_bits: u64,
  flags: u32,
  ty: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateBitFieldMemberType(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line as c_uint,
      size_in_bits,
      offset_in_bits,
      storage_offset_in_bits,
      flags,
      ty,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a member-pointer debug type.
internal func raw_di_builder_create_member_pointer_type(
  builder: LLVMDIBuilderRef,
  pointee: LLVMMetadataRef,
  class_type: LLVMMetadataRef,
  size_in_bits: u64,
  align_in_bits: u32,
  flags: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(pointee) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(class_type) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderCreateMemberPointerType(
      builder,
      pointee,
      class_type,
      size_in_bits,
      align_in_bits,
      flags,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an inheritance debug type.
internal func raw_di_builder_create_inheritance(
  builder: LLVMDIBuilderRef,
  ty: LLVMMetadataRef,
  base_ty: LLVMMetadataRef,
  base_offset: u64,
  vptr_offset: u32,
  flags: u32,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(base_ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderCreateInheritance(
      builder,
      ty,
      base_ty,
      base_offset,
      vptr_offset as c_uint,
      flags,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a structure debug type.
internal func raw_di_builder_create_struct_type(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  size_in_bits: u64,
  align_in_bits: u32,
  flags: u32,
  derived_from: LLVMMetadataRef,
  elements: *raw mut LLVMMetadataRef,
  element_count: usize,
  runtime_lang: u32,
  vtable_holder: LLVMMetadataRef,
  unique_id: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !derived_from.is_null() {
    match require_di_type(derived_from) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if !vtable_holder.is_null() {
    match require_di_type(vtable_holder) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_composite_elements(elements, element_count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_unique = match to_c_string(unique_id) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateStructType(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line as c_uint,
      size_in_bits,
      align_in_bits,
      flags,
      derived_from,
      elements,
      element_count as c_uint,
      runtime_lang as c_uint,
      vtable_holder,
      c_unique.as_c_char_ptr(),
      c_unique.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a class debug type.
internal func raw_di_builder_create_class_type(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  size_in_bits: u64,
  align_in_bits: u32,
  offset_in_bits: u64,
  flags: u32,
  derived_from: LLVMMetadataRef,
  elements: *raw mut LLVMMetadataRef,
  element_count: usize,
  vtable_holder: LLVMMetadataRef,
  template_params: LLVMMetadataRef,
  unique_id: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !derived_from.is_null() {
    match require_di_type(derived_from) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if !vtable_holder.is_null() {
    match require_di_type(vtable_holder) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if !template_params.is_null() {
    match require_di_kind(
      template_params,
      DI_KIND_DI_MDTUPLE,
      "MDTuple",
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_composite_elements(elements, element_count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_unique = match to_c_string(unique_id) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateClassType(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line as c_uint,
      size_in_bits,
      align_in_bits,
      offset_in_bits,
      flags,
      derived_from,
      elements,
      element_count as c_uint,
      vtable_holder,
      template_params,
      c_unique.as_c_char_ptr(),
      c_unique.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a union debug type.
internal func raw_di_builder_create_union_type(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  size_in_bits: u64,
  align_in_bits: u32,
  flags: u32,
  elements: *raw mut LLVMMetadataRef,
  element_count: usize,
  runtime_lang: u32,
  unique_id: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_composite_elements(elements, element_count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_unique = match to_c_string(unique_id) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateUnionType(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line as c_uint,
      size_in_bits,
      align_in_bits,
      flags,
      elements,
      element_count as c_uint,
      runtime_lang as c_uint,
      c_unique.as_c_char_ptr(),
      c_unique.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an array debug type.
internal func raw_di_builder_create_array_type(
  builder: LLVMDIBuilderRef,
  size_in_bits: u64,
  align_in_bits: u32,
  ty: LLVMMetadataRef,
  subscripts: *raw mut LLVMMetadataRef,
  subscript_count: usize,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_subscripts(subscripts, subscript_count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderCreateArrayType(
      builder,
      size_in_bits,
      align_in_bits,
      ty,
      subscripts,
      subscript_count as c_uint,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a vector debug type.
internal func raw_di_builder_create_vector_type(
  builder: LLVMDIBuilderRef,
  size_in_bits: u64,
  align_in_bits: u32,
  ty: LLVMMetadataRef,
  subscripts: *raw mut LLVMMetadataRef,
  subscript_count: usize,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_subscripts(subscripts, subscript_count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderCreateVectorType(
      builder,
      size_in_bits,
      align_in_bits,
      ty,
      subscripts,
      subscript_count as c_uint,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an enumeration debug type.
internal func raw_di_builder_create_enumeration_type(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  file: LLVMMetadataRef,
  line: u32,
  size_in_bits: u64,
  align_in_bits: u32,
  elements: *raw mut LLVMMetadataRef,
  element_count: usize,
  class_ty: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !class_ty.is_null() {
    match require_di_type(class_ty) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  match require_di_enum_elements(elements, element_count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateEnumerationType(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      file,
      line as c_uint,
      size_in_bits,
      align_in_bits,
      elements,
      element_count as c_uint,
      class_ty,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a subrange type debug type.
internal func raw_di_builder_create_subrange_type(
  builder: LLVMDIBuilderRef,
  scope: LLVMMetadataRef,
  name: *str,
  line: u32,
  file: LLVMMetadataRef,
  size_in_bits: u64,
  align_in_bits: u32,
  flags: u32,
  base_ty: LLVMMetadataRef,
  lower_bound: LLVMMetadataRef,
  upper_bound: LLVMMetadataRef,
  stride: LLVMMetadataRef,
  bias: LLVMMetadataRef,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type(base_ty) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if !lower_bound.is_null() {
    match require_metadata_handle(lower_bound) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if !upper_bound.is_null() {
    match require_metadata_handle(upper_bound) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if !stride.is_null() {
    match require_metadata_handle(stride) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  if !bias.is_null() {
    match require_metadata_handle(bias) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateSubrangeType(
      builder,
      scope,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      line as c_uint,
      file,
      size_in_bits,
      align_in_bits,
      flags,
      base_ty,
      lower_bound,
      upper_bound,
      stride,
      bias,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an integer enumerator debug metadata node.
internal func raw_di_builder_create_enumerator(
  builder: LLVMDIBuilderRef,
  name: *str,
  value: i64,
  is_unsigned: bool,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateEnumerator(
      builder,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      value,
      debug_bool(is_unsigned),
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates an arbitrary-precision enumerator debug metadata node.
internal func raw_di_builder_create_enumerator_words(
  builder: LLVMDIBuilderRef,
  name: *str,
  size_in_bits: u64,
  words: *[u64],
  is_unsigned: bool,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if size_in_bits == 0u64 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "enumerator bit width must be greater than zero",
    ));
  }
  let count = words.len();
  if count == 0usize || count > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "enumerator value words are invalid",
    ));
  }
  if size_in_bits > (count as u64) * 64u64 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "enumerator value words do not cover the bit width",
    ));
  }
  let mut copy = match Vec::<u64>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    copy.push(words[index]);
    index += 1usize;
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateEnumeratorOfArbitraryPrecision(
      builder,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      size_in_bits,
      copy.as_mut_ptr() as *raw u64,
      debug_bool(is_unsigned),
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a subrange debug metadata node.
internal func raw_di_builder_create_subrange(
  builder: LLVMDIBuilderRef,
  lower_bound: i64,
  count: i64,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderGetOrCreateSubrange(builder, lower_bound, count)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a permanent forward declaration debug type.
internal func raw_di_builder_create_forward_decl(
  builder: LLVMDIBuilderRef,
  tag: u32,
  name: *str,
  scope: LLVMMetadataRef,
  file: LLVMMetadataRef,
  line: u32,
  runtime_lang: u32,
  size_in_bits: u64,
  align_in_bits: u32,
  unique_id: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_composite_tag(tag) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_unique = match to_c_string(unique_id) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateForwardDecl(
      builder,
      tag as c_uint,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      scope,
      file,
      line as c_uint,
      runtime_lang as c_uint,
      size_in_bits,
      align_in_bits,
      c_unique.as_c_char_ptr(),
      c_unique.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a temporary replaceable composite debug type.
internal func raw_di_builder_create_replaceable_composite_type(
  builder: LLVMDIBuilderRef,
  tag: u32,
  name: *str,
  scope: LLVMMetadataRef,
  file: LLVMMetadataRef,
  line: u32,
  runtime_lang: u32,
  size_in_bits: u64,
  align_in_bits: u32,
  flags: u32,
  unique_id: *str,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_composite_tag(tag) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_scope(scope) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_kind(file, DI_KIND_DI_FILE, "DIFile") {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_debug_flags(flags) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let c_unique = match to_c_string(unique_id) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let metadata = unsafe {
    LLVMDIBuilderCreateReplaceableCompositeType(
      builder,
      tag as c_uint,
      c_name.as_c_char_ptr(),
      c_name.len() as size_t,
      scope,
      file,
      line as c_uint,
      runtime_lang as c_uint,
      size_in_bits,
      align_in_bits,
      flags,
      c_unique.as_c_char_ptr(),
      c_unique.len() as size_t,
    )
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Creates a debug type array metadata tuple.
internal func raw_di_builder_type_array(
  builder: LLVMDIBuilderRef,
  elements: *raw mut LLVMMetadataRef,
  count: usize,
) -> Result<LLVMMetadataRef, Error> {
  match require_di_builder(builder) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_di_type_array(elements, count) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let metadata = unsafe {
    LLVMDIBuilderGetOrCreateTypeArray(builder, elements, count as size_t)
  };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  Result::Ok(metadata)
}

/// Replaces all uses of `temp` with `replacement`.
internal func raw_di_replace_all_uses_with(
  temp: LLVMMetadataRef,
  replacement: LLVMMetadataRef,
) -> Result<(), Error> {
  match require_metadata_handle(temp) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match require_metadata_handle(replacement) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if temp as usize == replacement as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "replacement metadata must be different from temporary metadata",
    ));
  }
  unsafe { LLVMMetadataReplaceAllUsesWith(temp, replacement); }
  Result::Ok(())
}

/// Converts a live LLVM constant in `context` into metadata.
internal func raw_constant_as_metadata(
  context: LLVMContextRef,
  value: LLVMValueRef,
) -> Result<LLVMMetadataRef, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_constant_in_context(value, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The value is a live constant in this context.
  let metadata = unsafe { LLVMValueAsMetadata(value) };
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(metadata)
}

/// Returns the debug-info metadata version defined by the loaded LLVM.
internal func raw_debug_metadata_version() -> u32 {
  // The function takes no arguments and always returns the supported version.
  unsafe { LLVMDebugMetadataVersion() as u32 }
}

/// Returns the debug-info metadata version recorded in a module, or zero.
internal func raw_module_debug_metadata_version(
  module: LLVMModuleRef,
) -> Result<u32, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live.
  Result::Ok(unsafe { LLVMGetModuleDebugMetadataVersion(module) as u32 })
}

/// Strips debug metadata from a module and reports whether it changed.
internal func raw_strip_module_debug_info(
  module: LLVMModuleRef,
) -> Result<bool, Error> {
  if module.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The module is live.
  Result::Ok(unsafe { LLVMStripModuleDebugInfo(module) } != 0)
}
