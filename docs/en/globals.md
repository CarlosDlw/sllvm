# Enums, globals, aliases, IFuncs, and comdats

Global values and properties use typed enums and borrowed `Copy` handles owned
by a module. Public APIs contain no raw pointers, C handles, or `unsafe`.

## Property enums

`Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`,
`ThreadLocalMode`, and `ComdatSelectionKind` mirror the LLVM 23.1 C enum codes.
Each enum has `code()` and `name()`, implements `Copy`, `Clone`, `PartialEq`,
`Eq`, and `Format<Human>`, and keeps unrecognized numeric codes in
`Unknown(u32)`. Equality distinguishes `Unknown(0)` from a named variant with
code zero.

Setters reject `Unknown` codes before calling LLVM with
`ErrorKind::InvalidArgument` and one of these messages:

- `linkage code is not supported`
- `visibility code is not supported`
- `dll storage class code is not supported`
- `unnamed address code is not supported`
- `calling convention code is not supported`
- `thread local mode code is not supported`
- `comdat selection kind code is not supported`

`CallingConv` covers every code defined by LLVM 23.1, from `C` (0) through the
target-specific calling conventions, including `CxxFastTls` (17),
`AmdGpuVs` (91), and the AArch64, AMDGPU, ARM, AVR, MSP430, NVPTX, PPC, RISCV,
SPIR-V, SystemZ, WebAssembly, XCore, and M68k codes.

## Function properties

| Method | Result | Meaning |
|--------|--------|---------|
| `linkage()` / `set_linkage(value)` | `Result<Linkage, Error>` / `Result<(), Error>` | Linkage of the function. |
| `visibility()` / `set_visibility(value)` | `Result<Visibility, Error>` / `Result<(), Error>` | Symbol visibility. |
| `dll_storage_class()` / `set_dll_storage_class(value)` | `Result<DLLStorageClass, Error>` / `Result<(), Error>` | DLL storage class. |
| `unnamed_address()` / `set_unnamed_address(value)` | `Result<UnnamedAddr, Error>` / `Result<(), Error>` | Unnamed-address mode. |
| `alignment()` / `set_alignment(bytes)` | `Result<u32, Error>` / `Result<(), Error>` | Alignment in bytes; zero clears it, and non-zero values must be powers of two. |
| `section()` / `set_section(name)` | `Result<String, Error>` / `Result<(), Error>` | Section name; empty clears it. |
| `calling_convention()` / `set_calling_convention(value)` | `Result<CallingConv, Error>` / `Result<(), Error>` | Calling convention. |
| `gc_name()` / `set_gc_name(name)` | `Result<String, Error>` / `Result<(), Error>` | GC strategy name; empty clears it. |
| `personality()` / `set_personality(function)` / `clear_personality()` | `Result<Option<FunctionValue>, Error>` / `Result<(), Error>` | Exception personality; clear restores `None`. |
| `comdat()` / `set_comdat(comdat)` / `clear_comdat()` | `Result<Option<Comdat>, Error>` / `Result<(), Error>` | Attached comdat. |
| `to_value()` | `Result<Value, Error>` | Generic value view. |

A declaration cannot receive a personality; it returns
`ErrorKind::InvalidArgument` with
`function declaration cannot have a personality`. A personality function from
another module returns `ErrorKind::WrongOwner` with
`personality function belongs to a different LLVM module`. A comdat from
another module returns `ErrorKind::WrongOwner` with
`comdat belongs to a different LLVM module`. NUL bytes in names or sections
return `ErrorKind::NulInString` without changing state.

## Global variables

`module.add_global(name, value_type)` creates a declaration in address space
zero; `add_global_in_address_space(name, value_type, address_space)` selects an
address space. `named_global(name)`, `global_count()`, and `global_at(index)`
look up and iterate globals. `Module::value_of_constant` and each handle's
`to_value()` produce generic `Value` handles.

Global variable value types reject `void`, function types, labels, metadata,
tokens, and `x86_amx` with `type is not a valid global variable type`; foreign
context types return `ErrorKind::WrongOwner`.

