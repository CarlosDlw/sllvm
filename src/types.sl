//! LLVM types owned by a [`Context`].
//!
//! [`Type`] is a `Copy` borrowed handle whose region ties it to the context
//! that owns it. Dropping or mutably borrowing the context while a `Type` is
//! live is a compile error, and every constructor that takes another type
//! checks at runtime that both handles belong to the same context.
//!
//! Type constructors are grouped by concern: scalars in `types/scalars.sl`,
//! special target and metadata types in `types/special.sl`, compound types in
//! `types/compound.sl`, named lookups and struct bodies in `types/structs.sl`,
//! target extension types in `types/target_ext.sl`, classification in
//! `types/kind.sl`, and queries in `types/queries.sl`.

module types;

use context::Context;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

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
