# Instruction builder

`Builder<'m, 'ctx>` owns one LLVM instruction builder and borrows the module it
edits. It disposes the LLVM builder exactly once in `Drop`. Dropping or
mutably borrowing the module while the builder is live is a compile error.
Every public signature uses safe Seal types: no raw pointers, C handles, or
`unsafe`.

`Builder::new(&module)` creates an unpositioned builder. Set a position before
building any instruction.

## Positions

| Method | Result | Meaning |
|--------|--------|---------|
| `builder.position_at_end(block)` | `Result<(), Error>` | Inserts new instructions at the end of `block`. |
| `builder.position_before(instruction)` | `Result<(), Error>` | Inserts new instructions immediately before `instruction`. |
| `builder.clear_insertion_point()` | `Result<(), Error>` | Removes the insertion position. |
| `builder.insertion_block()` | `Option<BasicBlock<'m, 'ctx>>` | Current insertion block, or `None` when unpositioned. |
| `builder.context()` | `*'ctx Context` | Owning context of the builder. |

Position validation runs before LLVM is called:

- Building without a position returns `ErrorKind::InvalidArgument` with
  `builder has no insertion position`.
- `position_at_end` on a block that already has a terminator, and building a
  non-terminator while positioned at the end of a terminated block, return
  `ErrorKind::InvalidArgument` with `basic block already has a terminator`.
- Passing a block from another module to `position_at_end` returns
  `ErrorKind::WrongOwner` with
  `basic block belongs to a different LLVM module`.
- Passing an instruction from another module to `position_before` returns
  `ErrorKind::WrongOwner` with
  `instruction belongs to a different LLVM module`.

A failed position request keeps the previous position unchanged. To insert
before an existing terminator, call `position_before(terminator)`; non-terminator
builds remain valid there and are placed in call order by LLVM. A block accepts
only one terminator.

## Constants

`builder.int_constant(type, value)` creates an integer constant and returns
`Result<IntValue<'m, 'ctx>, Error>`.

- `type` must be an integer type in the builder's context. A non-integer type
  returns `ErrorKind::InvalidArgument` with `type is not an integer type`; a
  type from another context returns `ErrorKind::WrongOwner` with
  `type belongs to a different LLVM context`.
- `value` is an `i64`. Its low bits are used for the target width; negative
  values set LLVM's sign-extension rule for widths above 64 bits.
- The constant handle borrows the module. `IntValue::set_name` rejects
  constants with `integer constant cannot be named`.

## Integer arithmetic

| Method | LLVM instruction |
|--------|------------------|
| `builder.build_add(lhs, rhs, name)` | `add` |
| `builder.build_sub(lhs, rhs, name)` | `sub` |
| `builder.build_mul(lhs, rhs, name)` | `mul` |
| `builder.build_sdiv(lhs, rhs, name)` | `sdiv` |
| `builder.build_udiv(lhs, rhs, name)` | `udiv` |
| `builder.build_srem(lhs, rhs, name)` | `srem` |
| `builder.build_urem(lhs, rhs, name)` | `urem` |

Each method returns `Result<IntValue<'m, 'ctx>, Error>`. Both operands must be
integers from the builder's module with the same type:

- a value from another module returns `ErrorKind::WrongOwner` with
  `value belongs to a different LLVM module`;
- operands of different types return `ErrorKind::InvalidArgument` with
  `integer operands must have the same type`;
- an interior zero byte in `name` returns `ErrorKind::NulInString` before LLVM
  is called; an empty name creates an unnamed instruction.

LLVM's IR builder may constant-fold arithmetic whose operands are both
constants. The returned `IntValue` then wraps the folded constant, so naming it
returns `integer constant cannot be named`; use a parameter or instruction
operand when a named arithmetic instruction is required.

## Terminators

| Method | Valid when | Result |
|--------|------------|--------|
| `builder.build_ret(value)` | Current function returns a type matching `value` | `InstructionValue<'m, 'ctx>` |
| `builder.build_ret_void()` | Current function returns `void` | `InstructionValue<'m, 'ctx>` |
| `builder.build_br(destination)` | Destination is in the current function | `InstructionValue<'m, 'ctx>` |
| `builder.build_condbr(condition, then_block, else_block)` | `condition` is `i1`; both destinations are in the current function | `InstructionValue<'m, 'ctx>` |
| `builder.build_unreachable()` | Current block lacks a terminator | `InstructionValue<'m, 'ctx>` |

