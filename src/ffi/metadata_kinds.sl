//! Metadata kind identifiers and kind classification.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Returns the metadata kind code of a live non-null metadata handle.
///
/// Callers hold a validated metadata handle; `Metadata::from_raw` rejects null
/// handles before they can reach this function.
internal func raw_metadata_kind(metadata: LLVMMetadataRef) -> u32 {
  // The metadata handle is live and non-null by public-handle construction.
  unsafe { LLVMGetMetadataKind(metadata) as u32 }
}

/// Registers or looks up a metadata kind id in `context`.
///
/// The name must be non-empty, must not start with `!`, must contain no
/// interior zero byte, and must fit in LLVM's unsigned kind-name length.
internal func raw_metadata_kind_id(
  context: LLVMContextRef,
  name: *str,
) -> Result<u32, Error> {
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let bytes = name.as_bytes();
  if bytes.len() > MAX_CONSTANT_COUNT {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "metadata kind name is too long",
    ));
  }
  let c_name = match metadata_name_c_string(name, "metadata kind name") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The context is live and `c_name` holds exactly `bytes.len()` name bytes.
  let id = unsafe {
    LLVMGetMDKindIDInContext(
      context,
      c_name.as_c_char_ptr(),
      c_name.len() as c_uint,
    )
  };
  Result::Ok(id as u32)
}

/// Reports whether `kind` is one of the metadata node kinds in the baseline.
func metadata_kind_is_mdnode(kind: u32) -> bool {
  // LLVM 23.1 kinds 4..=37 are MDTuple and its debug-node subclasses; kinds
  // 0..=3 are MDString, value-as-metadata kinds, and placeholders.
  kind >= 4u32 && kind <= 37u32
}
