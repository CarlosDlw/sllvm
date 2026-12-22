# sllvm

sllvm is a safe Seal wrapper for the LLVM C API. It lets Seal programs build
LLVM IR through an idiomatic public API: modules, types, functions, basic
blocks, typed values, and an instruction builder.

The public API is pure, safe Seal. It uses regions, `Result` errors, borrowed
`Copy` handles, and owning values with `Drop`. Raw pointers, C handles, C
strings, and `unsafe` blocks stay inside the private FFI layer. Callers never
write `unsafe` or touch LLVM's C ABI.

The library targets LLVM 23.1 and is confined to one thread. It keeps no
mutable global state.

## Status

The phase 0 foundation, the core IR slice of phase 1, phase 2, and phase 3
slice 3a (enums, function properties, globals, aliases, IFuncs, comdats,
block editing, and the generic `Value` handle) are implemented and tested.
Current public capabilities:

- `Error` and `ErrorKind` for typed, fallible operations with LLVM messages;
- LLVM version checks and idempotent target-registry initialization;
- `Context` ownership with options and opt-in diagnostic capture;
- `Type` handles, `TypeKind`, type constructors for integers, bytes, half and
  bfloat floats, float formats, pointers, functions, literal and identified
  structs with named lookup and body updates, arrays, fixed and scalable
  vectors, target extension types, label, metadata, token, and x86_amx, plus
  classification, struct, and target-extension queries;
- `Module` ownership, metadata, validated data layout, IR verification, and
  IR text printing;
- `Function`, `Parameter`, and `BasicBlock` declarations, lookups, naming,
  basic-block creation, insertion, movement, validated deletion, neighbor and
  terminator queries, predecessors, instruction iteration, and function
  properties (linkage, visibility, DLL storage, unnamed address, calling
  convention, alignment, section, GC name, personality, and comdat);
- typed property enums `Linkage`, `Visibility`, `DLLStorageClass`,
  `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, and `ComdatSelectionKind`;
- `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, and `Comdat` creation,
  lookup, iteration, properties, initializers, thread-local modes, validated
  deletion, and module epochs that reject stale handles;
- `Value` as a universal module value handle with kind, type, name, printing,
  constant checks, typed conversions, and `Module::value_of_constant`;
- `IntValue`, `FunctionValue`, and `InstructionValue` typed value handles;
- `ConstantValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags`, and `RealConstant`
  for scalar, string, aggregate, data-array, vector, pointer-auth, size, and
  constant-expression constructors, queries, and printing;
- `InlineAsmValue` and `InlineAsmDialect` for inline assembly;
- `BlockAddressValue` for module-owned block addresses;
- `Metadata` and `MetadataValue` for metadata strings, nodes, and
  metadata-as-value handles;
- `Builder` for insertion positions, integer constants, integer arithmetic,
  direct and vararg calls, branches, returns, and unreachable terminators.

Not yet implemented: attributes and the remaining builder instruction families,
optimization passes, target machines and code generation, full metadata and
debug information, IR parsing and bitcode, module linking, and JIT execution.

## Example

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::Type;

func build_answer(context: *Context) -> Result<(), Error> {
  let module = Module::new(context, "answer")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 0] = [];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("answer", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let forty_two = builder.int_constant(i32_type, 42)?;
  builder.build_ret(forty_two)?;
  module.verify()?;
  Result::Ok(())
}
```

The module verifies and contains a function named `answer` whose entry block
returns `i32 42`.

## Documentation

- [English documentation](docs/en/README.md)
- [Documentação em português do Brasil](docs/pt_br/README.md)

Guides cover the context, types, constants and constant expressions, modules,
functions, globals and property enums, basic blocks, typed values, generic
`Value`, and builder in both languages.

## Project layout

| Path | Contents |
|------|----------|
| `src/` | Public Seal modules and the private `ffi` layer. |
| `src/ffi/` | LLVM C declarations, opaque handles, conversions, and safe FFI wrappers. |
| `tests/` | Consumer integration tests for the public API. |
| `docs/en/` | User documentation in English. |
| `docs/pt_br/` | User documentation in Brazilian Portuguese. |

## Design contract

- The public API contains no raw pointers, C scalar types, opaque LLVM handles,
  or `unsafe`.
- Seal regions tie handles to their owning context or module.
- Owned LLVM objects implement `Drop`; borrowed handles are `Copy` and never
  free LLVM memory.
- Every fallible operation returns `Result<T, Error>` with a stable error kind
  and, when available, a copied LLVM diagnostic message.
- Invalid arguments, cross-context or cross-module misuse, NUL names, and
  invalid IR are rejected before LLVM can reach an assertion or undefined
  behavior.
- All `extern "c"` declarations, raw pointer conversions, and `unsafe` blocks
  live in the private FFI layer.