Terminators return void-typed `InstructionValue` handles; non-empty naming is
rejected with `void instruction cannot have a name`. Validation errors:

- `build_ret` in a void function: `ErrorKind::InvalidArgument` with
  `function return type is void; use build_ret_void`;
- `build_ret_void` in a non-void function: `ErrorKind::InvalidArgument` with
  `function return type is not void`;
- mismatched return value: `ErrorKind::InvalidArgument` with
  `return value type does not match function return type`;
- value or condition from another module: `ErrorKind::WrongOwner` with
  `value belongs to a different LLVM module`;
- non-`i1` condition: `ErrorKind::InvalidArgument` with
  `condition must be an i1 integer value`;
- branch destination in another function: `ErrorKind::InvalidArgument` with
  `branch destination must be in the same function`.

## Calls

`builder.build_call(function, arguments, name)` builds a direct call and
returns `Result<InstructionValue<'m, 'ctx>, Error>`. `arguments` is a Seal
slice of `IntValue` handles, such as `&args[..]`.

- The callee must belong to the builder's module; otherwise the call returns
  `ErrorKind::WrongOwner` with
  `function value belongs to a different LLVM module`.
- Each argument must belong to the builder's module; otherwise the call returns
  `ErrorKind::WrongOwner` with `value belongs to a different LLVM module`.
- The argument count must be at least the number of fixed parameters, and
  exactly equal for non-vararg functions. Otherwise the call returns
  `ErrorKind::InvalidArgument` with
  `call argument count does not match function signature`.
- Each fixed argument must match its parameter type. Otherwise the call returns
  `ErrorKind::InvalidArgument` with
  `call argument N type does not match function parameter type`.
- A void-returning callee requires an empty `name`. A non-empty name returns
  `ErrorKind::InvalidArgument` with `void call cannot have a name`; LLVM's
  verifier forbids named void instructions. An empty name is valid and yields
  an unnamed call.
- An interior zero byte in `name` returns `ErrorKind::NulInString` before LLVM
  is called.

Use `call.as_int_value()` to consume an integer call result. A void call
rejects `as_int_value()` with `value is not an integer`.

## Example

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;

func build_choose_module(context: *Context) -> Result<Module, Error> {
  let module = Module::new(context, "choose")?;
  let i32_type = context.int32_type()?;
  let i1_type = context.int1_type()?;
  let params = [i1_type, i32_type, i32_type];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("choose", function_type)?;
  let condition_parameter = function.param(0)?;
  let condition = condition_parameter.as_int_value()?;
  let left_parameter = function.param(1)?;
  let left = left_parameter.as_int_value()?;
  let right_parameter = function.param(2)?;
  let right = right_parameter.as_int_value()?;
  let entry = function.append_basic_block("entry")?;
  let then_block = function.append_basic_block("then")?;
  let else_block = function.append_basic_block("else")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let one = builder.int_constant(i32_type, 1)?;
  let adjusted = builder.build_add(left, one, "adjusted")?;
  builder.build_condbr(condition, then_block, else_block)?;
  builder.position_at_end(then_block)?;
  builder.build_ret(adjusted)?;
  builder.position_at_end(else_block)?;
  builder.build_ret(right)?;
  module.verify()?;
  Result::Ok(module)
}
```

## Lifetimes and safety

`Builder<'m, 'ctx>` borrows the module for the builder region. A value or
instruction handle returned by the builder is tied to the module region, not to
the builder borrow, so it remains usable across later position changes: a value
computed in an entry block can be returned from a successor block.

The FFI layer validates builder handles, converts names through the shared
NUL-rejecting C string helper, and checks every returned handle before wrapping
it. LLVM owns module values and instructions; `Builder` owns only the LLVM
builder object and frees it once on drop. See [values.md](values.md) for the
typed handles, [functions.md](functions.md) for function signatures, and
[architecture.md](architecture.md) for the layer model.
