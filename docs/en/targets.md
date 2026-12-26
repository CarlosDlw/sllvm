# Targets, triples, and TargetData

The `targets` module covers LLVM's process-global target registry, target and
triple lookup, host queries, and owned data layouts. The public API is pure
Seal: it exposes no raw pointers, C handles, or `unsafe` blocks, and every
fallible operation returns `Result<T, Error>`.

LLVM's target registry is process-global state. sllvm keeps no mutable global
state of its own: every public entry point checks the runtime LLVM version and
runs LLVM's idempotent backend initializers before it calls LLVM. The registry
is confined to one thread, matching the library's single-thread contract.
Target-machine creation, options, getters, module configuration, toggles, and
target-dependent attributes are documented in
[target_machine.md](target_machine.md).

## Initializing the target registry

`targets::initialize()` (also re-exported as `initialize_targets()`) checks the
runtime version and initializes every backend built into the linked `libLLVM`.
Calling it more than once is safe and does not duplicate registry entries.

```seal
use sllvm::initialize_targets;

initialize_targets()?;
```

`targets::initialize_native()` (also re-exported as
`initialize_native_targets()`) runs the same checks and initializer set, then
confirms that LLVM's default host triple resolves and that the host target
reports target-machine and assembly-backend support. A version mismatch returns
`ErrorKind::UnsupportedVersion`. A default triple that does not resolve returns
`ErrorKind::InvalidArgument` with LLVM's diagnostic. A host target without
target-machine or asm-backend support returns `ErrorKind::InvalidArgument` with
a message naming the triple.

```seal
use sllvm::initialize_native_targets;

initialize_native_targets()?;
```

Every public target, triple, host, `TargetData`, and `TargetMachine` entry point
performs the version check and full initialization internally. Callers can call
`initialize_targets()` and `initialize_native_targets()` explicitly to fail
early, but cannot use an uninitialized registry.

## Targets

`Target` is a borrowed `Copy` handle over one entry in LLVM's process-global
registry. It owns nothing, never needs disposal, and has no region parameter:
the entry stays valid for the process lifetime after initialization.

| Method | Behavior |
|--------|----------|
| `Target::all() -> Result<Vec<Target>, Error>` | Returns every registered target in registry order. Allocation failure returns `ErrorKind::AllocationFailed`. |
| `Target::by_name(name) -> Result<Target, Error>` | Looks up a target by registry name, such as `x86-64`. |
| `Target::from_triple(triple) -> Result<Target, Error>` | Resolves the target that supports `triple`; LLVM's lookup is the authority for triple syntax. |
| `Target::host() -> Result<Target, Error>` | Resolves the target for LLVM's default host triple. |
| `name() -> Result<String, Error>` | Returns an owned copy of the registry name. |
| `description() -> Result<String, Error>` | Returns an owned copy of the target description. |
| `has_jit() -> Result<bool, Error>` | Reports whether the target provides a JIT. |
| `has_target_machine() -> Result<bool, Error>` | Reports whether the target can create target machines. |
| `has_asm_backend() -> Result<bool, Error>` | Reports whether the target has an assembly backend for code emission. |
| `is_same(other) -> bool` | Reports whether both handles name the same registry target. |

Lookup validation:

- `Target::by_name("")` returns `ErrorKind::InvalidArgument` with
  `target name must not be empty`.
- An interior zero byte in a name or triple returns `ErrorKind::NulInString`
  with `interior zero byte at position N` before LLVM is called.
- `Target::by_name` with an unknown name returns `ErrorKind::InvalidArgument`
  with `unknown target name '<name>'`.
- `Target::from_triple` with an empty or unknown triple returns
  `ErrorKind::InvalidArgument` with LLVM's diagnostic message.

```seal
use sllvm::Target;

let host = Target::host()?;
let host_name = host.name()?;
assert(!host_name.is_empty());
assert(Target::by_name(host_name.as_str())?.is_same(host));
assert(host.has_target_machine()?);
assert(host.has_asm_backend()?);
let targets = Target::all()?;
let mut index = 0usize;
while index < targets.len() {
  let target = targets[index];
  let _ = target.description()?;
  let _ = target.has_jit()?;
  index += 1usize;
}
```

`name()` and `description()` copy LLVM's strings into owned Seal `String`
values before returning. Invalid UTF-8 from LLVM returns
`ErrorKind::InvalidUtf8`.

## Triples and host queries

The `targets` module provides four free functions. Each checks the runtime
version and initializes all backends first, copies the LLVM-owned result into
an owned `String`, and disposes the LLVM buffer with `LLVMDisposeMessage` on
every path.

