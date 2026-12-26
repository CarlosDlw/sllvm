# Target machines

The `target_machine` module covers owned target-machine options, target-machine
creation and lifecycle, getters, owned data layouts, module configuration,
codegen toggles, target-dependent function attributes, and native object or
assembly emission. The public API is pure Seal: no raw pointers, C handles, or
`unsafe` blocks appear in signatures, and every fallible operation returns
`Result<T, Error>`.

`TargetMachineOptions` and `TargetMachine` are owned values with `Drop`; both
are independent of LLVM contexts and modules and dispose their LLVM allocation
exactly once. Every creation and getter path checks the runtime LLVM version
and initializes all backends through the same internal path as `targets`.

## Codegen enums

Five typed enums mirror LLVM's codegen codes. Each implements `Copy`, `Clone`,
`PartialEq`, `Eq`, `code()`, and `name()`, and is re-exported from the root
facade. Equality is exact: an `Unknown` variant never equals a known variant.

| Enum | Variants (code) |
|------|-----------------|
| `CodeGenOptimizationLevel` | `None` (0), `Less` (1), `Default` (2), `Aggressive` (3), `Unknown(u32)` |
| `CodeGenFileType` | `Assembly` (0), `Object` (1), `Unknown(u32)` |
| `RelocationMode` | `Default` (0), `Static` (1), `PIC` (2), `DynamicNoPic` (3), `ROPI` (4), `RWPI` (5), `ROPI_RWPI` (6), `Unknown(u32)` |
| `CodeModel` | `Default` (0), `JITDefault` (1), `Tiny` (2), `Small` (3), `Kernel` (4), `Medium` (5), `Large` (6), `Unknown(u32)` |
| `GlobalISelAbortMode` | `Enable` (0), `Disable` (1), `DisableWithDiag` (2), `Unknown(u32)` |

`name()` returns the variant name, or `Unknown` for preserved codes. Option
setters and the abort-mode setter reject every unknown code with
`ErrorKind::InvalidArgument` before LLVM is called, because LLVM's C setters
silently ignore or default out-of-range values.

## TargetMachineOptions

`TargetMachineOptions::new()` creates an owned empty option set. It returns
`ErrorKind::AllocationFailed` if LLVM returns a null allocation.

| Method | Behavior |
|--------|----------|
| `new() -> Result<TargetMachineOptions, Error>` | Creates empty options with allocated LLVM options storage. |
| `set_cpu(cpu) -> Result<(), Error>` | Sets the CPU name; the empty string is forwarded unchanged. |
| `set_features(features) -> Result<(), Error>` | Sets the comma-separated feature string; the empty string is forwarded unchanged. |
| `set_abi(abi) -> Result<(), Error>` | Sets the target ABI name; the empty string is forwarded unchanged. |
| `set_optimization_level(level) -> Result<(), Error>` | Sets the codegen optimization level. |
| `set_relocation_mode(mode) -> Result<(), Error>` | Sets the relocation mode. |
| `set_code_model(model) -> Result<(), Error>` | Sets the code model. |

String setters reject an interior zero byte with `ErrorKind::NulInString` and
`interior zero byte at position N` before LLVM is called. Unknown enum codes
return `InvalidArgument` with:

- `codegen optimization level code is not supported`;
- `relocation mode code is not supported`;
- `code model code is not supported`.

## Creating a TargetMachine

`TargetMachine::new(target, triple, options)` creates an owned machine for a
resolved registry `Target`. Validation happens in this order:

1. The runtime LLVM version is checked and every backend is initialized;
   mismatches return `UnsupportedVersion`.
2. An empty triple returns `InvalidArgument` with
   `target triple must not be empty`.
3. `Target::from_triple(triple)` resolves the triple; NUL bytes return
   `NulInString`, and unknown triples return `InvalidArgument` with LLVM's
   diagnostic. Unknown-triple syntax is delegated to LLVM.
