//! Compound type constructors on [`Context`].
//!
//! These constructors create context-owned pointers, function types, struct
//! types, arrays, and fixed vectors. Every type argument is checked for
//! context ownership and LLVM kind rules before LLVM is called.

module types;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

func validate_vector_operands(
  context: ffi::LLVMContextRef,
  element_type: ffi::LLVMTypeRef,
  count: u32,
) -> Result<(), Error> {
  match ffi::require_type_context(element_type, context) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if count == 0u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "vector element count must be greater than zero",
    ));
  }
  if !ffi::type_is_valid_vector_element(element_type) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "vector element type must be an integer, floating-point, pointer, or byte type",
    ));
  }
  Result::Ok(())
}

impl Context {
  /// Returns the opaque pointer type in address space zero.
  public func pointer_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.pointer_type_with_address_space(0u32)
  }

  /// Returns the opaque pointer type in the given address space.
  public func pointer_type_with_address_space<'ctx>(
    self: *'ctx Context,
    address_space: u32,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_pointer_type(self.raw_handle(), address_space) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns a function type with the given return and parameter types.
  ///
  /// Every input type must belong to this context; a type from another
  /// context returns `ErrorKind::WrongOwner`. The return type must not be a
  /// function, label, metadata, or token type, and every parameter must be a
  /// sized first-class type. Invalid types return `ErrorKind::InvalidArgument`.
  public func function_type<'ctx>(
    self: *'ctx Context,
    return_type: Type<'ctx>,
    param_types: *[Type<'ctx>],
    is_vararg: bool,
  ) -> Result<Type<'ctx>, Error> {
    let context = self.raw_handle();
    match ffi::require_type_context(return_type.raw, context) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::type_is_valid_function_return(return_type.raw) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "function return type is invalid",
      ));
    }
    let count = param_types.len();
    if count > 4_294_967_295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many function parameters",
      ));
    }
    let mut raw_params = match Vec::<ffi::LLVMTypeRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let param = param_types[index];
      match ffi::require_type_context(param.raw, context) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      if !ffi::type_is_valid_function_param(param.raw) {
        let message = format!(
          "function parameter type at index {} is invalid",
          index,
        );
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          message.as_str(),
        ));
      }
      raw_params.push(param.raw);
      index += 1usize;
    }
    let raw = match ffi::raw_function_type(
      return_type.raw,
      raw_params.as_mut_ptr(),
      count as u32,
      is_vararg,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns a literal struct type with the given field types.
  ///
  /// Field types must belong to this context and must be valid struct element
  /// types; `void`, `label`, `metadata`, `token`, and function types return
  /// `ErrorKind::InvalidArgument`. An empty field slice creates the empty
  /// literal struct. Named opaque structs are valid fields.
  public func struct_type<'ctx>(
    self: *'ctx Context,
    field_types: *[Type<'ctx>],
    packed: bool,
  ) -> Result<Type<'ctx>, Error> {
    let context = self.raw_handle();
    let count = field_types.len();
    if count > 4_294_967_295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many struct elements",
      ));
    }
    let mut raw_fields = match Vec::<ffi::LLVMTypeRef>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let field = field_types[index];
      match ffi::require_type_context(field.raw, context) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
      if !ffi::type_is_valid_struct_element(field.raw) {
        let message = format!("struct element type at index {} is invalid", index);
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          message.as_str(),
        ));
      }
      raw_fields.push(field.raw);
      index += 1usize;
    }
    let raw = match ffi::raw_struct_type(
      context,
      raw_fields.as_mut_ptr(),
      count as u32,
      packed,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns a named opaque struct type in this context.
  ///
  /// Each call creates a new identified struct; LLVM appends a numeric suffix
  /// when the name collides with an existing named type. The name is copied
  /// into a NUL-terminated buffer; an interior zero byte returns
  /// `ErrorKind::NulInString`. An empty name is accepted by LLVM.
  public func opaque_struct_type<'ctx>(
    self: *'ctx Context,
    name: *str,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_opaque_struct_type(self.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns an array type with `length` elements of `element_type`.
  ///
  /// `element_type` must belong to this context and must be sized. A zero
  /// length is valid and produces the LLVM `[0 x T]` type.
  public func array_type<'ctx>(
    self: *'ctx Context,
    element_type: Type<'ctx>,
    length: u64,
  ) -> Result<Type<'ctx>, Error> {
    let context = self.raw_handle();
    match ffi::require_type_context(element_type.raw, context) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if !ffi::type_is_valid_array_element(element_type.raw) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "array element type must be sized",
      ));
    }
    let raw = match ffi::raw_array_type(element_type.raw, length) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns a fixed-width vector type with `count` elements of `element_type`.
  ///
  /// `element_type` must belong to this context and must be an integer,
  /// floating-point, pointer, or byte type. A zero count returns
  /// `ErrorKind::InvalidArgument` before LLVM is called.
  public func vector_type<'ctx>(
    self: *'ctx Context,
    element_type: Type<'ctx>,
    count: u32,
  ) -> Result<Type<'ctx>, Error> {
    match validate_vector_operands(
      self.raw_handle(),
      element_type.raw,
      count,
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_vector_type(element_type.raw, count) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }

  /// Returns a scalable vector type with `count` elements per vscale.
  ///
  /// `element_type` must belong to this context and must be an integer,
  /// floating-point, pointer, or byte type. A zero count returns
  /// `ErrorKind::InvalidArgument` before LLVM is called. LLVM prints the type
  /// as `<vscale x count x element_type>`; `vector_length` returns the
  /// scalable minimum count and `element_type` returns the element type.
  public func scalable_vector_type<'ctx>(
    self: *'ctx Context,
    element_type: Type<'ctx>,
    count: u32,
  ) -> Result<Type<'ctx>, Error> {
    match validate_vector_operands(
      self.raw_handle(),
      element_type.raw,
      count,
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_scalable_vector_type(element_type.raw, count) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Type {
      raw: raw,
      owner: self,
    })
  }
}
