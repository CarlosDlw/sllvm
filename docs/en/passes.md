# Optimization and pass pipelines

The `passes` module wraps LLVM's New Pass Manager. It owns typed pass-builder
options, exposes standard optimization presets, runs module and function
pipelines, validates pipeline text before LLVM is called, and converts LLVM
pipeline diagnostics into `ErrorKind::PassPipelineFailed`. The removed legacy
pass manager is not wrapped.

## Pass builder options

`PassBuilderOptions` owns one LLVM options allocation and disposes it exactly
once on drop. Create it with `PassBuilderOptions::new()`. Every setter returns
`Result<(), Error>` and validates its input before calling LLVM.

| Setter | Effect |
|--------|--------|
| `set_verify_each(bool)` | Adds LLVM's VerifierPass and enables post-run module verification in sllvm. |
| `set_debug_logging(bool)` | Enables LLVM pass-builder debug logging. |
| `set_aa_pipeline(*str)` | Installs a custom alias-analysis pipeline. The string is copied into an owned buffer stored in `PassBuilderOptions` because LLVM keeps the pointer without copying it. Empty text returns `InvalidArgument` with `AA pipeline must not be empty`; an interior NUL returns `NulInString` with its byte offset. The previous pipeline stays installed on validation failure. |
| `set_loop_interleaving(bool)` | Enables or disables loop interleaving. |
| `set_loop_vectorization(bool)` | Enables or disables loop vectorization. |
| `set_slp_vectorization(bool)` | Enables or disables superword-level parallelism vectorization. |
| `set_loop_unrolling(bool)` | Enables or disables loop unrolling. |
| `set_forget_all_scev_in_loop_unroll(bool)` | Enables or disables forgetting all SCEV state during loop unrolling. |
| `set_licm_mssa_opt_cap(u32)` | Sets the LICM MSSA optimization cap. |
| `set_licm_mssa_no_acc_for_promotion_cap(u32)` | Sets the LICM MSSA no-accumulation-for-promotion cap. |
| `set_call_graph_profile(bool)` | Enables or disables call-graph profile processing. |
| `set_merge_functions(bool)` | Enables or disables function merging. |
| `set_inliner_threshold(i64)` | Sets the inliner threshold; values outside `-2147483648..=2147483647` return `InvalidArgument` with `inliner threshold must fit in a 32-bit signed integer`. |

The alias-analysis pipeline buffer stays alive for the options lifetime, so one
options object can be reused across repeated runs. Calling `set_aa_pipeline`
again replaces the buffer only after the new string is validated and installed.

## Pipeline presets

`PassPipelinePreset` is a `Copy` enum with `name()` and `pipeline()`:

| Preset | `name()` | `pipeline()` | Behavior |
|--------|----------|--------------|----------|
| `O0` | `O0` | `default<O0>` | No optimization pipeline. |
| `O1` | `O1` | `default<O1>` | Moderate optimization. |
| `O2` | `O2` | `default<O2>` | Standard optimization. |
| `O3` | `O3` | `default<O3>` | Aggressive optimization. |
| `Os` | `Os` | `default<Os>` | Applies `optsize` to every defined function, then runs `default<O2>`. |
| `Oz` | `Oz` | `default<Oz>` | Applies `minsize` to every defined function, then runs `default<O2>`. |

LLVM 23 removed `default<Os>` and `default<Oz>` as standalone pipeline tokens;
passing them directly to LLVM terminates the process with a fatal error. The
module runner recognizes the exact `default<Os>` and `default<Oz>` strings and
runs them through LLVM 23's documented migration path: it attaches `optsize` or
`minsize` to each defined function that does not already carry that attribute
and executes `default<O2>`. Declarations are left unchanged. A combined
pipeline that still contains either removed token, such as
`default<Os>,verify`, returns `ErrorKind::PassPipelineFailed` before LLVM is
called.

The preset strings are module pipelines. `run_passes_on_function` rejects
`default<...>` pipelines with `PassPipelineFailed` and
`module pipeline presets cannot run on a single function; use run_passes`; use
function pass names such as `instcombine` or `mem2reg,sroa` there.

## Running pipelines

```seal
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::run_passes;

let mut options = PassBuilderOptions::new()?;
options.set_verify_each(true)?;
options.set_loop_vectorization(true)?;
run_passes(&module, PassPipelinePreset::O2.pipeline(), &machine, &options)?;
```

`run_passes(module, pipeline, target_machine, options)` accepts a module
pipeline string in the same syntax as `opt -passes=...`. Common forms are:

