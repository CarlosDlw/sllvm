//! LLVM New Pass Manager optimization pipelines.
//!
//! [`PassBuilderOptions`] owns one LLVM pass-builder options object and
//! exposes typed setters for verifier behavior, debug logging, alias-analysis
//! pipelines, loop interleaving, loop and SLP vectorization, loop unrolling,
//! SCEV invalidation, LICM caps, call-graph profile processing, function
//! merging, and the inliner threshold. The alias-analysis pipeline buffer is
//! owned by the options object for its full lifetime because LLVM stores the
//! pointer without copying it.
//!
//! [`PassPipelinePreset`] names the standard optimization presets. LLVM 23
//! removed `default<Os>` and `default<Oz>`; sllvm runs those two presets by
//! applying `optsize` or `minsize` to every defined function and executing
//! `default<O2>`, matching LLVM's migration guidance. Combined pipelines that
//! still contain those removed preset tokens are rejected before LLVM can
//! terminate the process.
//!
//! `run_passes` and `run_passes_on_function` integrate a live
//! [`TargetMachine`](crate::target_machine::TargetMachine), validate the
//! pipeline text, verify the IR before LLVM is called, optionally verify the
//! module after the pipeline when `set_verify_each(true)` is active, and
//! conservatively invalidate every module handle epoch after each LLVM call.
//! The legacy pass manager is not wrapped.

module passes;
