//! Owned target data layouts and layout queries.
//!
//! [`TargetData`] always owns its LLVM data layout and is independent of every
//! context and module. Queries validate fixed-size types, struct categories,
//! and index/offset bounds before calling LLVM because the C layout queries
//! assert or terminate on unsized, opaque, or scalable inputs.

module targets;

use context::Context;
use enums::ByteOrder;
use error::Error;
use error::ErrorKind;
use globals::GlobalVariable;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// An owned LLVM target data layout.
///
/// The value is independent of every LLVM context and module and disposes its
/// LLVM allocation exactly once when dropped.
public struct TargetData {
  raw: ffi::LLVMTargetDataRef,
}

impl TargetData {
  /// Wraps a live owned LLVM target-data handle.
  ///
  /// A null handle returns `ErrorKind::AllocationFailed`, matching layout
  /// creation failures.
  internal func from_raw(raw: ffi::LLVMTargetDataRef) -> Result<TargetData, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
    Result::Ok(TargetData { raw: raw })
  }

  /// Creates target data from a layout string.
  ///
  /// The runtime LLVM version is checked and all backends are initialized
  /// before creation. The layout is validated through the same parser as
  /// module data-layout setters: an interior zero byte returns
  /// `ErrorKind::NulInString`; non-printable ASCII, quotes, and backslashes
  /// return `ErrorKind::InvalidArgument` with
  /// `data layout must contain printable ASCII characters without quotes or backslashes`;
  /// malformed layouts return `ErrorKind::InvalidArgument` with LLVM's parser
  /// message. An empty layout selects LLVM's default layout. An allocation
  /// failure returns `ErrorKind::AllocationFailed`.
  public func from_layout(layout: *str) -> Result<TargetData, Error> {
    match ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_create_target_data(layout) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(TargetData { raw: raw })
  }

  /// Creates an independent target data snapshot of `module`'s data layout.
  ///
  /// It copies the module's current layout string and builds a new owned
  /// layout, so later module layout changes or module disposal do not affect
  /// the snapshot. An unset module layout becomes LLVM's default layout.
  public func from_module<'ctx>(
    module: *Module<'ctx>,
  ) -> Result<TargetData, Error> {
    match ensure_initialized() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_target_data_from_module(module.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(TargetData { raw: raw })
  }

  /// Returns the canonical string representation of this layout.
  ///
  /// The result is an owned copy; the LLVM-allocated message is disposed on
  /// every path.
  public func layout_string(self: *TargetData) -> Result<String, Error> {
    ffi::raw_copy_target_data_layout_string((*self).raw)
  }

  /// Returns the size of `ty` in bits under this layout.
  ///
  /// Fixed-size types only: void, function, label, metadata, token, x86_amx,
  /// opaque or unsized structs, and scalable vectors return
  /// `ErrorKind::InvalidArgument` with `type is not a fixed-size type`.
  public func size_in_bits<'ctx>(
    self: *TargetData,
    ty: Type<'ctx>,
  ) -> Result<u64, Error> {
    ffi::raw_target_data_size_in_bits((*self).raw, ty.raw_handle())
  }

  /// Returns the store size of `ty` in bytes under this layout.
  ///
  /// This is the smallest number of bytes needed to store `ty`, without tail
  /// padding. The same fixed-size type validation as [`TargetData::size_in_bits`]
  /// applies.
  public func store_size<'ctx>(
    self: *TargetData,
    ty: Type<'ctx>,
  ) -> Result<u64, Error> {
    ffi::raw_target_data_store_size((*self).raw, ty.raw_handle())
  }

  /// Returns the ABI size of `ty` in bytes under this layout.
  ///
  /// This includes tail padding needed for arrays of `ty`. The same
  /// fixed-size type validation as [`TargetData::size_in_bits`] applies.
  public func abi_size<'ctx>(
    self: *TargetData,
    ty: Type<'ctx>,
  ) -> Result<u64, Error> {
    ffi::raw_target_data_abi_size((*self).raw, ty.raw_handle())
  }

  /// Returns the ABI alignment of `ty` in bytes under this layout.
  ///
  /// The same fixed-size type validation as [`TargetData::size_in_bits`]
  /// applies.
  public func abi_alignment<'ctx>(
    self: *TargetData,
    ty: Type<'ctx>,
  ) -> Result<u32, Error> {
    ffi::raw_target_data_abi_alignment((*self).raw, ty.raw_handle())
  }

  /// Returns the call-frame alignment of `ty` in bytes under this layout.
  ///
  /// The same fixed-size type validation as [`TargetData::size_in_bits`]
  /// applies.
  public func call_frame_alignment<'ctx>(
    self: *TargetData,
    ty: Type<'ctx>,
  ) -> Result<u32, Error> {
    ffi::raw_target_data_call_frame_alignment((*self).raw, ty.raw_handle())
  }

  /// Returns the preferred alignment of `ty` in bytes under this layout.
  ///
  /// The same fixed-size type validation as [`TargetData::size_in_bits`]
  /// applies.
  public func preferred_alignment<'ctx>(
    self: *TargetData,
    ty: Type<'ctx>,
  ) -> Result<u32, Error> {
    ffi::raw_target_data_preferred_alignment((*self).raw, ty.raw_handle())
  }

  /// Returns the preferred alignment of a live global variable in bytes under
  /// this layout.
  ///
  /// A stale global-variable handle returns `ErrorKind::InvalidArgument` with
  /// `global value is no longer valid`; a global variable whose value type is
  /// not fixed-size returns `ErrorKind::InvalidArgument` with
  /// `type is not a fixed-size type`.
  public func preferred_global_alignment<'m, 'ctx>(
    self: *TargetData,
    global: GlobalVariable<'m, 'ctx>,
  ) -> Result<u32, Error> {
    match global.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_target_data_preferred_global_alignment(
      (*self).raw,
      global.raw_handle(),
    )
  }

  /// Returns the index of the struct element that contains `offset` under
  /// this layout.
  ///
  /// A non-struct type returns `ErrorKind::InvalidArgument` with
  /// `type is not a struct type`; an opaque or unsized struct returns
  /// `ErrorKind::InvalidArgument` with `type is not a fixed-size type`; an
  /// offset greater than or equal to the struct ABI size returns
  /// `ErrorKind::InvalidArgument` with `offset is outside the struct size`.
  public func element_at_offset<'ctx>(
    self: *TargetData,
    struct_ty: Type<'ctx>,
    offset: u64,
  ) -> Result<u32, Error> {
    ffi::raw_target_data_element_at_offset(
      (*self).raw,
      struct_ty.raw_handle(),
      offset,
    )
  }

  /// Returns the byte offset of element `index` in `struct_ty` under this
  /// layout.
  ///
  /// A non-struct type returns `ErrorKind::InvalidArgument` with
  /// `type is not a struct type`; an opaque or unsized struct returns
  /// `ErrorKind::InvalidArgument` with `type is not a fixed-size type`; an
  /// index greater than or equal to the element count returns
  /// `ErrorKind::InvalidArgument` with `struct element index is out of range`.
  public func offset_of_element<'ctx>(
    self: *TargetData,
    struct_ty: Type<'ctx>,
    index: u32,
  ) -> Result<u64, Error> {
    ffi::raw_target_data_offset_of_element(
      (*self).raw,
      struct_ty.raw_handle(),
      index,
    )
  }

  /// Returns the default pointer size in bytes.
  public func pointer_size(self: *TargetData) -> Result<u32, Error> {
    ffi::raw_target_data_pointer_size((*self).raw)
  }

  /// Returns the pointer size in `address_space` in bytes.
  public func pointer_size_for_address_space(
    self: *TargetData,
    address_space: u32,
  ) -> Result<u32, Error> {
    ffi::raw_target_data_pointer_size_for_address_space(
      (*self).raw,
      address_space,
    )
  }

  /// Returns the byte order of this layout.
  ///
  /// Only the two `LLVMByteOrdering` codes are accepted; any other value
  /// returns `ErrorKind::InvalidArgument` with
  /// `byte order code is not supported`.
  public func byte_order(self: *TargetData) -> Result<ByteOrder, Error> {
    ffi::raw_target_data_byte_order((*self).raw)
  }

  /// Returns the context-owned integer type with the default pointer size.
  public func intptr_type<'ctx>(
    self: *TargetData,
    context: *'ctx Context,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_target_data_intptr_type_in_context(
      context.raw_handle(),
      (*self).raw,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw, context)
  }

  /// Returns the context-owned integer type with the pointer size in
  /// `address_space`.
  public func intptr_type_for_address_space<'ctx>(
    self: *TargetData,
    context: *'ctx Context,
    address_space: u32,
  ) -> Result<Type<'ctx>, Error> {
    let raw = match ffi::raw_target_data_intptr_type_for_as_in_context(
      context.raw_handle(),
      (*self).raw,
      address_space,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw, context)
  }
}

impl Drop for TargetData {
  func drop(self: *mut TargetData) {
    if !(*self).raw.is_null() {
      ffi::raw_dispose_target_data((*self).raw);
      (*self).raw = 0usize as ffi::LLVMTargetDataRef;
    }
  }
}
