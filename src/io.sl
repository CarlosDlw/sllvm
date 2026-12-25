//! Owned LLVM memory buffers and atomic file output.
//!
//! [`MemoryBuffer`] owns bytes produced or read by LLVM and releases them
//! exactly once. [`write_file_atomic`] writes bytes to a sibling temporary file
//! and renames it over the destination, preserving the previous destination on
//! failure. Both APIs return typed errors and never expose raw handles.

module io;
