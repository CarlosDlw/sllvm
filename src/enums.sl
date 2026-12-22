//! Public wrappers for LLVM 23.1 global-value and function enums.
//!
//! Each enum mirrors the LLVM C enum codes. Unknown numeric codes are
//! preserved through `Unknown(u32)` on getters; setters reject them with a
//! typed `InvalidArgument` error before calling LLVM.

module enums;
