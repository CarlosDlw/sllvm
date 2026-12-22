//! Internal wrappers for named lookups and struct types.
//!
//! Every struct query validates that the handle names a struct before calling
//! LLVM. Setting a body validates that the struct is identified, every field
//! belongs to the struct's context, every field is a valid struct element,
//! and the new body cannot make the struct recursive. LLVM's C setter has no
//! error path, so all checks happen before the call.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// Looks up a registered named type in `context`.
internal func raw_named_type(
  context: LLVMContextRef,
  name: *str,
) -> Result<Option<LLVMTypeRef>, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context is live and the C name stays alive for the call.
  let raw = unsafe {
    LLVMGetTypeByName2(context, c_name.as_c_char_ptr())
  };
  if raw.is_null() {
    return Result::Ok(Option::None);
  }
  match require_type_context(raw, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  Result::Ok(Option::Some(raw))
}

/// Returns the name of a struct, or `None` for a literal or unnamed struct.
internal func raw_struct_name(
  ty: LLVMTypeRef,
) -> Result<Option<String>, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  // The struct is live; LLVM returns a borrowed C string or null.
  let pointer = unsafe { LLVMGetStructName(ty) };
  if pointer.is_null() {
    return Result::Ok(Option::None);
  }
  match copy_c_string(pointer) {
    Result::Ok(value) => Result::Ok(Option::Some(value)),
    Result::Err(error) => Result::Err(error),
  }
}

/// Returns the number of elements defined by a struct; opaque structs return 0.
internal func raw_struct_element_count(
  ty: LLVMTypeRef,
) -> Result<usize, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  // The struct is live; LLVM returns the element count.
  let count = unsafe { LLVMCountStructElementTypes(ty) as usize };
  Result::Ok(count)
}

/// Returns every element type of a struct; opaque and empty structs yield an
/// empty vector.
internal func raw_struct_element_types(
  ty: LLVMTypeRef,
) -> Result<Vec<LLVMTypeRef>, Error> {
  let count = match raw_struct_element_count(ty) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut fields = match Vec::<LLVMTypeRef>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    fields.push(0usize as LLVMTypeRef);
    index += 1usize;
  }
  if count != 0usize {
    // The struct is live and `fields` has space for all element handles.
    unsafe { LLVMGetStructElementTypes(ty, fields.as_mut_ptr()); }
  }
  let mut check = 0usize;
  while check < count {
    if fields[check].is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    check += 1usize;
  }
  Result::Ok(fields)
}

/// Returns the struct element type at `index`.
internal func raw_struct_element_type(
  ty: LLVMTypeRef,
  index: usize,
) -> Result<LLVMTypeRef, Error> {
  let count = match raw_struct_element_count(ty) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if index >= count {
    let message = format!("struct element index {} is out of bounds", index);
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      message.as_str(),
    ));
  }
  // The struct is live and `index` is below its element count.
  let field = unsafe {
    LLVMStructGetTypeAtIndex(ty, index as c_uint)
  };
  if field.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  Result::Ok(field)
}

/// Reports whether a struct is packed.
internal func raw_struct_is_packed(ty: LLVMTypeRef) -> Result<bool, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  // The struct is live; any non-zero flag means packed.
  let flag = unsafe { LLVMIsPackedStruct(ty) };
  Result::Ok(flag != 0)
}

/// Reports whether a struct is opaque.
internal func raw_struct_is_opaque(ty: LLVMTypeRef) -> Result<bool, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  // The struct is live; any non-zero flag means opaque.
  let flag = unsafe { LLVMIsOpaqueStruct(ty) };
  Result::Ok(flag != 0)
}

/// Reports whether a struct is literal.
internal func raw_struct_is_literal(ty: LLVMTypeRef) -> Result<bool, Error> {
  if ty.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(ty) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  // The struct is live; any non-zero flag means literal.
  let flag = unsafe { LLVMIsLiteralStruct(ty) };
  Result::Ok(flag != 0)
}

/// Replaces the body of an identified struct.
internal func raw_struct_set_body(
  struct_type: LLVMTypeRef,
  element_types: *raw mut LLVMTypeRef,
  element_count: u32,
  packed: bool,
) -> Result<(), Error> {
  if struct_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !type_is_struct(struct_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type is not a struct type",
    ));
  }
  match raw_struct_is_literal(struct_type) {
    Result::Ok(true) => {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "struct body can only be set on an identified struct",
      ));
    }
    Result::Ok(false) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if element_count != 0u32 && element_types.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "struct element array is null",
    ));
  }
  match raw_struct_is_packed(struct_type) {
    Result::Ok(true) => {
      if !packed {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "packed struct cannot become unpacked",
        ));
      }
    }
    Result::Ok(false) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The struct is live; LLVM reports its owning context.
  let context = unsafe { LLVMGetTypeContext(struct_type) };
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if element_count != 0u32 {
    // `element_types` covers exactly `element_count` readable handles.
    let fields: *[LLVMTypeRef] = unsafe {
      raw_view((element_types as *raw LLVMTypeRef).with_len(
        element_count as usize,
      ))
    };
    let mut index = 0usize;
    while index < element_count as usize {
      let field = fields[index];
      if field.is_null() {
        return Result::Err(Error::new(ErrorKind::NullHandle));
      }
      match require_type_context(field, context) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      if !type_is_valid_struct_element(field) {
        let message = format!(
          "struct element type at index {} is invalid",
          index,
        );
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          message.as_str(),
        ));
      }
      match raw_type_contains_type(field, struct_type) {
        Result::Ok(true) => {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "struct body would be recursive",
          ));
        }
        Result::Ok(false) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      index += 1usize;
    }
  }
  let flag: LLVMBool = if packed { 1 } else { 0 };
  // The struct is identified, every field was validated, and no field reaches
  // the struct through contained types.
  unsafe {
    LLVMStructSetBody(
      struct_type,
      element_types,
      element_count as c_uint,
      flag,
    );
  }
  Result::Ok(())
}
