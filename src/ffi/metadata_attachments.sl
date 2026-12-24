//! Internal instruction and global-object metadata attachment wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

/// One copied metadata attachment entry with its LLVM metadata handle.
struct RawMetadataEntry {
  internal kind: u32,
  internal metadata: LLVMMetadataRef,
}

func copy_metadata_entries(
  entries: LLVMValueMetadataEntryPtr,
  count: usize,
) -> Result<Vec<RawMetadataEntry>, Error> {
  let mut result = match Vec::<RawMetadataEntry>::try_with_capacity(count) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = 0usize;
  while index < count {
    // The entry array is live and `index` is within `count`.
    let kind = unsafe {
      LLVMValueMetadataEntriesGetKind(entries, index as c_uint)
    } as u32;
    // The entry array is live; entry metadata belongs to the owning context.
    let metadata = unsafe {
      LLVMValueMetadataEntriesGetMetadata(entries, index as c_uint)
    };
    if metadata.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    result.push(RawMetadataEntry {
      kind: kind,
      metadata: metadata,
    });
    index += 1usize;
  }
  Result::Ok(result)
}

/// Copies and disposes an LLVM-owned value-metadata entry array.
func collect_metadata_entries(
  entries: LLVMValueMetadataEntryPtr,
  count: size_t,
) -> Result<Vec<RawMetadataEntry>, Error> {
  let total = count as usize;
  if entries.is_null() {
    if total == 0usize {
      return Result::Ok(Vec::<RawMetadataEntry>::new());
    }
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let result: Result<Vec<RawMetadataEntry>, Error> = if total > MAX_CONSTANT_COUNT {
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many metadata attachments",
    ))
  } else {
    copy_metadata_entries(entries, total)
  };
  // The entry array is owned by this function and disposed exactly once.
  unsafe { LLVMDisposeValueMetadataEntries(entries); }
  result
}

/// Copies the non-debug metadata attachments of an instruction.
internal func raw_instruction_metadata_entries(
  instruction: LLVMValueRef,
) -> Result<Vec<RawMetadataEntry>, Error> {
  match require_instruction_handle(instruction) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut count: size_t = 0usize;
  // The instruction is live; LLVM returns its attachment entry array.
  let entries = unsafe {
    LLVMInstructionGetAllMetadataOtherThanDebugLoc(
      instruction,
      &mut count as *raw mut size_t,
    )
  };
  collect_metadata_entries(entries, count)
}

/// Copies all metadata attachments of a global object.
internal func raw_global_metadata_entries(
  global: LLVMValueRef,
) -> Result<Vec<RawMetadataEntry>, Error> {
  match require_global_object(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let mut count: size_t = 0usize;
  // The global object is live; LLVM returns its attachment entry array.
  let entries = unsafe {
    LLVMGlobalCopyAllMetadata(global, &mut count as *raw mut size_t)
  };
  collect_metadata_entries(entries, count)
}

/// Returns one attached metadata value of an instruction by kind id.
internal func raw_instruction_metadata(
  instruction: LLVMValueRef,
  kind_id: u32,
) -> Result<Option<LLVMMetadataRef>, Error> {
  match require_instruction_handle(instruction) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The instruction is live; LLVM returns null when the kind is absent.
  let value = unsafe { LLVMGetMetadata(instruction, kind_id as c_uint) };
  if value.is_null() {
    return Result::Ok(Option::None);
  }
  match raw_value_as_metadata(value) {
    Result::Ok(metadata) => Result::Ok(Option::Some(metadata)),
    Result::Err(error) => Result::Err(error),
  }
}

/// Sets an instruction metadata attachment to an MDNode.
internal func raw_instruction_set_metadata(
  context: LLVMContextRef,
  instruction: LLVMValueRef,
  kind_id: u32,
  metadata: LLVMMetadataRef,
) -> Result<(), Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  match require_instruction_handle(instruction) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !metadata_kind_is_mdnode(raw_metadata_kind(metadata)) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata attachment value must be an MDNode",
    ));
  }
  let metadata_value = match raw_metadata_as_value(context, metadata) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The instruction is live and `metadata_value` belongs to its context.
  unsafe { LLVMSetMetadata(instruction, kind_id as c_uint, metadata_value); }
  Result::Ok(())
}

/// Erases an instruction metadata attachment of `kind_id`.
internal func raw_instruction_erase_metadata(
  instruction: LLVMValueRef,
  kind_id: u32,
) -> Result<(), Error> {
  match require_instruction_handle(instruction) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // A null metadata value erases the attachment for this kind.
  unsafe {
    LLVMSetMetadata(
      instruction,
      kind_id as c_uint,
      0usize as LLVMValueRef,
    );
  }
  Result::Ok(())
}

/// Returns one attached metadata value of a global object by kind id.
internal func raw_global_metadata(
  global: LLVMValueRef,
  kind_id: u32,
) -> Result<Option<LLVMMetadataRef>, Error> {
  let entries = match raw_global_metadata_entries(global) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut index = 0usize;
  while index < entries.len() {
    if entries[index].kind == kind_id {
      return Result::Ok(Option::Some(entries[index].metadata));
    }
    index += 1usize;
  }
  Result::Ok(Option::None)
}

/// Sets a global-object metadata attachment to an MDNode.
internal func raw_global_set_metadata(
  global: LLVMValueRef,
  kind_id: u32,
  metadata: LLVMMetadataRef,
) -> Result<(), Error> {
  match require_global_object(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if metadata.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if !metadata_kind_is_mdnode(raw_metadata_kind(metadata)) {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata attachment value must be an MDNode",
    ));
  }
  // The global object is live and `metadata` is an MDNode handle.
  unsafe {
    LLVMGlobalSetMetadata(global, kind_id as c_uint, metadata);
  }
  Result::Ok(())
}

/// Erases a global-object metadata attachment of `kind_id`.
internal func raw_global_erase_metadata(
  global: LLVMValueRef,
  kind_id: u32,
) -> Result<(), Error> {
  match require_global_object(global) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  // The global object is live; missing kinds are ignored by LLVM.
  unsafe { LLVMGlobalEraseMetadata(global, kind_id as c_uint); }
  Result::Ok(())
}