4. If the resolved target is not the same registry target as `target`, the
   result is `InvalidArgument` with
   `target does not support triple '<triple>'`.
5. If the target reports no target-machine support, the result is
   `InvalidArgument` with
   `target for triple '<triple>' has no target machine support`.
6. LLVM creates the machine with the typed options. A null result returns
   `InvalidArgument` with
   `failed to create target machine for triple '<triple>'`.

The LLVM 23.1 `LLVMTargetMachineOptions` API (`LLVMCreateTargetMachineOptions`,
its setters, `LLVMCreateTargetMachineWithOptions`, and
`LLVMDisposeTargetMachineOptions`) is used; the legacy convenience function
`LLVMCreateTargetMachine` is not used.

## Getters and data layouts

| Method | Returns | Behavior |
|--------|---------|----------|
| `target()` | `Result<Target, Error>` | Returns the registry target used by the machine. |
| `triple()` | `Result<String, Error>` | Returns an owned copy of the normalized triple. |
| `cpu()` | `Result<String, Error>` | Returns an owned copy of the CPU name; empty when LLVM reports empty. |
| `features()` | `Result<String, Error>` | Returns an owned copy of the feature string; empty when LLVM reports empty. |
| `data_layout()` | `Result<TargetData, Error>` | Returns an owned `TargetData` derived from the machine. |

`data_layout()` takes ownership of `LLVMCreateTargetDataLayout`'s new
`DataLayout` allocation and disposes it exactly once when the returned
`TargetData` is dropped. The layout is independent of the machine and can be
compared with `TargetData::from_layout` and `TargetData::from_module` snapshots
through `layout_string()`.

## Configuring a module

`configure_module(&mut module)` writes the machine's triple and canonical data
layout into a module:

1. It snapshots the module's previous target triple.
2. It sets the machine triple.
3. It sets the machine data-layout string.

If setting the layout fails, the previous triple is restored and the layout
error is returned. On success the module has the machine's triple and layout
and can be verified or emitted with it. The module must be mutable because both
setters mutate it.

```seal
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Module;
use sllvm::RelocationMode;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::targets::host_triple;

let host = Target::host()?;
let triple = host_triple()?;
let mut options = TargetMachineOptions::new()?;
options.set_optimization_level(CodeGenOptimizationLevel::Default)?;
options.set_relocation_mode(RelocationMode::PIC)?;
options.set_cpu("")?;
options.set_features("")?;
options.set_abi("")?;
let machine = TargetMachine::new(host, triple.as_str(), &options)?;
let machine_triple = machine.triple()?;
let layout = machine.data_layout()?;
let layout_text = layout.layout_string()?;
let context = Context::new()?;
let mut module = Module::new(&context, "configured")?;
machine.configure_module(&mut module)?;
assert_eq!(module.target_triple()?.as_str(), machine_triple.as_str());
assert_eq!(module.data_layout()?.as_str(), layout_text.as_str());
module.verify()?;
```

## Codegen toggles

Boolean toggles are infallible and have no return value:

| Method | Effect |
|--------|--------|
| `set_asm_verbosity(verbose: bool)` | Enables or disables assembly verbosity. |
| `set_fast_isel(enable: bool)` | Enables or disables fast instruction selection. |
| `set_global_isel(enable: bool)` | Enables or disables global instruction selection. |
| `set_machine_outliner(enable: bool)` | Enables or disables the machine outliner. |

`set_global_isel_abort(mode: GlobalISelAbortMode) -> Result<(), Error>` sets the
global instruction-selection abort mode. An `Unknown` variant returns
`InvalidArgument` with `global ISel abort mode code is not supported` before
LLVM is called.

`LLVMAddAnalysisPasses` is intentionally not wrapped. It requires a legacy
`LLVMPassManagerRef`, and sllvm excludes the legacy pass manager. Phase 7
integrates the target machine directly with the new pass manager through
`LLVMRunPasses` and `LLVMRunPassesOnFunction` from the `passes` module; see
[passes.md](passes.md) for `PassBuilderOptions`, presets, pipeline runners,
and stale-handle rules.

