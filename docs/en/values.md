# Typed value handles

sllvm exposes four typed, borrowed value handles for the core IR slice:

- `IntValue<'m, 'ctx>` for integer constants, integer parameters, and integer
  instruction results;
- `FloatValue<'m, 'ctx>` for floating-point constants, parameters, and
  instruction results;
- `FunctionValue<'m, 'ctx>` for a function used as a value, such as a call
  callee;
- `InstructionValue<'m, 'ctx>` for instructions built by `Builder`, including
  calls and terminators.

All three are `Copy` and `Clone` handles tied to the module region `'m` and
context region `'ctx`. LLVM owns the underlying value; the handles never
dispose LLVM memory. Dropping the module while a handle is live is a compile
error. The public API is pure Seal: no raw pointers, C handles, or `unsafe`.

## IntValue

Obtain an `IntValue` from:

- `Builder::int_constant(type, value)` for an integer constant;
- `Parameter::as_int_value()` for an integer parameter;
- `InstructionValue::as_int_value()` for an instruction whose result is an
  integer.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Integer type of the value in its context. |
| `value.name()` | `Result<String, Error>` | Current name; constants and unnamed instructions return an empty string. |
| `value.set_name(name)` | `Result<(), Error>` | Renames a parameter or instruction result. |
| `value.is_same(other)` | `bool` | Compares the underlying LLVM values. |

`IntValue` always wraps an integer type. `Parameter::as_int_value()` and
`InstructionValue::as_int_value()` reject non-integer values with
`ErrorKind::InvalidArgument` and the message `value is not an integer`.

`set_name` on an integer constant returns `ErrorKind::InvalidArgument` with
`integer constant cannot be named` before calling LLVM; constants have no name
slot. Renaming a parameter or instruction result accepts Unicode and empty
names; an interior zero byte returns `ErrorKind::NulInString` and keeps the
previous name. LLVM adds a numeric suffix when a name collides in the same
function.

## FloatValue

Obtain a `FloatValue` from:

- `Builder::float_constant(type, value)` for a floating-point constant;
- `Parameter::as_float_value()` for a floating-point parameter;
- `InstructionValue::as_float_value()` for an instruction whose result is a
  floating-point value;
- `Value::to_float_value()` for a universal value with a floating-point type.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Floating-point type in its context. |
| `value.to_value()` | `Value<'m, 'ctx>` | Erases the typed handle to a universal `Value`. |
| `value.name()` | `Result<String, Error>` | Current name; constants and unnamed instructions return an empty string. |
| `value.set_name(name)` | `Result<(), Error>` | Renames a parameter or instruction result. |
| `value.is_same(other)` | `bool` | Compares the underlying LLVM values. |

`FloatValue` always wraps a floating-point type. `Parameter::as_float_value()`,
`InstructionValue::as_float_value()`, and `Value::to_float_value()` reject
non-floating-point values with `ErrorKind::InvalidArgument` and the message
`value is not a floating-point value`. Naming a floating-point constant returns
`ErrorKind::InvalidArgument` with `floating-point constant cannot be named`.

## FunctionValue

`function.as_value()` returns a `FunctionValue` for the same LLVM function.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.name()` | `Result<String, Error>` | Current function name. |
| `value.set_name(name)` | `Result<(), Error>` | Renames the underlying function. |
| `value.function_type()` | `Result<Type<'ctx>, Error>` | Function signature type in the owning context. |
| `value.is_same(other)` | `bool` | Compares the underlying LLVM function values. |

Renaming through `FunctionValue` updates the function's name for
`Module::named_function`: the old name stops resolving and the new name finds
the same `Function`. An interior zero byte returns
`ErrorKind::NulInString` without changing the name.

## InstructionValue

Builder methods for calls and terminators return `InstructionValue`.
Arithmetic methods return `IntValue`, because their result type is always an
integer.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Result type; terminators and void calls have the `void` type. |
| `value.name()` | `Result<String, Error>` | Current instruction result name. |
| `value.set_name(name)` | `Result<(), Error>` | Renames a non-void instruction result. |
| `value.as_int_value()` | `Result<IntValue<'m, 'ctx>, Error>` | Integer view of an integer-result instruction. |
| `value.is_same(other)` | `bool` | Compares the underlying LLVM instructions. |

