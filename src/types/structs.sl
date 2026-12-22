//! Named struct lookup, struct queries, and identified struct bodies.
//!
//! Identified structs are created opaque with
//! [`Context::opaque_struct_type`] and become sized when
//! [`Type::set_struct_body`] gives them fields. Literal structs created with
//! [`Context::struct_type`] cannot have their body changed by LLVM.

module types;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

impl Context {
  /// Looks up a named type registered in this context.
  ///
  /// Returns `Ok(Some(type))` when `name` names an identified type in this
  /// context, and `Ok(None)` when no registered type has that name, including
  /// the empty name. An interior zero byte returns `ErrorKind::NulInString`.
  public func named_type<'ctx>(
    self: *'ctx Context,
    name: *str,
  ) -> Result<Option<Type<'ctx>>, Error> {
    let raw = match ffi::raw_named_type(self.raw_handle(), name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => match Type::from_raw(value, self) {
        Result::Ok(type_value) => Result::Ok(Option::Some(type_value)),
        Result::Err(error) => Result::Err(error),
      },
      Option::None => Result::Ok(Option::None),
    }
  }
}

impl<'ctx> Type<'ctx> {
  /// Sets or replaces the body of an identified struct type.
  ///
  /// Setting a body on an opaque struct makes it non-opaque; setting it again
  /// replaces the previous body. An empty slice creates the empty struct body.
  /// Every field must belong to this context and must be a valid struct
  /// element type; invalid fields return `ErrorKind::InvalidArgument` with the
  /// field index. A body that would contain the struct itself directly or
  /// through another type returns `ErrorKind::InvalidArgument` with
  /// `struct body would be recursive`; an opaque pointer to the struct is
  /// allowed because pointers have no contained types. Literal structs cannot
  /// have their body set and return `ErrorKind::InvalidArgument` with
  /// `struct body can only be set on an identified struct`. LLVM cannot make
  /// a packed struct unpacked again, so passing `packed = false` for a struct
  /// that is already packed returns `ErrorKind::InvalidArgument` with
  /// `packed struct cannot become unpacked` and leaves the body unchanged.
  /// Another type returns `type is not a struct type`.
  public func set_struct_body(
    self: *Type<'ctx>,
    field_types: *[Type<'ctx>],
    packed: bool,
  ) -> Result<(), Error> {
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
      raw_fields.push(field_types[index].raw);
      index += 1usize;
    }
    ffi::raw_struct_set_body(
      (*self).raw,
      raw_fields.as_mut_ptr(),
      count as u32,
      packed,
    )
  }

  /// Returns the name of a struct, or `None` for a literal or unnamed struct.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not a struct type`.
  public func struct_name(self: *Type<'ctx>) -> Result<Option<String>, Error> {
    ffi::raw_struct_name((*self).raw)
  }

  /// Returns the number of fields defined by a struct.
  ///
  /// Opaque and empty structs return zero. Another type returns
  /// `ErrorKind::InvalidArgument` with `type is not a struct type`.
  public func struct_element_count(
    self: *Type<'ctx>,
  ) -> Result<usize, Error> {
    ffi::raw_struct_element_count((*self).raw)
  }

  /// Returns every field type of a struct in declaration order.
  ///
  /// Opaque and empty structs return an empty vector. Another type returns
  /// `ErrorKind::InvalidArgument` with `type is not a struct type`.
  public func struct_element_types(
    self: *Type<'ctx>,
  ) -> Result<Vec<Type<'ctx>>, Error> {
    let raw_fields = match ffi::raw_struct_element_types((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raw_fields.len();
    let mut fields = match Vec::<Type<'ctx>>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let field = match Type::from_raw(raw_fields[index], (*self).owner) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      fields.push(field);
      index += 1usize;
    }
    Result::Ok(fields)
  }

  /// Returns the field type at `index` in a struct.
  ///
  /// An index at or beyond the field count returns `ErrorKind::InvalidArgument`
  /// with `struct element index N is out of bounds`. Another type returns
  /// `ErrorKind::InvalidArgument` with `type is not a struct type`.
  public func struct_element_type(
    self: *Type<'ctx>,
    index: usize,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_struct_element_type((*self).raw, index) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw, (*self).owner)
  }

  /// Reports whether a struct is packed.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not a struct type`. Opaque structs are not packed.
  public func struct_is_packed(
    self: *Type<'ctx>,
  ) -> Result<bool, Error> {
    ffi::raw_struct_is_packed((*self).raw)
  }

  /// Reports whether a struct is opaque.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not a struct type`.
  public func struct_is_opaque(
    self: *Type<'ctx>,
  ) -> Result<bool, Error> {
    ffi::raw_struct_is_opaque((*self).raw)
  }

  /// Reports whether a struct is literal.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not a struct type`.
  public func struct_is_literal(
    self: *Type<'ctx>,
  ) -> Result<bool, Error> {
    ffi::raw_struct_is_literal((*self).raw)
  }
}