| Method | Result | Meaning |
|--------|--------|---------|
| `linkage`, `visibility`, `dll_storage_class`, `unnamed_address` | typed enum / setter | Shared global-value properties. |
| `alignment` / `set_alignment(bytes)` | `u32` / setter | Alignment; zero clears, non-zero must be a power of two. |
| `section` / `set_section(name)` | `String` / setter | Section name; empty clears. |
| `name` / `set_name(name)` | `String` / setter | Symbol name; NUL rejected. |
| `value_type()` | `Result<Type, Error>` | Value type in the owning context. |
| `address_space()` | `Result<u32, Error>` | Address space of the global. |
| `is_declaration()` | `Result<bool, Error>` | True when no initializer is set. |
| `is_constant` / `set_constant(value)` | `bool` / setter | Constant flag. |
| `is_thread_local` / `thread_local_mode` / `set_thread_local_mode(mode)` | `bool` / enum / setter | Thread-local state and mode. |
| `is_externally_initialized` / `set_externally_initialized(value)` | `bool` / setter | Externally-initialized flag. |
| `initializer` / `set_initializer(value)` / `clear_initializer` | `Option<Value>` / setters | Initializer access. |
| `comdat` / `set_comdat(comdat)` / `clear_comdat` | `Option<Comdat>` / setters | Attached comdat. |
| `delete()` | `Result<(), Error>` | Deletes an unused global variable. |
| `is_same(other)` / `to_value()` | `bool` / `Value` | Identity and generic value view. |

`set_initializer` requires a constant in the module's context and the matching
global variable type; wrong constants return `initializer must be a constant`
and wrong types return `initializer type does not match global variable type`.
A global from another module returns `initializer belongs to a different LLVM
module`. Deleting a global with any use returns `ErrorKind::InvalidArgument`
with `global variable is still used`; LLVM's delete would otherwise abort.

## Global aliases

`module.add_alias(name, value_type, aliasee)` and
`add_alias_in_address_space(name, value_type, address_space, aliasee)` create
aliases. `named_alias`, `alias_count`, and `alias_at` look them up and iterate.
Alias value types allow function types and reject `void`, labels, metadata,
tokens, and `x86_amx` with `type is not a valid global alias type`. The aliasee
must be a constant pointer in the alias address space and belong to this module
when module-owned.

`GlobalAlias` exposes linkage, visibility, DLL storage class, unnamed address,
`name`/`set_name`, `value_type`, `address_space`, `is_declaration`,
`aliasee`/`set_aliasee`, `is_same`, and `to_value`. `aliasee()` returns
`Option<Value>`. `set_aliasee` validates the same target rules. LLVM 23.1 has
no alias deletion API, so no deletion method is exposed.

## Global IFuncs and comdats

`module.add_ifunc(name, value_type, resolver)` and
`add_ifunc_in_address_space(name, value_type, address_space, resolver)` create
IFuncs. `named_ifunc`, `ifunc_count`, and `ifunc_at` handle lookup and
iteration. The resolver must be a function in this module returning a pointer
in the IFunc address space. `GlobalIFunc` exposes linkage, visibility, DLL
storage class, unnamed address, `name`/`set_name`, `value_type`,
`address_space`, `is_declaration`, `resolver`/`set_resolver`, `is_same`, and
`to_value`. `delete()` rejects a used IFunc with `global ifunc is still used`;
`set_resolver` rejects a resolver from another module with
`resolver belongs to a different LLVM module`.

`module.comdat(name)` looks up or creates a comdat; repeated calls return the
same handle. `Comdat` exposes `selection_kind()`/`set_selection_kind(kind)` and
`is_same(other)`. Functions and global variables attach, query, and clear
comdats through their `comdat` methods.

## Stale handles and deletion epochs

Deleting a global variable or IFunc advances the module global-value epoch.
Every `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, global `Value`, and
generic global value handle from before the deletion is then stale and returns
`ErrorKind::InvalidArgument` with `global value is no longer valid` before
dereferencing LLVM memory. Fresh lookup methods return valid handles. Function
handles are not deleted by these operations.

Every `Comdat` also records the module epoch. A stale comdat returns
`ErrorKind::InvalidArgument` with `comdat is no longer valid` from
`selection_kind`, `set_selection_kind`, or when passed to function or global
comdat setters; a comdat from another module returns `ErrorKind::WrongOwner`
with `comdat belongs to a different LLVM module`. `is_same` compares the
underlying handles and performs no epoch validation.
Function, global-variable, parameter, and function-value handles passed to
setters validate their own epochs first and return their family-specific
`... is no longer valid` message.

## Example

```seal
use sllvm::Context;
use sllvm::Linkage;
use sllvm::Module;
use sllvm::ValueKind;

let context = Context::new()?;
let module = Module::new(&context, "globals-example")?;
let i32_type = context.int32_type()?;
let global = module.add_global("counter", i32_type)?;
let value = context.const_int(i32_type, 0u64, false)?;
let generic = module.value_of_constant(value)?;
global.set_initializer(generic)?;
global.set_linkage(Linkage::Internal)?;
assert_eq!(global.initializer()?.unwrap().kind()?, ValueKind::ConstantInt);
module.verify()?;
```
