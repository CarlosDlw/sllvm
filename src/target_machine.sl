//! LLVM target machines, typed machine options, codegen toggles, and
//! configuration of modules for a target machine.
//!
//! [`TargetMachineOptions`] owns one typed LLVM options object and sets CPU,
//! features, ABI, optimization level, relocation mode, and code model.
//! [`TargetMachine`] owns one LLVM target machine created from a live
//! [`crate::targets::Target`] and options, reads its identity and data layout,
//! configures modules with its target triple and layout, toggles codegen
//! behavior, and emits native objects or assembly to owned memory buffers or
//! atomically written files. Every fallible operation returns
//! `Result<T, Error>` and validates inputs before calling LLVM.
//!
//! `LLVMAddAnalysisPasses` is intentionally not wrapped: it requires the
//! removed legacy `LLVMPassManagerRef`, while sllvm targets LLVM's New Pass
//! Manager only. The New Pass Manager receives the target machine directly.

module target_machine;
