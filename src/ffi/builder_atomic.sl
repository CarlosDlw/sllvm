//! Internal atomic builder wrappers.
//!
//! Public builder methods validate orderings, operand types, synchronization
//! scopes, and insertion positions before these wrappers run.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Builds a memory fence with synchronization scope `sync_scope`.
internal func raw_build_fence_sync_scope(
  builder: LLVMBuilderRef,
  ordering: u32,
  sync_scope: u32,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned and the public layer validated the ordering.
  ensure_built_value(unsafe {
    LLVMBuildFenceSyncScope(
      builder,
      ordering as LLVMAtomicOrdering,
      sync_scope as c_uint,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds an atomic read-modify-write instruction.
internal func raw_build_atomic_rmw_sync_scope(
  builder: LLVMBuilderRef,
  operation: u32,
  pointer: LLVMValueRef,
  value: LLVMValueRef,
  ordering: u32,
  sync_scope: u32,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || pointer.is_null() || value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned; pointers, values, operation, ordering, and
  // scope were validated by the public layer.
  ensure_built_value(unsafe {
    LLVMBuildAtomicRMWSyncScope(
      builder,
      operation as LLVMAtomicRMWBinOp,
      pointer,
      value,
      ordering as LLVMAtomicOrdering,
      sync_scope as c_uint,
    )
  })
}

/// Builds an atomic compare-and-exchange instruction.
internal func raw_build_atomic_cmpxchg_sync_scope(
  builder: LLVMBuilderRef,
  pointer: LLVMValueRef,
  compare: LLVMValueRef,
  replacement: LLVMValueRef,
  success_ordering: u32,
  failure_ordering: u32,
  sync_scope: u32,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || pointer.is_null()
    || compare.is_null()
    || replacement.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned; operands, orderings, and scope were validated.
  ensure_built_value(unsafe {
    LLVMBuildAtomicCmpXchgSyncScope(
      builder,
      pointer,
      compare,
      replacement,
      success_ordering as LLVMAtomicOrdering,
      failure_ordering as LLVMAtomicOrdering,
      sync_scope as c_uint,
    )
  })
}

/// Sets the weak flag on an atomic compare-and-exchange instruction.
internal func raw_set_weak(
  cmp_xchg: LLVMValueRef,
  is_weak: bool,
) -> Result<(), Error> {
  if cmp_xchg.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let flag: LLVMBool = if is_weak { 1 } else { 0 };
  // The instruction is live and the public layer validated its opcode.
  unsafe { LLVMSetWeak(cmp_xchg, flag); }
  Result::Ok(())
}

/// Returns the weak flag of an atomic compare-and-exchange instruction.
internal func raw_get_weak(cmp_xchg: LLVMValueRef) -> Result<bool, Error> {
  if cmp_xchg.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let flag = unsafe { LLVMGetWeak(cmp_xchg) };
  Result::Ok(flag != 0)
}
