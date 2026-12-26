# Typed value handles

sllvm exposes eight typed, borrowed value handles for the core IR slice:

- `IntValue<'m, 'ctx>` for integer constants, integer parameters, and integer
  instruction results;
- `FloatValue<'m, 'ctx>` for floating-point constants, parameters, and
  instruction results;
- `FunctionValue<'m, 'ctx>` for a function used as a value, such as a call
  callee;
- `InstructionValue<'m, 'ctx>` for instructions built by `Builder`, including
  calls, terminators, loads, atomics, and aggregate operations;
- `PointerValue<'m, 'ctx>` for pointer parameters, pointer constants, and
  pointer results;
- `StructValue<'m, 'ctx>` for struct parameters, constants, and results;
- `ArrayValue<'m, 'ctx>` for array parameters, constants, and results;
- `VectorValue<'m, 'ctx>` for vector parameters, constants, and results.

All eight are `Copy` and `Clone` handles tied to the module region `'m` and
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
| `value.to_value()` | `Value<'m, 'ctx>` | Erases the typed handle to a universal `Value`. |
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
| `value.to_value()` | `Value<'m, 'ctx>` | Erases the typed handle to a universal `Value`. |
| `value.name()` | `Result<String, Error>` | Current function name. |
| `value.set_name(name)` | `Result<(), Error>` | Renames the underlying function. |
| `value.function_type()` | `Result<Type<'ctx>, Error>` | Function signature type in the owning context. |
| `value.is_same(other)` | `bool` | Compares the underlying LLVM function values. |

Renaming through `FunctionValue` updates the function's name for
`Module::named_function`: the old name stops resolving and the new name finds
the same `Function`. An interior zero byte returns
`ErrorKind::NulInString` without changing the name. A stale `FunctionValue`
returns `ErrorKind::InvalidArgument` with `function value is no longer valid`
from `name`, `set_name`, `to_value`, and `function_type`; `is_same` compares
the underlying handles without epoch validation.

## InstructionValue

Builder methods for calls and terminators return `InstructionValue`.
Arithmetic methods return `IntValue`, because their result type is always an
integer.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.to_value()` | `Value<'m, 'ctx>` | Erases the typed handle to a universal `Value`. |
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Result type; terminators and void calls have the `void` type. |
| `value.name()` | `Result<String, Error>` | Current instruction result name. |
| `value.set_name(name)` | `Result<(), Error>` | Renames a non-void instruction result. |
| `value.as_int_value()` | `Result<IntValue<'m, 'ctx>, Error>` | Integer view of an integer-result instruction. |
| `value.as_pointer_value()` | `Result<PointerValue<'m, 'ctx>, Error>` | Pointer view of a pointer-result instruction. |
| `value.as_struct_value()` | `Result<StructValue<'m, 'ctx>, Error>` | Struct view of a struct-result instruction. |
| `value.as_array_value()` | `Result<ArrayValue<'m, 'ctx>, Error>` | Array view of an array-result instruction. |
| `value.as_vector_value()` | `Result<VectorValue<'m, 'ctx>, Error>` | Vector view of a vector-result instruction. |
| `value.replace_all_uses_with(replacement)` | `Result<(), Error>` | Replaces every use of this instruction with `replacement`. |
| `value.is_same(other)` | `bool` | Compares the underlying LLVM instructions. |

A non-empty name on a void-typed instruction returns
`ErrorKind::InvalidArgument` with `void instruction cannot have a name` before
calling LLVM; `ret void`, `unreachable`, and void calls are unnamed in valid
IR. Passing an empty string clears the name. An interior zero byte returns
`ErrorKind::NulInString`.

`as_int_value()` returns `ErrorKind::InvalidArgument` with
`value is not an integer` for void calls, terminators, and any other
non-integer result. The other typed views return `value is not a pointer`,
`value is not a struct`, `value is not an array`, or `value is not a vector`
for mismatched result types, and all typed views reject stale instructions with
`instruction is no longer valid`.

## Instruction utilities

`InstructionValue` exposes instruction inspection and editing utilities. Every
method checks that the instruction is still current first; a stale handle
returns `ErrorKind::InvalidArgument` with `instruction is no longer valid`.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.opcode()` | `Result<Opcode, Error>` | Classified opcode; unknown codes remain `Opcode::Unknown(u32)`. |
| `value.parent_block()` | `Result<BasicBlock<'m, 'ctx>, Error>` | Block that contains the instruction. |
| `value.next_instruction()` | `Result<Option<InstructionValue<'m, 'ctx>>, Error>` | Next instruction in the same block, or `None`. |
| `value.previous_instruction()` | `Result<Option<InstructionValue<'m, 'ctx>>, Error>` | Previous instruction in the same block, or `None`. |
| `value.is_terminator()` | `Result<bool, Error>` | Whether the instruction is a terminator. |
| `value.erase_from_parent()` | `Result<(), Error>` | Erases an unused instruction and bumps the module instruction epoch. |
| `value.replace_all_uses_with(replacement)` | `Result<(), Error>` | RAUW for an instruction. |
| `value.add_phi_incoming(value, block)` | `Result<(), Error>` | Adds an incoming entry to a PHI instruction. |
| `value.phi_incoming_count()` | `Result<usize, Error>` | Number of PHI incoming entries. |
| `value.phi_incoming_value(index)` | `Result<Value<'m, 'ctx>, Error>` | Incoming value at a zero-based index. |
| `value.phi_incoming_block(index)` | `Result<BasicBlock<'m, 'ctx>, Error>` | Incoming predecessor block at a zero-based index. |
| `value.tail_call_kind()` | `Result<TailCallKind, Error>` | Tail-call kind of a call instruction. |
| `value.set_tail_call_kind(kind)` | `Result<(), Error>` | Sets the tail-call kind of a call instruction. |

