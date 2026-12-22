# Typed value handles

sllvm exposes three typed, borrowed value handles for the core IR slice:

- `IntValue<'m, 'ctx>` for integer constants, integer parameters, and integer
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