| Function | Behavior |
|----------|----------|
| `host_triple() -> Result<String, Error>` | Returns LLVM's default target triple for the host. |
| `normalize_triple(triple) -> Result<String, Error>` | Normalizes a triple with LLVM's target triple normalizer. |
| `host_cpu_name() -> Result<String, Error>` | Returns LLVM's host CPU name. |
| `host_cpu_features() -> Result<String, Error>` | Returns LLVM's host CPU feature string. |

`normalize_triple` follows LLVM's normalizer: an interior zero byte returns
`ErrorKind::NulInString`, and an empty input is normalized to `unknown`.
`host_cpu_name()` and `host_cpu_features()` return the empty string when LLVM
reports one. Invalid UTF-8 returns `ErrorKind::InvalidUtf8`.

```seal
use sllvm::targets::host_cpu_features;
use sllvm::targets::host_cpu_name;
use sllvm::targets::host_triple;
use sllvm::targets::normalize_triple;

let triple = host_triple()?;
let normalized = normalize_triple(triple.as_str())?;
assert_eq!(normalize_triple(normalized.as_str())?.as_str(), normalized.as_str());
assert_eq!(normalize_triple("")?.as_str(), "unknown");
let cpu = host_cpu_name()?;
let features = host_cpu_features()?;
let _ = cpu;
let _ = features;
```

## TargetData

`TargetData` is an owned, context-independent data layout. It disposes its
LLVM allocation exactly once when dropped.

### Creation and strings

| Method | Behavior |
|--------|----------|
| `TargetData::from_layout(layout) -> Result<TargetData, Error>` | Creates a layout from a layout string through the same validation as `Module::set_data_layout`. |
| `TargetData::from_module(&Module) -> Result<TargetData, Error>` | Creates an independent snapshot of the module's current data layout. |
| `layout_string() -> Result<String, Error>` | Returns an owned copy of the canonical layout string. |

`from_layout` validation:

- An interior zero byte returns `ErrorKind::NulInString`.
- Non-printable ASCII, quotes, and backslashes return
  `ErrorKind::InvalidArgument` with
  `data layout must contain printable ASCII characters without quotes or backslashes`.
- A malformed layout returns `ErrorKind::InvalidArgument` with LLVM's parser
  message.
- An empty layout selects LLVM's default layout.
- An allocation failure returns `ErrorKind::AllocationFailed`.

`from_module` copies the module's current layout string and builds a new owned
layout, so later module layout changes and module disposal do not affect the
snapshot. A module with no layout set produces LLVM's default layout.

```seal
use sllvm::Context;
use sllvm::Module;
use sllvm::TargetData;

let context = Context::new()?;
let mut module = Module::new(&context, "layout")?;
module.set_data_layout("e-p:64:64-i64:64-n8:16:32:64-S128")?;
let snapshot = TargetData::from_module(&module)?;
let text = snapshot.layout_string()?;
let standalone = TargetData::from_layout(text.as_str())?;
let _ = standalone;
```

### Size and alignment queries

All type queries accept a borrowed `Type<'ctx>` from any context, because the
layout is independent of contexts and modules. Fixed-size types only: `void`,
function, label, metadata, token, x86_amx, opaque or unsized structs, and
scalable vectors return `ErrorKind::InvalidArgument` with
`type is not a fixed-size type` before LLVM is called.

| Method | Returns |
|--------|---------|
| `size_in_bits(ty)` | Total size in bits as `u64`. |
| `store_size(ty)` | Store size in bytes as `u64`, without tail padding. |
| `abi_size(ty)` | ABI size in bytes as `u64`, including tail padding needed for arrays. |
| `abi_alignment(ty)` | ABI alignment in bytes as `u32`. |
| `call_frame_alignment(ty)` | Call-frame alignment in bytes as `u32`. |
| `preferred_alignment(ty)` | Preferred alignment in bytes as `u32`. |
| `preferred_global_alignment(global)` | Preferred alignment in bytes of a live `GlobalVariable` as `u32`. |

`preferred_global_alignment` checks that the global-variable handle is still
current: a stale handle returns `ErrorKind::InvalidArgument` with
`global value is no longer valid`. A global whose value type is not fixed-size
returns `ErrorKind::InvalidArgument` with `type is not a fixed-size type`.

### Struct layout queries

Both queries require a struct type. A non-struct type returns
`ErrorKind::InvalidArgument` with `type is not a struct type`; an opaque or
unsized struct returns `ErrorKind::InvalidArgument` with
`type is not a fixed-size type`.

