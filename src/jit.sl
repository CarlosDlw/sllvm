//! Safe LLJIT execution: owned engines, module handoff, symbol lookup, and
//! typed entry calls.
//!
//! [`Jit`] owns one LLJIT instance and every module, context, and generated
//! code allocation it creates. Added IR, bitcode, and source modules are
//! parsed into a private context, configured for the JIT target, verified, and
//! transferred to the engine; the caller's context and module stay valid and
//! are never used asynchronously by LLVM.
//!
//! [`Jit::lookup`] returns a [`JitSymbol`] borrowed from the engine. The symbol
//! records the LLVM function signature observed when its module was added, and
//! the typed `call_*` methods invoke the entry through the exact C ABI only
//! when the recorded signature matches. The public API never exposes raw
//! pointers or requires `unsafe`; unsupported signatures, unresolved symbols,
//! duplicate definitions, and signature mismatches return typed errors.

module jit;
