//! Public wrappers for LLVM 23.1 property, comparison, atomic, tail-call,
//! debug-information, and byte-order enums and flag masks.
//!
//! Each enum mirrors the LLVM C enum codes. Unknown numeric codes are
//! preserved through `Unknown(u32)` on getters; setters reject them with a
//! typed `InvalidArgument` error before calling LLVM.

module enums;

/// Compares two byte strings without relying on a string operator.
func enum_text_eq(left: *str, right: *str) -> bool {
  let a = left.as_bytes();
  let b = right.as_bytes();
  if a.len() != b.len() {
    return false;
  }
  let mut index = 0usize;
  while index < a.len() {
    if a[index] != b[index] {
      return false;
    }
    index += 1usize;
  }
  true
}