| Method | Returns |
|--------|---------|
| `element_at_offset(struct_ty, offset)` | The index of the struct element that contains `offset` as `u32`. |
| `offset_of_element(struct_ty, index)` | The byte offset of element `index` as `u64`. |

`element_at_offset` rejects an offset greater than or equal to the struct ABI
size with `ErrorKind::InvalidArgument` and
`offset is outside the struct size`. `offset_of_element` rejects an index
greater than or equal to the element count with `ErrorKind::InvalidArgument`
and `struct element index is out of range`. Empty structs reject every offset
and index with the same bounds errors.

### Pointers, byte order, and intptr types

| Method | Returns |
|--------|---------|
| `pointer_size()` | Default pointer size in bytes as `u32`. |
| `pointer_size_for_address_space(address_space)` | Pointer size in bytes for `address_space` as `u32`. |
| `byte_order()` | `ByteOrder` for the layout. |
| `intptr_type(&Context)` | Context-owned `Type<'ctx>` with the default pointer width. |
| `intptr_type_for_address_space(&Context, address_space)` | Context-owned `Type<'ctx>` with the pointer width for `address_space`. |

The intptr constructors use LLVM's non-deprecated in-context functions and
return types borrowed from the supplied context, so they follow that context's
region. They construct no new context state and leave the context usable.

`byte_order()` maps LLVM's two byte-ordering codes to `ByteOrder`:

- `ByteOrder::BigEndian` has code `0`.
- `ByteOrder::LittleEndian` has code `1`.
- `ByteOrder::Unknown(u32)` preserves any other code.

`ByteOrder` implements `Copy`, `Clone`, `PartialEq`, `Eq`, `code()`, and
`name()`, and is re-exported from the root facade. `name()` returns
`BigEndian`, `LittleEndian`, or `Unknown`. An LLVM code other than 0 or 1 from
the raw query returns `ErrorKind::InvalidArgument` with
`byte order code is not supported`.

```seal
use sllvm::ByteOrder;
use sllvm::Context;
use sllvm::TargetData;

let context = Context::new()?;
let data = TargetData::from_layout(
  "e-p:64:64-p270:32:32-i64:64-n8:16:32:64-S128",
)?;
let i32_type = context.int32_type()?;
assert_eq!(data.size_in_bits(i32_type)?, 32u64);
assert_eq!(data.abi_size(i32_type)?, 4u64);
assert_eq!(data.pointer_size()?, 8u32);
assert_eq!(data.pointer_size_for_address_space(270u32)?, 4u32);
let as270 = data.intptr_type_for_address_space(&context, 270u32)?;
assert(as270.is_same(i32_type));
assert(data.byte_order()? == ByteOrder::LittleEndian);
```

## Complete example

```seal
use sllvm::Context;
use sllvm::Error;
use sllvm::Target;
use sllvm::TargetData;
use sllvm::initialize_native_targets;

func host_layout() -> Result<TargetData, Error> {
  initialize_native_targets()?;
  let host = Target::host()?;
  let name = host.name()?;
  let _ = name;
  let context = Context::new()?;
  let data = TargetData::from_layout("")?;
  let i64_type = context.int64_type()?;
  assert(data.size_in_bits(i64_type)? == 64u64);
  assert(data.abi_alignment(i64_type)? == 8u32);
  let pointer = data.intptr_type(&context)?;
  assert(pointer.is_same(i64_type));
  Result::Ok(data)
}
```

## Errors

All 6a target operations return typed errors:

- `UnsupportedVersion` when the loaded LLVM major or minor differs from 23.1;
- `NulInString` for interior zero bytes in names, triples, or layout strings;
- `InvalidUtf8` when LLVM returns a string that is not valid UTF-8;
- `InvalidArgument` for empty or unknown target names, unknown triples,
  malformed layouts, wrong type categories, non-fixed-size types, out-of-range
  struct indexes or offsets, and unsupported byte-order codes;
- `AllocationFailed` when a Seal vector, string, or LLVM layout allocation
  fails;
- `NullHandle` when an internal raw handle is null.

## Safety model

- `Target` is `Copy` and never disposes the registry entry.
- `TargetData` is an owning wrapper with `Drop`; it never borrows a module or
  context and its queries do not keep references alive.
- `TargetData` layout operations start from an owned layout string or a module
  snapshot; both are independent copies.
- Every LLVM-allocated layout string and message is copied and disposed on
  every success and error path.
- Every query validates type categories, fixed-size status, struct membership,
  and bounds before calling LLVM, because LLVM may assert or terminate on
  invalid layout queries.
- No public signature exposes a raw pointer, C handle, or `unsafe`.
