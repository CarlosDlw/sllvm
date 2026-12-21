# Types

`Type<'ctx>` is a `Copy` borrowed handle for an LLVM type owned by a
`Context`. The region ties the handle to its context: dropping or mutably
borrowing the context while a `Type` is live is a compile error. The handle
never owns LLVM memory; LLVM deduplicates and owns types for the lifetime of
their context.

```seal
let context = Context::new()?;
let i32_type = context.int32_type()?;
let empty_params: [Type; 0] = [];
let function_type = context.function_type(
  i32_type,
  &empty_params[..],
  false,
)?;
```

Every constructor returns `Result<Type<'ctx>, Error>`. The public API uses
only safe Seal types and exposes no raw pointers, C handles, or `unsafe`.

## Type handle methods

- `context()` returns the `*Context` that owns the type.
- `is_same(other)` reports whether two handles name the same LLVM type. LLVM
  uniqued every type within its context, so equal handles mean the same type
  in the same context.
- `print_to_string()` returns the LLVM textual spelling of the type as an
  owned `String`.

```seal
let first = context.int32_type()?;
let second = context.int_type(32u32)?;
assert(first.is_same(second));
let text = first.print_to_string()?;
assert_eq!(text.as_str(), "i32");
```

## Scalar types

| Constructor | LLVM type |
|-------------|-----------|
| `void_type()` | `void` |
| `int1_type()` | `i1` |
| `int8_type()` | `i8` |
| `int16_type()` | `i16` |
| `int32_type()` | `i32` |
| `int64_type()` | `i64` |
| `int128_type()` | `i128` |
| `int_type(bits)` | `i<bits>` for `1 <= bits <= 8388608` |
| `float_type()` | `float` |
| `double_type()` | `double` |
| `pointer_type()` | `ptr` |
| `pointer_type_with_address_space(address_space)` | `ptr` or `ptr addrspace(N)` |

An integer width of zero or greater than 8388608 returns
`ErrorKind::InvalidArgument` with the message
`integer bit width must be between 1 and 8388608` before LLVM is called.
Arbitrary non-power-of-two widths are valid.

## Function types

`function_type(return_type, param_types, is_vararg)` creates a function type
from a return type and a slice of parameter types.

- The return type must not be a function, label, metadata, or token type; a
  void return type and a named opaque struct are valid.
- Every parameter must be sized and must not be void, function, label,
  metadata, or token.
- Return `ErrorKind::InvalidArgument` with `function return type is invalid`
  or `function parameter type at index N is invalid` for invalid input.
- More than `4_294_967_295` parameters returns `ErrorKind::InvalidArgument`
  with `too many function parameters` before reaching LLVM.

LLVM spellings: `i32 (i32, ptr)`, `i32 (i32, ...)`, `void ()`,
`void ({ i32, ptr })`.

## Struct types

`struct_type(field_types, packed)` creates a literal struct. `packed` selects
the packed spelling `<{ ... }>`; an empty slice creates `{}`.

- Field types must not be void, label, metadata, token, or function types.
  Named opaque structs are valid fields.
- Invalid fields return `ErrorKind::InvalidArgument` with
  `struct element type at index N is invalid`.

`opaque_struct_type(name)` creates a named opaque struct. Each call creates a
new identified struct; LLVM appends a numeric suffix when the name collides
with an existing named type. An interior zero byte in `name` returns
`ErrorKind::NulInString` with its byte position. An empty name is accepted by
LLVM.

LLVM spellings: `{ i32, double }`, `<{ i32, double }>`, `{}`, and
`%Node = type opaque`.

## Array and vector types

`array_type(element_type, length)` creates an array with a `u64` length. The
element type must be sized; a zero length is valid and produces `[0 x T]`.
An invalid element returns `ErrorKind::InvalidArgument` with
`array element type must be sized`.

`vector_type(element_type, count)` creates a fixed-width vector with a non-zero
`u32` count. The element type must be an integer, floating-point, or pointer
type. Invalid input returns `ErrorKind::InvalidArgument` with
`vector element count must be greater than zero` or
`vector element type must be an integer, floating-point, or pointer type`.

LLVM spellings: `[4 x i32]`, `[0 x i32]`, `<4 x i32>`, `<2 x float>`,
`<1 x ptr>`.

## Context ownership checks

Every constructor that takes another type checks at runtime that the type
belongs to the receiver context. Passing a type from a different context
returns `ErrorKind::WrongOwner` with the message
`type belongs to a different LLVM context` before calling LLVM. Null handles
return `ErrorKind::NullHandle` at the FFI boundary.

Types are context-scoped values; no raw pointer, C handle, or `unsafe` block
appears in any public signature.
