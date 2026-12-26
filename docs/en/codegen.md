# Native code emission

`TargetMachine` emits native object files and assembly text from a verified
`Module`. The public API is pure Seal: emission returns an owned
`MemoryBuffer` or writes a file atomically, and no raw pointers, C handles, or
`unsafe` blocks appear in signatures. Every fallible operation returns
`Result<T, Error>`.

LLVM's path-based `LLVMTargetMachineEmitToFile` is neither declared nor called.
Emission always uses `LLVMTargetMachineEmitToMemoryBuffer` first, so the
destination file changes only after emission succeeds.

## CodeGenFileType

`CodeGenFileType` mirrors LLVM's `LLVMCodeGenFileType` codes and is re-exported
from the root facade. It implements `Copy`, `Clone`, `PartialEq`, `Eq`,
`code()`, and `name()`.

| Variant | Code |
|---------|------|
| `Assembly` | 0 (`LLVMAssemblyFile`) |
| `Object` | 1 (`LLVMObjectFile`) |
| `Unknown(u32)` | preserved numeric code |

Equality is exact: `Unknown(0)` never equals `Assembly`, and `Unknown(1)`
never equals `Object`. An `Unknown` value passed to emission returns
`ErrorKind::InvalidArgument` with
`codegen file type code is not supported` before any compatibility check or
LLVM call. The FFI layer rejects raw codes other than 0 and 1 for the same
reason: LLVM's C switch silently falls back to object output for unknown
values.

## Emission methods

Emission borrows the module shared, like `Module::link_from`, because module
mutation goes through LLVM interior handles. The machine must live while the
call runs.

| Method | Result |
|--------|--------|
| `emit_to_memory_buffer(module, file_type)` | `Result<MemoryBuffer, Error>` |
| `emit_object_to_memory_buffer(module)` | `Result<MemoryBuffer, Error>` |
| `emit_assembly_to_memory_buffer(module)` | `Result<MemoryBuffer, Error>` |
| `emit_to_file(module, file_type, path)` | `Result<(), Error>` |
| `emit_object_to_file(module, path)` | `Result<(), Error>` |
| `emit_assembly_to_file(module, path)` | `Result<(), Error>` |

The returned `MemoryBuffer` owns LLVM's newly allocated buffer without a second
copy and disposes it exactly once when dropped. `bytes()` exposes a borrowed
byte view; `to_vec()` copies the bytes into a `Vec<u8>`.

File methods emit into a `MemoryBuffer` and then pass its bytes to
`write_file_atomic`. The destination is replaced only after successful
emission and is preserved on every failure. Temporary sibling files are removed
and the previous destination stays on any failure.

## Validation order

Each emission call runs these checks in order:

1. `file_type` is converted to code 0 or 1. `Unknown` returns `InvalidArgument`
   with `codegen file type code is not supported`.
2. The module target triple must be non-empty. Otherwise emission returns
   `EmitFailed` with
   `module target triple is empty; call configure_module before emitting`.
3. The module data layout must be non-empty. Otherwise emission returns
   `EmitFailed` with
   `module data layout is empty; call configure_module before emitting`.
4. The module's normalized target triple must equal the machine's normalized
   triple. A mismatch returns `EmitFailed` with
   `module target triple does not match target machine triple`.
5. The module's canonical data-layout string (parsed through
   `TargetData::from_layout`) must equal the machine's canonical layout string.
   A mismatch returns `EmitFailed` with
   `module data layout does not match target machine data layout`.
6. `module.verify()` runs next. An invalid module returns `VerifyFailed` with
   LLVM's diagnostic, without calling the emitter.
7. LLVM emits into a memory buffer. Failure returns `EmitFailed` with LLVM's
   copied diagnostic message, or `target machine emission failed` when LLVM
   supplies none. Any returned out-buffer and error message are disposed.

Compatibility checks and verification run before LLVM can reach codegen
assertions or partially modify the module.

## Handle invalidation

After any call into LLVM's emitter, on success or failure, every module global,
block, and instruction epoch advances conservatively. LLVM's codegen pipeline
can mutate IR and unconditionally replaces the module data layout with the
machine layout, so handles captured before emission are stale.

Stale handles return `InvalidArgument` with:

- `function is no longer valid` for function handles;
- `basic block is no longer valid` for block handles;
- `value is no longer valid` for instruction-backed value handles.

Re-fetch handles after emission, or emit from a `Module::clone()` copy and keep
the original module and its handles valid. An emission rejected before the LLVM
call (unknown file type, compatibility gate, or verification failure) does not
advance epochs.

## Example

```seal
use sllvm::CodeGenFileType;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::targets::host_triple;

func emit_answer() -> Result<(), Error> {
  let context = Context::new()?;
  let mut module = Module::new(&context, "answer")?;
  // Build and verify the module here (see the builder guide).
  let target = Target::host()?;
  let triple = host_triple()?;
  let mut options = TargetMachineOptions::new()?;
  options.set_optimization_level(CodeGenOptimizationLevel::Default)?;
  let machine = TargetMachine::new(target, triple.as_str(), &options)?;
  machine.configure_module(&mut module)?;
  let object = machine.emit_object_to_memory_buffer(&module)?;
  let assembly = machine.emit_assembly_to_memory_buffer(&module)?;
  assert(!object.is_empty());
  assert(!assembly.is_empty());
  machine.emit_object_to_file(&module, "answer.o")?;
  machine.emit_assembly_to_file(&module, "answer.s")?;
  machine.emit_to_file(&module, CodeGenFileType::Object, "answer-copy.o")
}
```

## Cross-target emission and debug sections

A target machine created for a non-host triple with target-machine and
asm-backend support emits objects for that target. For example, an AArch64
machine emits an ELF64 relocatable object with machine field 183, while an
x86_64 host object has machine field 62. Object and assembly emission use the
same compatibility gate, so `configure_module` must run for the cross machine.

Modules built with `DIBuilder` and attached debug locations emit standard DWARF
sections. A host object emitted from a complete debug module contains
`.debug_info`, `.debug_abbrev`, and `.debug_line`, in addition to the code and
symbol sections.

## Toolchain notes

LLVM 23 assembly output can contain `.prefalign` directives for preferred
alignment. Use an assembler that supports them, such as clang's integrated
assembler. GNU as 2.47 rejects `.prefalign`; linking the emitted object with the
system `cc` still works. sllvm never invokes a linker or runs emitted programs;
consumer tests and applications choose their own linker driver through
`std::process`.
