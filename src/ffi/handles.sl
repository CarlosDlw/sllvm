//! Opaque LLVM handle types and C ABI spellings used by the private FFI layer.
//!
//! Each `extern type` names one C opaque structure. A typedef alias gives the
//! handle its C spelling, and the compiler prevents one handle type from being
//! passed as another. The built-in C scalar names (`c_int`, `c_uint`, `size_t`,
//! `c_char`, `c_void`) are used directly in prototypes; `LLVMBool` is the one
//! C typedef with a non-built-in spelling.

module ffi;

/// C `int` used by LLVM C functions that return a boolean status.
internal type LLVMBool = c_int;

/// C `struct LLVMOpaqueError *`, the owned error handle.
extern type LLVMOpaqueError;
internal type LLVMErrorRef = *raw mut LLVMOpaqueError;

/// C `struct LLVMOpaqueMemoryBuffer *`, the owned memory-buffer handle.
extern type LLVMOpaqueMemoryBuffer;
internal type LLVMMemoryBufferRef = *raw mut LLVMOpaqueMemoryBuffer;

/// C `struct LLVMTarget *`, a borrowed target descriptor.
extern type LLVMOpaqueTarget;
internal type LLVMTargetRef = *raw mut LLVMOpaqueTarget;