`erase_from_parent` rejects an instruction that still has users with
`instruction is still used` before calling LLVM. On success all instruction
handles created before the erasure become stale. `replace_all_uses_with`
requires the replacement to belong to the same module and have the same type;
errors are `replacement value belongs to a different LLVM module` and
`replacement value type does not match original value type`.

PHI incoming helpers reject non-PHI instructions with `instruction is not a
phi node`, foreign or stale blocks with `basic block belongs to a different LLVM
module` or `basic block is no longer valid`, blocks in another function with
`phi incoming block must be in the same function`, duplicate blocks with `phi
already has an incoming entry for this block`, mismatched types with `phi
incoming value type does not match phi type`, and out-of-range indices with
`phi incoming index {} is out of bounds`.

`TailCallKind` mirrors LLVM's codes: `None` (0), `Tail` (1), `MustTail` (2),
`NoTail` (3), and `Unknown(u32)`, with `code()` and `name()`. Tail-call
methods reject non-call instructions with `instruction is not a call` and
unknown kinds before calling LLVM.

## PointerValue

Obtain a `PointerValue` from `Builder::build_alloca`,
`build_array_alloca`, `build_malloc`, `build_array_malloc`,
`build_struct_gep`, `Parameter::as_pointer_value`,
`InstructionValue::as_pointer_value`, or `Value::to_pointer_value`.

| Method | Result | Meaning |
|--------|--------|---------|
| `value.to_value()` | `Value<'m, 'ctx>` | Erases the typed handle to a universal `Value`. |
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Pointer type in its context. |
| `value.address_space()` | `Result<u32, Error>` | Address space of the pointer type. |
| `value.name()` | `Result<String, Error>` | Current name; constants and unnamed values return an empty string. |
| `value.set_name(name)` | `Result<(), Error>` | Renames a parameter or instruction result; constants return `value does not support naming`. |
| `value.is_same(other)` | `bool` | Compares the underlying LLVM values. |

`Parameter::as_pointer_value()`, `InstructionValue::as_pointer_value()`, and
`Value::to_pointer_value()` reject non-pointer values with
`ErrorKind::InvalidArgument` and `value is not a pointer`.

## StructValue, ArrayValue, and VectorValue

Obtain these handles from `Parameter::as_struct_value()`,
`Parameter::as_array_value()`, `Parameter::as_vector_value()`,
`InstructionValue::as_struct_value()`, `InstructionValue::as_array_value()`,
`InstructionValue::as_vector_value()`, the matching `Value::to_*_value()`
conversions, or constants wrapped with `ConstantValue::to_value(&module)` and
converted through `Value::to_struct_value`, `to_array_value`, or
`to_vector_value`.

All three provide `to_value()`, `value_type()`, `name()`, `set_name(name)`,
and `is_same(other)` with the same naming and stale-handle rules as
`PointerValue`. `StructValue` wraps struct values without an additional query method;
`ArrayValue::element_count()` returns the array length as
`Result<u64, Error>`, and `VectorValue::element_count()` returns the vector
element count as `Result<u32, Error>`. Mismatched views return
`ErrorKind::InvalidArgument` with `value is not a struct`, `value is not an
array`, or `value is not a vector`.

## Value

`Value<'m, 'ctx>` is the universal borrowed handle for any module value:
arguments, basic blocks, functions, instructions, globals, aliases, IFuncs,
block addresses, and constants. `IntValue`, `FloatValue`, `FunctionValue`,
`InstructionValue`, `PointerValue`, `StructValue`, `ArrayValue`,
`VectorValue`, `BlockAddressValue`, `GlobalVariable`, `GlobalAlias`, and
`GlobalIFunc` provide `to_value()`; `ConstantValue::to_value(&module)` wraps a
context-owned constant as a module-bound value, and
`Module::value_of_constant(constant)` does the same with explicit module
ownership checking.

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
| `value.to_pointer_value()` | `Result<PointerValue, Error>` | Pointer view or `value is not a pointer`. |
| `value.to_struct_value()` | `Result<StructValue, Error>` | Struct view or `value is not a struct`. |
| `value.to_array_value()` | `Result<ArrayValue, Error>` | Array view or `value is not an array`. |
| `value.to_vector_value()` | `Result<VectorValue, Error>` | Vector view or `value is not a vector`. |
| `value.replace_all_uses_with(replacement)` | `Result<(), Error>` | Replaces every use of this value with `replacement`; both values must share a module and type. |
| `value.to_global_variable()` | `Result<GlobalVariable, Error>` | Global variable view or `value is not a global variable`. |
| `value.to_global_alias()` | `Result<GlobalAlias, Error>` | Alias view or `value is not a global alias`. |
| `value.to_global_ifunc()` | `Result<GlobalIFunc, Error>` | IFunc view or `value is not a global ifunc`. |
| `value.to_block_address()` | `Result<BlockAddressValue, Error>` | Block-address view or `value is not a block address`. |

`value_of_constant` returns `ErrorKind::WrongOwner` with `value belongs to a
different LLVM context` for a foreign constant. Handle deletion epochs are
checked before LLVM: a stale global value, block, instruction, or generic value
returns `ErrorKind::InvalidArgument` with `global value is no longer valid`,
`basic block is no longer valid`, `instruction is no longer valid`, or
`value is no longer valid`. Stale `Parameter` typed conversions return
`parameter is no longer valid`, function-value conversions return
`function value is no longer valid`, and a stale `BlockAddressValue` returns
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
