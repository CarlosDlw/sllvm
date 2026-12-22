//! Classification and structure queries for [`Type`].
//!
//! Predicates delegate to [`Type::kind`] and have no failure mode. Detailed
//! queries validate the required type category and return a typed
//! `InvalidArgument` error for a wrong category before LLVM is called.

module types;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

impl<'ctx> Type<'ctx> {
  /// Returns the category of this type.
  public func kind(self: *Type<'ctx>) -> TypeKind {
    type_kind_from_code(ffi::type_kind((*self).raw))
  }

  /// Reports whether LLVM considers this type sized.
  public func is_sized(self: *Type<'ctx>) -> bool {
    ffi::type_is_sized((*self).raw)
  }

  /// Reports whether this type is `void`.
  public func is_void(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Void
  }

  /// Reports whether this type is a 16-bit half-precision float.
  public func is_half(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Half
  }

  /// Reports whether this type is a 16-bit brain float.
  public func is_bfloat(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::BFloat
  }

  /// Reports whether this type is a 32-bit float.
  public func is_float(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Float
  }

  /// Reports whether this type is a 64-bit double.
  public func is_double(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Double
  }

  /// Reports whether this type is an 80-bit x87 float.
  public func is_x86_fp80(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::X86FP80
  }

  /// Reports whether this type is a 128-bit IEEE float.
  public func is_fp128(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::FP128
  }

  /// Reports whether this type is a 128-bit PowerPC float.
  public func is_ppc_fp128(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::PPCFP128
  }

  /// Reports whether this type is any LLVM floating-point type.
  public func is_floating_point(self: *Type<'ctx>) -> bool {
    let kind = self.kind();
    if kind == TypeKind::Half {
      return true;
    }
    if kind == TypeKind::BFloat {
      return true;
    }
    if kind == TypeKind::Float {
      return true;
    }
    if kind == TypeKind::Double {
      return true;
    }
    if kind == TypeKind::X86FP80 {
      return true;
    }
    if kind == TypeKind::FP128 {
      return true;
    }
    if kind == TypeKind::PPCFP128 {
      return true;
    }
    false
  }

  /// Reports whether this type is an arbitrary-width byte type.
  public func is_byte(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Byte
  }

  /// Reports whether this type is an arbitrary-width integer type.
  public func is_integer(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Integer
  }

  /// Reports whether this type is an opaque pointer type.
  public func is_pointer(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Pointer
  }

  /// Reports whether this type is a function type.
  public func is_function(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Function
  }

  /// Reports whether this type is a struct type.
  public func is_struct(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Struct
  }

  /// Reports whether this type is an array type.
  public func is_array(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Array
  }

  /// Reports whether this type is a fixed or scalable vector type.
  public func is_vector(self: *Type<'ctx>) -> bool {
    let kind = self.kind();
    kind == TypeKind::Vector || kind == TypeKind::ScalableVector
  }

  /// Reports whether this type is a scalable vector type.
  public func is_scalable_vector(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::ScalableVector
  }

  /// Reports whether this type is `label`.
  public func is_label(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Label
  }

  /// Reports whether this type is `metadata`.
  public func is_metadata(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Metadata
  }

  /// Reports whether this type is `token`.
  public func is_token(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::Token
  }

  /// Reports whether this type is an X86 AMX tile type.
  public func is_x86_amx(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::X86AMX
  }

  /// Reports whether this type is a target extension type.
  public func is_target_ext(self: *Type<'ctx>) -> bool {
    self.kind() == TypeKind::TargetExt
  }

  /// Returns the bit width of an integer type.
  ///
  /// A type that is not an integer returns `ErrorKind::InvalidArgument` with
  /// `type is not an integer type`.
  public func integer_bit_width(self: *Type<'ctx>) -> Result<u32, Error> {
    ffi::raw_integer_bit_width((*self).raw)
  }

  /// Returns the bit width of a byte type.
  ///
  /// A type that is not a byte type returns `ErrorKind::InvalidArgument` with
  /// `type is not a byte type`.
  public func byte_bit_width(self: *Type<'ctx>) -> Result<u32, Error> {
    ffi::raw_byte_bit_width((*self).raw)
  }

  /// Returns the address space of a pointer type.
  ///
  /// A type that is not a pointer returns `ErrorKind::InvalidArgument` with
  /// `type is not a pointer type`.
  public func pointer_address_space(self: *Type<'ctx>) -> Result<u32, Error> {
    ffi::raw_pointer_address_space((*self).raw)
  }

  /// Returns the element type of an array, fixed vector, or scalable vector.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not an array or vector type`.
  public func element_type(
    self: *Type<'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_element_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw, (*self).owner)
  }

  /// Returns the element count of an array type.
  ///
  /// A type that is not an array returns `ErrorKind::InvalidArgument` with
  /// `type is not an array type`.
  public func array_length(self: *Type<'ctx>) -> Result<u64, Error> {
    ffi::raw_array_length((*self).raw)
  }

  /// Returns the element count of a fixed or scalable vector type.
  ///
  /// For a scalable vector, the count is LLVM's minimum element count. A
  /// type that is not a vector returns `ErrorKind::InvalidArgument` with
  /// `type is not a vector type`.
  public func vector_length(self: *Type<'ctx>) -> Result<u32, Error> {
    ffi::raw_vector_length((*self).raw)
  }

  /// Returns the return type of a function type.
  ///
  /// A type that is not a function returns `ErrorKind::InvalidArgument` with
  /// `type is not a function type`.
  public func function_return_type(
    self: *Type<'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_function_type_return_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw, (*self).owner)
  }

  /// Returns the number of fixed parameters of a function type.
  ///
  /// Varargs are not counted. A type that is not a function returns
  /// `ErrorKind::InvalidArgument` with `type is not a function type`.
  public func function_param_count(
    self: *Type<'ctx>,
  ) -> Result<usize, Error> {
    ffi::raw_function_type_param_count((*self).raw)
  }

  /// Returns the fixed parameter types of a function type in order.
  ///
  /// An allocation failure returns `ErrorKind::AllocationFailed`. A type
  /// that is not a function returns `ErrorKind::InvalidArgument` with
  /// `type is not a function type`.
  public func function_param_types(
    self: *Type<'ctx>,
  ) -> Result<Vec<Type<'ctx>>, Error> {
    let raw_types = match ffi::raw_function_type_param_types((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raw_types.len();
    let mut output = match Vec::<Type<'ctx>>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let raw_type = raw_types[index];
      let param_type = match Type::from_raw(raw_type, (*self).owner) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      output.push(param_type);
      index += 1usize;
    }
    Result::Ok(output)
  }

  /// Reports whether a function type accepts variable arguments.
  ///
  /// A type that is not a function returns `ErrorKind::InvalidArgument` with
  /// `type is not a function type`.
  public func function_is_vararg(self: *Type<'ctx>) -> Result<bool, Error> {
    ffi::raw_function_type_is_vararg((*self).raw)
  }
}
