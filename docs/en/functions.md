# Functions and parameters

`Function<'m, 'ctx>` and `Parameter<'m, 'ctx>` are borrowed, `Copy` handles for
LLVM functions and their parameters. LLVM owns the underlying objects; the
handles only borrow the owning `Module<'m, 'ctx>`. No handle exposes a raw
pointer, C handle, or `unsafe` operation.

Dropping the module while a function or parameter handle is live is a compile
error. All handle methods take a shared borrow of the module, so several
handles can coexist; mutating module metadata through a `*mut Module` method
requires an exclusive borrow and conflicts with live handles.

## Declaring functions

`module.add_function(name, function_type)` creates a declaration:

```seal
let context = Context::new()?;
let module = Module::new(&context, "functions-module")?;
let i32_type = context.int32_type()?;
let pointer_type = context.pointer_type()?;
let params = [i32_type, pointer_type];
let function_type = context.function_type(i32_type, &params[..], false)?;
let function = module.add_function("move", function_type)?;
assert_eq!(function.name()?.as_str(), "move");
assert!(function.is_declaration());
```

`function_type` must be a function type in the module's context:

- A non-function type returns `ErrorKind::InvalidArgument` with
  `type is not a function type`.
- A type from another context returns `ErrorKind::WrongOwner` with
  `type belongs to a different LLVM context`.
- An interior zero byte in `name` returns `ErrorKind::NulInString` with its
  byte position before LLVM is called.
- An empty name creates an unnamed function. Unnamed functions are reachable
  with `function_at` but `named_function("")` returns `None`.
- Duplicate names are made unique by LLVM with a numeric suffix; for example,
  a second `"dup"` declaration receives `"dup.1"`. The stored name is always
  available through `function.name()`.

## Querying functions

| Method | Result | Meaning |
|--------|--------|---------|
| `module.function_count()` | `usize` | Number of declarations and definitions in module order. |
| `module.function_at(index)` | `Option<Function<'m, 'ctx>>` | Function at `index`, or `None` when out of range. |
| `module.named_function(name)` | `Result<Option<Function<'m, 'ctx>>, Error>` | Exact-name lookup; `NulInString` for an interior zero byte. |

`function.is_declaration()` reports whether the function has no basic blocks;
`function.is_definition()` is its inverse. `function.is_same(other)` compares
the underlying LLVM handle, so a function found by index, by name, or kept from
creation compares equal.

The infallible accessors `is_declaration`, `is_definition`, `param_count`,
`basic_block_count`, `entry_block`, `last_basic_block`, and `basic_block_at`
check the function epoch and panic with `function is no longer valid` if the
handle is stale. Use fallible accessors such as `function.name()` when a stale
handle is possible.

## Names and signatures

`function.name()` returns an owned `Result<String, Error>` and is empty for an
unnamed function. `function.set_name(name)` replaces the name,
accepts Unicode and empty strings, rejects interior zero bytes with
`NulInString` without changing the previous name, and lets LLVM resolve
collisions with a unique numeric suffix.

`function.function_type()` returns the signature as `Type<'ctx>` in the owning
context. The type can be printed or passed to other context/type APIs:

```seal
let signature = function.function_type()?;
assert_eq!(signature.print_to_string()?.as_str(), "i32 (i32, ptr)");
```

## Verification

`function.verify()` validates one function with `LLVMVerifyFunction` and
returns `Result<(), Error>`:

```seal
function.verify()?;
```

A valid function returns `Ok(())`. An invalid function returns
`ErrorKind::VerifyFailed`; when LLVM's module verifier produces a message for
the owning module, its text is copied into the error. Because
`LLVMVerifyFunction` has no message output and suppresses diagnostics with
`LLVMReturnStatusAction`, sllvm obtains the message through `LLVMVerifyModule`
only after the function status fails. Neither call invokes the context
diagnostic handler, so the context's handler, payload, and buffered diagnostics
stay unchanged. Verification does not modify the function or consume handles.

## Parameters

`function.param_count()` returns the number of parameters in the signature.
`function.param(index)` returns a borrowed `Parameter<'m, 'ctx>`; parameters
are indexed from zero. A stale function handle returns `ErrorKind::InvalidArgument`
with `function is no longer valid`.

An out-of-range index returns `ErrorKind::InvalidArgument` with
`parameter index N is out of bounds` before calling LLVM. Parameter accessors
validate the parameter epoch and return `ErrorKind::InvalidArgument` with
`parameter is no longer valid` for a stale parameter; cross-module use returns
`ErrorKind::WrongOwner` with `parameter belongs to a different LLVM module`.

