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

## Parameters

`function.param_count()` returns the number of parameters in the signature.
`function.param(index)` returns a borrowed `Parameter<'m, 'ctx>`; parameters
are indexed from zero.

An out-of-range index returns `ErrorKind::InvalidArgument` with
`parameter index N is out of bounds` before calling LLVM.

| Parameter method | Result | Meaning |
|------------------|--------|---------|
| `name()` | `Result<String, Error>` | Owned parameter name; empty when unnamed. |
| `set_name(name)` | `Result<(), Error>` | Replaces the name; `NulInString` for interior zero bytes. |
| `param_type()` | `Result<Type<'ctx>, Error>` | Parameter type in the owning context. |
| `is_same(other)` | `bool` | Compares the underlying LLVM handle. |

Parameters are named initially with an empty string. `set_name("")` clears a
name; valid Unicode names are preserved by LLVM.

## Lifetimes and safety

A `Function<'m, 'ctx>` or `Parameter<'m, 'ctx>` carries both the module borrow
and the context borrow. LLVM owns the function and parameter storage together
with the module, so these handles have no `Drop`. The public structs keep the
raw handle and owner references private; the FFI layer validates null handles,
context ownership, and NUL bytes before calling LLVM. Unit and consumer tests
exercise creation, lookup, renaming, and module drop without leaks or double
frees.