A non-empty name on a void-typed instruction returns
`ErrorKind::InvalidArgument` with `void instruction cannot have a name` before
calling LLVM; `ret void`, `unreachable`, and void calls are unnamed in valid
IR. Passing an empty string clears the name. An interior zero byte returns
`ErrorKind::NulInString`.

`as_int_value()` returns `ErrorKind::InvalidArgument` with
`value is not an integer` for void calls, terminators, and any other
non-integer result.

## Value

`Value<'m, 'ctx>` is the universal borrowed handle for any module value:
arguments, basic blocks, functions, instructions, globals, aliases, IFuncs,
block addresses, and constants. `IntValue`, `FunctionValue`,
`InstructionValue`, `BlockAddressValue`, `GlobalVariable`, `GlobalAlias`, and
`GlobalIFunc` provide `to_value()`; `Module::value_of_constant(constant)` wraps
a context-owned constant after checking that it belongs to the module's
context.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.kind()` | `Result<ValueKind, Error>` | Classified LLVM value kind. |
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Type in the owning context. |
| `value.name()` / `set_name(name)` | `Result<String, Error>` / `Result<(), Error>` | Value name; constants and other unnameable kinds return `value does not support naming`. |
| `value.is_constant()` | `Result<bool, Error>` | LLVM constant query. |
| `value.print_to_string()` | `Result<String, Error>` | LLVM printed value text. |
| `value.is_same(other)` | `bool` | Compares underlying LLVM values. |
| `value.to_int_value()` | `Result<IntValue, Error>` | Integer view or `value is not an integer`. |
| `value.to_float_value()` | `Result<FloatValue, Error>` | Floating-point view or `value is not a floating-point value`. |
| `value.to_function_value()` | `Result<FunctionValue, Error>` | Function view or `value is not a function`. |
| `value.to_instruction_value()` | `Result<InstructionValue, Error>` | Instruction view or `value is not an instruction`. |
| `value.to_global_variable()` | `Result<GlobalVariable, Error>` | Global variable view or `value is not a global variable`. |
| `value.to_global_alias()` | `Result<GlobalAlias, Error>` | Alias view or `value is not a global alias`. |
| `value.to_global_ifunc()` | `Result<GlobalIFunc, Error>` | IFunc view or `value is not a global ifunc`. |
| `value.to_block_address()` | `Result<BlockAddressValue, Error>` | Block-address view or `value is not a block address`. |

`value_of_constant` returns `ErrorKind::WrongOwner` with `value belongs to a
different LLVM context` for a foreign constant. Handle deletion epochs are
checked before LLVM: a stale global value, block, instruction, or generic value
returns `ErrorKind::InvalidArgument` with `global value is no longer valid`,
`basic block is no longer valid`, `instruction is no longer valid`, or
`value is no longer valid`.

## Example

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Module;

let context = Context::new()?;
let module = Module::new(&context, "values-example")?;
let i32_type = context.int32_type()?;
let params = [i32_type];
let function_type = context.function_type(i32_type, &params[..], false)?;
let callee = module.add_function("callee", function_type)?;
let caller = module.add_function("caller", function_type)?;
let entry = caller.append_basic_block("entry")?;
let parameter = caller.param(0)?;
let argument = parameter.as_int_value()?;
let arguments = [argument];
let mut builder = Builder::new(&module)?;
builder.position_at_end(entry)?;
let call = builder.build_call(callee.as_value(), &arguments[..], "result")?;
assert_eq!(call.name()?.as_str(), "result");
let result = call.as_int_value()?;
builder.build_ret(result)?;
module.verify()?;
```

## Lifetimes and safety

Every value handle keeps a private owner pointer to the module. Borrowing the
module mutably while a value handle is live is a compile error, and so is
reassigning or dropping the module before its handles' last use. Builder
position changes do not end the lifetime of values already built: an
`IntValue` created in one block can be returned or used in another block of the
same function.

The FFI layer validates value kinds before naming, copies names into owned
Seal strings, and disposes every LLVM message on error paths. See
[architecture.md](architecture.md) for the full ownership model.