| Parameter method | Result | Meaning |
|------------------|--------|---------|
| `name()` | `Result<String, Error>` | Owned parameter name; empty when unnamed. |
| `set_name(name)` | `Result<(), Error>` | Replaces the name; `NulInString` for interior zero bytes. |
| `param_type()` | `Result<Type<'ctx>, Error>` | Parameter type in the owning context. |
| `is_same(other)` | `bool` | Compares the underlying LLVM handle. |

Parameters are named initially with an empty string. `set_name("")` clears a
name; valid Unicode names are preserved by LLVM.

## Function properties

Each function exposes typed global-value properties and function-specific
properties. Enum setters reject unknown codes before calling LLVM.

| Method | Result | Meaning |
|--------|--------|---------|
| `linkage()` / `set_linkage(value)` | `Result<Linkage, Error>` / `Result<(), Error>` | Function linkage. |
| `visibility()` / `set_visibility(value)` | `Result<Visibility, Error>` / `Result<(), Error>` | Symbol visibility. |
| `dll_storage_class()` / `set_dll_storage_class(value)` | `Result<DLLStorageClass, Error>` / `Result<(), Error>` | DLL storage class. |
| `unnamed_address()` / `set_unnamed_address(value)` | `Result<UnnamedAddr, Error>` / `Result<(), Error>` | Unnamed-address mode. |
| `alignment()` / `set_alignment(bytes)` | `Result<u32, Error>` / `Result<(), Error>` | Alignment in bytes; zero clears, non-zero must be a power of two. |
| `section()` / `set_section(name)` | `Result<String, Error>` / `Result<(), Error>` | Section name; empty clears. |
| `calling_convention()` / `set_calling_convention(value)` | `Result<CallingConv, Error>` / `Result<(), Error>` | Calling convention. |
| `gc_name()` / `set_gc_name(name)` | `Result<String, Error>` / `Result<(), Error>` | GC strategy name; empty clears. |
| `personality()` / `set_personality(function)` / `clear_personality()` | `Result<Option<FunctionValue>, Error>` / `Result<(), Error>` | Personality function. |
| `comdat()` / `set_comdat(comdat)` / `clear_comdat()` | `Result<Option<Comdat>, Error>` / `Result<(), Error>` | Attached comdat. |
| `add_target_dependent_attr(name, value)` | `Result<(), Error>` | Adds a target-dependent function attribute. |
| `to_value()` | `Result<Value, Error>` | Generic value view. |

A declaration cannot receive a personality: `set_personality` returns
`ErrorKind::InvalidArgument` with
`function declaration cannot have a personality`. A personality function from
another module returns `ErrorKind::WrongOwner` with
`personality function belongs to a different LLVM module`; a comdat from
another module returns `ErrorKind::WrongOwner` with
`comdat belongs to a different LLVM module`. Invalid alignments return
`ErrorKind::InvalidArgument` with `alignment must be a power of two or zero`;
NUL bytes in names or sections return `ErrorKind::NulInString`.
`Parameter::to_value()` returns the generic argument value handle. Stale
function, parameter, function-value, or comdat handles return
`ErrorKind::InvalidArgument` with `function is no longer valid`,
`parameter is no longer valid`, `function value is no longer valid`, or
`comdat is no longer valid` before LLVM is called.

`add_target_dependent_attr(name, value)` wraps
`LLVMAddTargetDependentFunctionAttr` for attributes such as `target-cpu`,
`target-features`, `target-abi`, and `tune-cpu`. An empty value is allowed and
creates a boolean attribute. The call validates the function handle's module
global-value epoch and returns `InvalidArgument` with
`function is no longer valid` for a stale handle, `InvalidArgument` with
`target-dependent attribute name must not be empty` for an empty name, and
`NulInString` with `interior zero byte at position N` for an interior zero byte
in the name or value. See [target_machine.md](target_machine.md) for the
complete target-machine context.

## Lifetimes and safety

A `Function<'m, 'ctx>` or `Parameter<'m, 'ctx>` carries both the module borrow
and the context borrow. LLVM owns the function and parameter storage together
with the module, so these handles have no `Drop`. The public structs keep the
raw handle and owner references private; the FFI layer validates null handles,
context ownership, and NUL bytes before calling LLVM. Unit and consumer tests
exercise creation, lookup, renaming, and module drop without leaks or double
frees.