| Pipeline | Purpose |
|----------|---------|
| `default<O0>` through `default<O3>` | Standard optimization levels. |
| `default<Os>` / `default<Oz>` | Size presets executed through `optsize` / `minsize` and `default<O2>`. |
| `function(instcombine,dce)` | Function pass pipeline applied to every function. |
| `function(mem2reg,sroa,instcombine)` | Promote memory and clean up scalar IR. |
| `function(loop-vectorize)` | Vectorize eligible loops. |
| `verify` | Run the module verifier. |
| `default<O2>,verify` | Standard optimization followed by the verifier pass. |

Validation and execution order:

1. Pipeline text is checked: empty text returns `InvalidArgument` with
   `pass pipeline must not be empty`; an interior NUL returns `NulInString`
   with its byte offset; removed preset tokens in combined pipelines return
   `PassPipelineFailed`.
2. The module is verified before LLVM is called. Invalid IR returns
   `VerifyFailed` without calling LLVM and without advancing handle epochs.
3. For exact `default<Os>` and `default<Oz>`, the size attribute is attached to
   every defined function.
4. `LLVMRunPasses` runs with the supplied live `TargetMachine` and options.
   Any returned `LLVMErrorRef` is consumed, its message is copied and disposed,
   and the failure is returned as `PassPipelineFailed` with that message. A
   missing message synthesizes `pass pipeline failed`.
5. Every module global, block, and instruction epoch advances conservatively
   after the LLVM call, on success and on failure. Handles captured before the
   run are stale and return typed errors; re-fetch them or run passes on a
   cloned module.
6. When `set_verify_each(true)` is active, the whole module is verified again
   after a successful run and returns `VerifyFailed` if the result is invalid.

`run_passes_on_function(function, pipeline, target_machine, options)` follows
the same validation and epoch rules for a single function. It first checks the
function handle epoch (`InvalidArgument` with `function is no longer valid`),
verifies the function before LLVM, runs a function pass pipeline, and bumps all
module handle epochs after the LLVM call. With `set_verify_each(true)` it
verifies the whole module after success.

The module object itself stays usable after a failed or successful pipeline;
only captured borrow handles become stale. The target machine and options must
stay alive for the call.

## Errors

| Condition | Kind and message |
|-----------|------------------|
| Empty pipeline | `InvalidArgument`: `pass pipeline must not be empty` |
| Interior NUL in pipeline | `NulInString`: `interior zero byte at position N` |
| Combined removed size preset | `PassPipelineFailed`: `LLVM 23 removed default<Os> and default<Oz>; run the exact preset pipeline or use default<O2> with optsize or minsize attributes` |
| Module preset passed to function runner | `PassPipelineFailed`: `module pipeline presets cannot run on a single function; use run_passes` |
| Invalid IR before the run | `VerifyFailed` with the LLVM verifier message |
| Invalid pass name or malformed pipeline | `PassPipelineFailed` with LLVM's copied diagnostic |
| Invalid IR after a run with `verify_each` | `VerifyFailed` with the LLVM verifier message |
| Stale function handle | `InvalidArgument`: `function is no longer valid` |
| Empty AA pipeline | `InvalidArgument`: `AA pipeline must not be empty` |
| Out-of-range inliner threshold | `InvalidArgument`: `inliner threshold must fit in a 32-bit signed integer` |

## End-to-end example

```seal
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::run_passes;
use sllvm::targets::host_triple;

func optimize_and_emit() -> Result<(), Error> {
  let context = Context::new()?;
  let mut module = Module::new(&context, "optimized")?;
  // Build IR here.
  let target = Target::host()?;
  let triple = host_triple()?;
  let mut machine_options = TargetMachineOptions::new()?;
  machine_options.set_optimization_level(CodeGenOptimizationLevel::None)?;
  let machine = TargetMachine::new(target, triple.as_str(), &machine_options)?;
  machine.configure_module(&mut module)?;

  let mut options = PassBuilderOptions::new()?;
  options.set_verify_each(true)?;
  options.set_loop_interleaving(true)?;
  options.set_loop_vectorization(true)?;
  options.set_slp_vectorization(true)?;
  options.set_loop_unrolling(true)?;
  run_passes(&module, PassPipelinePreset::O2.pipeline(), &machine, &options)?;
  module.verify()?;
  machine.emit_object_to_file(&module, "optimized.o")
}
```

The consumer links and runs the emitted object with the host compiler driver,
for example `cc optimized.o -o optimized` followed by `./optimized`. The test
`tests/pass_pipeline_e2e.sl` performs this whole `IR -> optimize -> emit object
-> link -> run` sequence with `std::process` for every preset and checks exit
status 55, proving equivalent program behavior at `O0`, `O1`, `O2`, `O3`,
`Os`, and `Oz`.
