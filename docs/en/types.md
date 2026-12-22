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
- `kind()` returns the [`TypeKind`](#typekind) category.

```seal
let first = context.int32_type()?;
let second = context.int_type(32u32)?;
assert(first.is_same(second));
assert(first.kind() == TypeKind::Integer);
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
| `byte_type(bits)` | `b<bits>` for `1 <= bits <= 8388608` |
| `half_type()` | `half` |
| `bfloat_type()` | `bfloat` |
| `float_type()` | `float` |
| `double_type()` | `double` |
| `x86_fp80_type()` | `x86_fp80` |
| `fp128_type()` | `fp128` |
| `ppc_fp128_type()` | `ppc_fp128` |
| `pointer_type()` | `ptr` |
| `pointer_type_with_address_space(address_space)` | `ptr` or `ptr addrspace(N)` |

An integer width of zero or greater than 8388608 returns
`ErrorKind::InvalidArgument` with the message
`integer bit width must be between 1 and 8388608` before LLVM is called.
A byte width outside the same range returns `ErrorKind::InvalidArgument` with
`byte bit width must be between 1 and 8388608`. Arbitrary non-power-of-two
widths are valid for integers and bytes.

## Special types

| Constructor | LLVM type |
|-------------|-----------|
| `label_type()` | `label` |
| `metadata_type()` | `metadata` |
| `token_type()` | `token` |
| `x86_amx_type()` | `x86_amx` |

These types are not sized. They can still be classified, printed, compared,
and passed to construction checks that reject invalid positions.

## TypeKind

`TypeKind` mirrors the LLVM 23.1 `LLVMTypeKind` values: `Void`, `Half`,
`BFloat`, `Float`, `Double`, `X86FP80`, `FP128`, `PPCFP128`, `Label`,
`Integer`, `Function`, `Struct`, `Array`, `Pointer`, `Vector`, `Metadata`,
`Token`, `ScalableVector`, `X86AMX`, `TargetExt`, `Byte`, and
`Unknown(u32)`.

`TypeKind` is `Copy`, `Clone`, `PartialEq`, and `Eq`. `name()` returns the
developer name, `label()` returns the lower-case label, and both `Format<Human>`
and `Format<Developer>` are implemented. An unrecognized LLVM value is kept in
`Unknown(code)` and formats as `unknown(code)` or
`TypeKind::Unknown(code)` instead of being discarded.

## Classification predicates

Predicates return `bool` and have no failure mode:

- `is_sized()` delegates to LLVM's sized-type classification.
- `is_void()`, `is_integer()`, `is_pointer()`, `is_function()`, `is_struct()`,
  `is_array()`, `is_vector()`, `is_scalable_vector()`, `is_label()`,
  `is_metadata()`, and `is_token()` classify the type kind.
- `is_byte()`, `is_x86_amx()`, and `is_target_ext()` classify the corresponding
  LLVM kinds.
- `is_half()`, `is_bfloat()`, `is_float()`, `is_double()`, `is_x86_fp80()`,
  `is_fp128()`, and `is_ppc_fp128()` classify individual floating formats;
  `is_floating_point()` is true for any of them.
- `is_vector()` is true for fixed and scalable vectors;
  `is_scalable_vector()` distinguishes scalable vectors.

## Detailed queries

Detailed queries validate the type category before calling LLVM. A wrong
category returns `ErrorKind::InvalidArgument` with the documented message
instead of reaching an LLVM assertion.

| Query | Result | Error message on wrong kind |
|-------|--------|------------------------------|
| `integer_bit_width()` | `Result<u32, Error>` | `type is not an integer type` |
| `byte_bit_width()` | `Result<u32, Error>` | `type is not a byte type` |
| `pointer_address_space()` | `Result<u32, Error>` | `type is not a pointer type` |
| `element_type()` | `Result<Type<'ctx>, Error>` | `type is not an array or vector type` |
| `array_length()` | `Result<u64, Error>` | `type is not an array type` |
| `vector_length()` | `Result<u32, Error>` | `type is not a vector type` |
| `function_return_type()` | `Result<Type<'ctx>, Error>` | `type is not a function type` |
| `function_param_count()` | `Result<usize, Error>` | `type is not a function type` |
| `function_param_types()` | `Result<Vec<Type<'ctx>>, Error>` | `type is not a function type` |
| `function_is_vararg()` | `Result<bool, Error>` | `type is not a function type` |
| `struct_name()` | `Result<Option<String>, Error>` | `type is not a struct type` |
| `struct_element_count()` | `Result<usize, Error>` | `type is not a struct type` |
| `struct_element_types()` | `Result<Vec<Type<'ctx>>, Error>` | `type is not a struct type` |
| `struct_element_type(index)` | `Result<Type<'ctx>, Error>` | `type is not a struct type` |
| `struct_is_packed()` | `Result<bool, Error>` | `type is not a struct type` |
| `struct_is_opaque()` | `Result<bool, Error>` | `type is not a struct type` |
| `struct_is_literal()` | `Result<bool, Error>` | `type is not a struct type` |
| `target_ext_name()` | `Result<String, Error>` | `type is not a target extension type` |
| `target_ext_type_params()` | `Result<Vec<Type<'ctx>>, Error>` | `type is not a target extension type` |
| `target_ext_int_params()` | `Result<Vec<u32>, Error>` | `type is not a target extension type` |

`element_type()` works for arrays, fixed vectors, and scalable vectors.
Opaque pointers have no element type. `array_length()` returns the full `u64`
length. `vector_length()` returns LLVM's element count; for a scalable vector
it is the minimum count. `function_param_types()` keeps parameter order and
returns `ErrorKind::AllocationFailed` if the output vector cannot be allocated.
For non-function types, every function query uses the message
`type is not a function type`. `struct_element_type(index)` returns
`InvalidArgument` with `struct element index N is out of bounds` when `index`
is at or beyond the field count. `struct_name()` returns `None` for literal
structs and for an identified struct created with an empty name.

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
LLVM; `struct_name()` returns `None` for that struct.

`set_struct_body(field_types, packed)` on `Type` sets or replaces the body of
an identified struct. Setting a body on an opaque struct makes it non-opaque;
setting it again replaces the previous body. An empty slice creates the empty
struct body. Field types must belong to the same context and be valid struct
elements; an invalid field returns `ErrorKind::InvalidArgument` with
`struct element type at index N is invalid`.

- A body that would contain the struct itself, directly or through another
  type (arrays, vectors, nested structs, function signatures, or target
  extension parameters), returns `ErrorKind::InvalidArgument` with
  `struct body would be recursive` before LLVM is called. A pointer to the
  struct is allowed because opaque pointers have no contained types.
- Literal structs reject body changes with
  `struct body can only be set on an identified struct`; another type returns
  `type is not a struct type`.
- LLVM cannot make a packed struct unpacked again, so passing `packed = false`
  for an already packed struct returns `ErrorKind::InvalidArgument` with
  `packed struct cannot become unpacked` and leaves the body unchanged.

`Context::named_type(name)` looks up a registered named type in the context.
It returns `Ok(Some(type))` when the name exists and `Ok(None)` when it does
not, including the empty name; an interior zero byte returns
`ErrorKind::NulInString`.

The struct queries report the name (`None` for literal or unnamed structs),
field count, ordered field types, field type by index, and packed, opaque, and
literal flags. Opaque and empty structs have zero fields, and opaque structs
are not packed. Querying another type kind returns `type is not a struct type`.

LLVM spellings: `{ i32, double }`, `<{ i32, double }>`, `{}`,
`%Node = type opaque`, `%Node = type { i32, double }`, and
`%Node = type <{ ptr }>`.

## Array and vector types

`array_type(element_type, length)` creates an array with a `u64` length. The
element type must be sized; a zero length is valid and produces `[0 x T]`.
An invalid element returns `ErrorKind::InvalidArgument` with
`array element type must be sized`.

`vector_type(element_type, count)` creates a fixed-width vector with a non-zero
`u32` count. The element type must be an integer, floating-point, pointer, or
byte type. Invalid input returns `ErrorKind::InvalidArgument` with
`vector element count must be greater than zero` or
`vector element type must be an integer, floating-point, pointer, or byte type`.

`scalable_vector_type(element_type, count)` creates a scalable vector with the
same non-zero count and element-type rules. LLVM prints it as
`<vscale x count x element_type>`. `vector_length()` returns the minimum
per-vscale element count, `element_type()` returns the element type, and
`is_scalable_vector()` is true. Scalable vectors are sized when their element
type is valid and can be used in arrays, struct fields, and function types.

LLVM spellings: `[4 x i32]`, `[0 x i32]`, `<4 x i32>`, `<2 x float>`,
`<1 x ptr>`, `<4 x b16>`, `[3 x b16]`, `<vscale x 4 x i32>`, and
`<vscale x 2 x b16>`.

## Target extension types

`target_ext_type(name, type_params, int_params)` creates a target extension
type from a name, a slice of type parameters, and a slice of `u32` integer
parameters. Every type parameter must belong to the context; a foreign type
returns `ErrorKind::WrongOwner`. An interior zero byte in `name` returns
`ErrorKind::NulInString`; an empty name is accepted and prints as `target("")`.

LLVM requires exact parameter counts for four recognized names. The constructor
checks those rules before calling LLVM and returns
`ErrorKind::InvalidArgument` on a mismatch:

- `aarch64.svcount`: `target extension type aarch64.svcount must have no parameters`
  (no type parameters and no integer parameters).
- `riscv.vector.tuple`: `target extension type riscv.vector.tuple must have one type parameter and one integer parameter`.
- `amdgcn.named.barrier`: `target extension type amdgcn.named.barrier must have no type parameters and one integer parameter`.
- `amdgpu.stridemark`: `target extension type amdgpu.stridemark must have no type parameters and at most one integer parameter`.

Other names accept any type and integer parameters. Parameter values must still
follow the target extension's own IR semantics. More than `4_294_967_295` type
parameters returns `too many target extension type parameters`; more than
`4_294_967_295` integer parameters returns
`too many target extension integer parameters`.

`target_ext_name()` returns the name as an owned `String`;
`target_ext_type_params()` returns the type parameters in order; and
`target_ext_int_params()` returns the integer parameters in order. Queries on
another type kind return `ErrorKind::InvalidArgument` with
`type is not a target extension type`.

LLVM spellings: `target("unknown.ext", i32, i64, 7, 9)`, `target("")`, and
`target("wrapper.ext", target("nested.outer"))`.

## Context ownership checks

Every constructor that takes another type checks at runtime that the type
belongs to the receiver context. Passing a type from a different context
returns `ErrorKind::WrongOwner` with the message
`type belongs to a different LLVM context` before calling LLVM. Null handles
return `ErrorKind::NullHandle` at the FFI boundary.

Types are context-scoped values; no raw pointer, C handle, or `unsafe` block
appears in any public signature.