## Native object and assembly emission

`TargetMachine` emits verified modules to owned memory buffers or atomic files
with `emit_to_memory_buffer`, `emit_object_to_memory_buffer`,
`emit_assembly_to_memory_buffer`, `emit_to_file`, `emit_object_to_file`, and
`emit_assembly_to_file`. Emission borrows the module shared because mutation
goes through LLVM interior handles; compatibility checks require a configured
module with matching normalized triple and canonical data layout, verification
runs before LLVM, and every LLVM emission call advances all module handle
epochs. `LLVMTargetMachineEmitToFile` is never declared or used. See
[codegen.md](codegen.md) for the complete validation order, error messages,
handle invalidation, cross-target and debug-section behavior, and examples.

## Target-dependent function attributes

`Function::add_target_dependent_attr(name, value)` adds a target-dependent
attribute to a live function using LLVM's
`LLVMAddTargetDependentFunctionAttr`. Common names include `target-cpu`,
`target-features`, `target-abi`, and `tune-cpu`. An empty value is allowed and
creates a boolean attribute.

Validation happens before LLVM is called:

- a stale function handle returns `InvalidArgument` with
  `function is no longer valid`;
- an empty name returns `InvalidArgument` with
  `target-dependent attribute name must not be empty`;
- an interior zero byte in the name or value returns `NulInString` with
  `interior zero byte at position N`.

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Module;
use sllvm::Type;

let context = Context::new()?;
let module = Module::new(&context, "attrs")?;
let void_type = context.void_type()?;
let params: [Type; 0] = [];
let function_type = context.function_type(void_type, &params[..], false)?;
let function = module.add_function("entry", function_type)?;
let entry = function.append_basic_block("entry.block")?;
let mut builder = Builder::new(&module)?;
builder.position_at_end(entry)?;
let _ = builder.build_ret_void()?;
drop(builder);
function.add_target_dependent_attr("target-cpu", "x86-64")?;
function.add_target_dependent_attr("target-features", "-sse2")?;
function.add_target_dependent_attr("target-abi", "")?;
let ir = module.print_to_string()?;
assert(ir.as_str().contains("\"target-cpu\"=\"x86-64\""));
module.verify()?;
```

## Errors and safety

All operations return typed errors:

- `UnsupportedVersion` when the loaded LLVM major or minor differs from 23.1;
- `NulInString` for interior zero bytes in triples, option strings, attribute
  names, and attribute values;
- `InvalidUtf8` when LLVM returns a string that is not valid UTF-8;
- `InvalidArgument` for empty triples, unknown triples, target/triple
  mismatches, targets without target-machine support, null machine allocation,
  unknown option or abort-mode codes, stale function handles, and empty
  attribute names;
- `AllocationFailed` when an options or data-layout allocation fails;
- `EmitFailed` for unconfigured module emission, triple or data-layout
  mismatch, and LLVM emission failures;
- `VerifyFailed` when an emitted module fails verification before LLVM;
- `IoFailed` when atomic emission file output fails;
- `NullHandle` when an internal raw handle is null.

Safety invariants:

- `TargetMachineOptions` owns its options and disposes it once with
  `LLVMDisposeTargetMachineOptions`.
- `TargetMachine` owns its machine and disposes it once with
  `LLVMDisposeTargetMachine`.
- `target()`, `triple()`, `cpu()`, `features()`, and `data_layout()` validate
  the machine handle before calling LLVM.
- Every LLVM-owned string is copied and its message disposed on every path.
- Toggle wrappers are null-safe; raw handles and `unsafe` stay inside the
  private FFI layer, where every `unsafe` block documents its invariant.
- No public signature exposes a raw pointer, C scalar, opaque LLVM handle, or
  `unsafe`.
