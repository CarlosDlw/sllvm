# Attributes

The `attributes` module exposes context-owned enum and string attributes, the
LLVM 23.1 enum attribute catalog, and validated CRUD on functions, parameters,
return values, and call sites. Every public signature uses safe Seal types.

## Handles and catalog

`Attribute<'ctx>` is a borrowed, `Copy` handle owned by the `Context`.
`AttributeLocation` is `Return`, `Function`, or `Parameter(usize)`. Parameter
indices are zero-based in the public API; the library translates them to the
one-based LLVM call-site and function index. `AttributeKind` is `Enum`, `String`,
or `Type`.

`EnumAttribute` covers every LLVM 23.1 enum and integer attribute kind:
variants for codes 1 through 84 and 91 through 103, plus `Unknown(u32)` for any
other code. Type attributes (85 through 90) and `Range`/`Initializes` (104 and
105) are separate LLVM attribute classes and are not constructible through this
catalog. Each variant provides:

- `code()`: numeric LLVM attribute kind;
- `name()`: exact LLVM textual attribute name, or `"unknown"` for `Unknown`;
- `takes_value()`: reports whether the attribute carries an integer payload;
- `allows_function()`, `allows_parameter()`, and `allows_return()`: location
  applicability reported by LLVM;
- `is_known()`: false only for `Unknown`;
- `from_code(code)`: maps a numeric code to a catalog entry.

## Creating attributes

`Context::enum_attribute(kind)` creates a pure enum attribute.
`Context::enum_attribute_with_value(kind, value)` creates an integer-payload
attribute. `Context::string_attribute(key, value)` creates a key/value string
attribute.

Validation errors:

- `EnumAttribute::Unknown(_)` returns `ErrorKind::InvalidArgument` with
  `unknown enum attribute kind` from both enum constructors.
- `enum_attribute` on a kind that takes a payload returns
  `ErrorKind::InvalidArgument` with `enum attribute 'NAME' requires a value`.
- `enum_attribute_with_value` on a pure kind returns
  `ErrorKind::InvalidArgument` with
  `enum attribute 'NAME' does not take a value`.
- `align` and `alignstack` require a non-zero power-of-two value; zero or any
  other value returns `ErrorKind::InvalidArgument` with
  `alignment attribute must be a non-zero power of two`.
- `string_attribute` rejects an empty key with `ErrorKind::InvalidArgument`
  and `string attribute key cannot be empty`. Interior zero bytes in either
  string return `ErrorKind::NulInString` before LLVM is called.

## Queries

`Attribute` provides `context()`, `is_same(other)`, `is_enum_attribute()`,
`is_string_attribute()`, `is_type_attribute()`, `kind()`, `enum_kind()`,
`enum_value()`, `string_key()`, and `string_value()`.

- `kind()` returns `Result<AttributeKind, Error>` with `Enum`, `String`, or
  `Type`; an unrecognized category returns `ErrorKind::InvalidArgument` with
  `unknown attribute kind`.
- `enum_kind()` returns `Result<EnumAttribute, Error>`, and `enum_value()`
  returns `Result<u64, Error>`; both reject non-enum attributes with
  `ErrorKind::InvalidArgument` and `attribute is not an enum attribute`.
  Pure enum attributes return zero for `enum_value()`.
- `string_key()` and `string_value()` return `Result<String, Error>` and reject
  non-string attributes with `ErrorKind::InvalidArgument` and
  `attribute is not a string attribute`.

## Function, parameter, and return attributes

`Function` methods use `AttributeLocation::Return`, `Function`, or
`Parameter(index)`:

| Method | Meaning |
|--------|---------|
| `add_attribute(location, attribute)` | Attaches an attribute. |
| `attribute_count(location)` | Counts attributes at the slot. |
| `attribute_at(location, offset)` | Returns the attribute at `offset`, or `Option::None`. |
| `enum_attribute(location, kind)` | Looks up an enum attribute by kind. |
| `string_attribute(location, key)` | Looks up a string attribute by key. |
| `remove_enum_attribute(location, kind)` | Removes an enum attribute; missing is valid. |
| `remove_string_attribute(location, key)` | Removes a string attribute; missing is valid. |
| `remove_attribute(location, attribute)` | Removes the matching enum kind or string key. |

`Parameter` provides the same CRUD without a location argument:
`add_attribute`, `attribute_count`, `attribute_at`, `enum_attribute`,
`string_attribute`, `remove_enum_attribute`, `remove_string_attribute`, and
`remove_attribute`. The parameter resolves its parent function and zero-based
index before delegation.

Validation runs before LLVM is called:

- an attribute from another context returns `ErrorKind::WrongOwner` with
  `attribute belongs to a different LLVM context`;
- a parameter index outside `0..param_count` returns
  `ErrorKind::InvalidArgument` with `parameter index N is out of bounds`;
- a return attribute on a void function returns
  `ErrorKind::InvalidArgument` with `void function cannot have return attributes`;
- an enum kind that is not valid at the location returns
  `ErrorKind::InvalidArgument` with
  `attribute 'NAME' does not apply at this location`;
- an unknown enum kind returns `ErrorKind::InvalidArgument` with
  `unknown enum attribute kind`;
- type attributes return `ErrorKind::InvalidArgument` with
  `type attributes are not supported`; public constructors never create them.

## Call-site attributes

`InstructionValue` provides call-site CRUD for `call`, `invoke`, and `callbr`
instructions:

| Method | Meaning |
|--------|---------|
| `add_call_attribute(location, attribute)` | Attaches an attribute at the call site. |
| `call_attribute_count(location)` | Counts attributes at the call-site slot. |
| `call_attribute_at(location, offset)` | Returns the attribute at `offset`, or `Option::None`. |
| `call_enum_attribute(location, kind)` | Looks up an enum attribute by kind. |
| `call_string_attribute(location, key)` | Looks up a string attribute by key. |
| `remove_call_enum_attribute(location, kind)` | Removes a call-site enum attribute. |
| `remove_call_string_attribute(location, key)` | Removes a call-site string attribute. |
| `remove_call_attribute(location, attribute)` | Removes the matching call-site attribute. |

A non-call instruction returns `ErrorKind::InvalidArgument` with
`instruction is not a call site`. Argument indices are zero-based, must be
within the call argument count, and are translated to LLVM's one-based index.
A return attribute on a void call returns `ErrorKind::InvalidArgument` with
`void call cannot have return attributes`. Other ownership, applicability, and
kind errors match function attributes.
