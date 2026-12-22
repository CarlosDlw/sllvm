//! LLVM types owned by a [`Context`].
//!
//! [`Type`] is a `Copy` borrowed handle whose region ties it to the context
//! that owns it. Dropping or mutably borrowing the context while a `Type` is
//! live is a compile error, and every constructor that takes another type
//! checks at runtime that both handles belong to the same context.
//!
//! This slice provides the basic constructors needed by the core IR:
//! void, integers, `float`/`double`, opaque pointers with address spaces,
//! function types with varargs, literal and opaque structs, arrays, and
//! fixed-width vectors. Out-of-range arguments and invalid LLVM element types
//! return `Error` before calling LLVM.

module types;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

/// A borrowed, context-owned LLVM type.
///
/// `Type` never owns the LLVM entity; LLVM deduplicates and owns types for
/// the lifetime of their context. Copying a `Type` copies the handle and the
/// context loan. The handle is valid only while the borrowing context is live.
public struct Type<'ctx> {
  raw: ffi::LLVMTypeRef,
  owner: *'ctx Context,
}

impl<'ctx> Copy for Type<'ctx> {}

impl<'ctx> Clone for Type<'ctx> {
  func clone(self: *Type<'ctx>) -> Type<'ctx> {
    *self
  }
}

impl<'ctx> Type<'ctx> {
  /// Returns the private LLVM type handle for internal factories.
  internal func raw_handle(self: *Type<'ctx>) -> ffi::LLVMTypeRef {
    (*self).raw
  }

  /// Wraps a live LLVM type handle after checking context ownership.
  internal func from_raw(
    raw: ffi::LLVMTypeRef,
    owner: *'ctx Context,
  ) -> Result<Type<'ctx>, Error> {
    match ffi::require_type_context(raw, owner.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok(Type {
      raw: raw,
      owner: owner,
    })
  }

  /// Returns the context that owns this type.
  public func context(self: *Type<'ctx>) -> *'ctx Context {
    (*self).owner
  }

  /// Reports whether both handles name the same LLVM type.
  ///
  /// LLVM uniqued every type within its context, so equal handles mean the
  /// same structural type in the same context.
  public func is_same(self: *Type<'ctx>, other: Type<'ctx>) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns the textual LLVM representation of this type.
  ///
  /// The returned `String` is an owned copy; the LLVM-allocated message is
  /// released inside the FFI layer on success and on error.
  public func print_to_string(self: *Type<'ctx>) -> Result<String, Error> {
    if (*self).raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    ffi::raw_print_type_to_string((*self).raw)
  }
}

impl Context {
  /// Returns the `void` type in this context.
  public func void_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_void_type(self.raw_handle()) {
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

  /// Returns the `i1` type in this context.
  public func int1_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(1u32)
  }

  /// Returns the `i8` type in this context.
  public func int8_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(8u32)
  }

  /// Returns the `i16` type in this context.
  public func int16_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(16u32)
  }

  /// Returns the `i32` type in this context.
  public func int32_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(32u32)
  }

  /// Returns the `i64` type in this context.
  public func int64_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(64u32)
  }

  /// Returns the `i128` type in this context.
  public func int128_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    self.int_type(128u32)
  }

  /// Returns an integer type of arbitrary width in this context.
  ///
  /// Valid widths are `1..=8388608` (`IntegerType::MAX_INT_BITS`). Width zero
  /// or a larger width returns `ErrorKind::InvalidArgument` before LLVM is
  /// called.
  public func int_type<'ctx>(
    self: *'ctx Context,
    bits: u32,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_integer_type(self.raw_handle(), bits) {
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

  /// Returns the 32-bit floating-point type in this context.
  public func float_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_float_type(self.raw_handle()) {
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

  /// Returns the 64-bit floating-point type in this context.
  public func double_type<'ctx>(self: *'ctx Context) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_double_type(self.raw_handle()) {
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
  /// floating-point, or pointer type. A zero count returns
  /// `ErrorKind::InvalidArgument` before LLVM is called.
  public func vector_type<'ctx>(
    self: *'ctx Context,
    element_type: Type<'ctx>,
    count: u32,
  ) -> Result<Type<'ctx>, Error> {
    let context = self.raw_handle();
    match ffi::require_type_context(element_type.raw, context) {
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
    if !ffi::type_is_valid_vector_element(element_type.raw) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "vector element type must be an integer, floating-point, or pointer type",
      ));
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
}
