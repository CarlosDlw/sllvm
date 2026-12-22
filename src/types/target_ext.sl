//! Target extension types and their parameters.
//!
//! Target extension types are context-owned LLVM types identified by a name,
//! a list of type parameters, and a list of integer parameters. LLVM requires
//! exact parameter counts for four recognized target extension names; the
//! constructor checks those rules before calling LLVM, because a mismatched
//! count aborts inside LLVM. Unknown names accept any parameter combination.

module types;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use std::vec::Vec;

impl Context {
  /// Returns a target extension type with `name` and its parameters.
  ///
  /// Every type parameter must belong to this context; a type from another
  /// context returns `ErrorKind::WrongOwner`. An interior zero byte in `name`
  /// returns `ErrorKind::NulInString`. Recognized names enforce LLVM's exact
  /// parameter counts and return `ErrorKind::InvalidArgument` on a mismatch:
  ///
  /// - `aarch64.svcount` requires no parameters.
  /// - `riscv.vector.tuple` requires one type parameter and one integer
  ///   parameter.
  /// - `amdgcn.named.barrier` requires no type parameters and one integer
  ///   parameter.
  /// - `amdgpu.stridemark` requires no type parameters and at most one integer
  ///   parameter.
  ///
  /// Other names accept any type and integer parameters. Parameter values must
  /// still follow the target extension's own IR semantics, as with LLVM's
  /// C API.
  public func target_ext_type<'ctx>(
    self: *'ctx Context,
    name: *str,
    type_params: *[Type<'ctx>],
    int_params: *[u32],
  ) -> Result<Type<'ctx>, Error> {
    let count = type_params.len();
    if count > 4_294_967_295usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "too many target extension type parameters",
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
      raw_params.push(type_params[index].raw);
      index += 1usize;
    }
    let raw = match ffi::raw_target_ext_type(
      self.raw_handle(),
      name,
      raw_params.as_mut_ptr(),
      count as u32,
      int_params,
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
}

impl<'ctx> Type<'ctx> {
  /// Returns the target extension name of this type.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not a target extension type`. An empty name is preserved as an
  /// empty string.
  public func target_ext_name(self: *Type<'ctx>) -> Result<String, Error> {
    ffi::raw_target_ext_name((*self).raw)
  }

  /// Returns the type parameters of a target extension type.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not a target extension type`.
  public func target_ext_type_params(
    self: *Type<'ctx>,
  ) -> Result<Vec<Type<'ctx>>, Error> {
    let raw_params = match ffi::raw_target_ext_type_params((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let count = raw_params.len();
    let mut params = match Vec::<Type<'ctx>>::try_with_capacity(count) {
      Result::Ok(value) => value,
      Result::Err(_) => {
        return Result::Err(Error::new(ErrorKind::AllocationFailed));
      }
    };
    let mut index = 0usize;
    while index < count {
      let param = match Type::from_raw(raw_params[index], (*self).owner) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      params.push(param);
      index += 1usize;
    }
    Result::Ok(params)
  }

  /// Returns the integer parameters of a target extension type.
  ///
  /// Another type returns `ErrorKind::InvalidArgument` with
  /// `type is not a target extension type`.
  public func target_ext_int_params(
    self: *Type<'ctx>,
  ) -> Result<Vec<u32>, Error> {
    ffi::raw_target_ext_int_params((*self).raw)
  }
}
