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

## Integer flags and bitwise operations

`IntegerArithmeticFlags` carries the `nsw`, `nuw`, and `exact` modifiers.
Construct flag sets with `none()`, `nsw()`, `nuw()`, `exact()`, or
`from_bools(nsw, nuw, exact)`, and query them with `has_nsw()`, `has_nuw()`,
`has_exact()`, and `is_empty()`.

| Method | Accepts |
|--------|---------|
| `build_add_with_flags`, `build_sub_with_flags`, `build_mul_with_flags` | `nsw` and `nuw` |
| `build_sdiv_with_flags`, `build_udiv_with_flags` | `exact` |
| `build_shl_with_flags` | `nsw` and `nuw` |
| `build_lshr_with_flags`, `build_ashr_with_flags` | `exact` |

Each flagged method validates operand ownership and matching integer types like
plain arithmetic, then rejects unsupported flags before calling LLVM with
`ErrorKind::InvalidArgument` and `nsw flag is not valid for NAME`,
`nuw flag is not valid for NAME`, or `exact flag is not valid for NAME`.

Plain shifts and bitwise instructions are `build_shl`, `build_lshr`,
`build_ashr`, `build_and`, `build_or`, and `build_xor`. All return
`Result<IntValue<'m, 'ctx>, Error>` and use the same operand validation as
integer arithmetic.

## Floating-point constants and arithmetic

`builder.float_constant(float_type, value)` creates a floating-point constant
from an `f64` and returns `Result<FloatValue<'m, 'ctx>, Error>`. A type from
another context returns `ErrorKind::WrongOwner` with
`type belongs to a different LLVM context`; a non-floating type returns
`ErrorKind::InvalidArgument` with `type is not a floating-point type`.
`FloatValue` provides `value_type()`, `to_value()`, `name()`, `set_name()`, and
`is_same()`. Naming a constant returns `ErrorKind::InvalidArgument` with
`floating-point constant cannot be named`.

`build_fadd`, `build_fsub`, `build_fmul`, `build_fdiv`, `build_frem`, and
`build_fneg` return `Result<FloatValue<'m, 'ctx>, Error>`. Their `_with_flags`
variants accept a `FastMathFlags` value. Both operands must be floating-point
values from the builder's module with the same type; a foreign value returns
`ErrorKind::WrongOwner` with `value belongs to a different LLVM module`, and a
type mismatch returns `ErrorKind::InvalidArgument` with
`floating operands must have the same type`.

`FastMathFlags` mirrors `LLVMFastMathFlags`: `allow_reassoc()` (bit 0),
`no_nans()` (bit 1), `no_infs()` (bit 2), `no_signed_zeros()` (bit 3),
`allow_reciprocal()` (bit 4), `allow_contract()` (bit 5), and `approx_func()`
(bit 6). `all()` returns all seven bits (`127`). `from_bits(bits)` rejects any
bit outside `0..=127` with `ErrorKind::InvalidArgument` and
`unknown fast-math flag`. `bits()`, `contains(other)`, `union(other)`, and
`is_empty()` inspect flag values.

## Comparisons

`build_icmp(predicate, lhs, rhs, name)` accepts an `IntPredicate` and returns an
`i1` `IntValue`. `IntPredicate` provides `Eq`, `Ne`, `Ugt`, `Uge`, `Ult`,
`Ule`, `Sgt`, `Sge`, `Slt`, `Sle`, and `Unknown(u32)` with the LLVM codes 32
through 41. `build_fcmp(predicate, lhs, rhs, name)` accepts a `RealPredicate`
and returns an `i1` `IntValue`. `RealPredicate` provides `False`, `Oeq`, `Ogt`,
`Oge`, `Olt`, `Ole`, `One`, `Ord`, `Uno`, `Ueq`, `Ugt`, `Uge`, `Ult`, `Ule`,
`Une`, `True`, and `Unknown(u32)` with the LLVM codes 0 through 15. Both enums
provide `code()` and `name()`.

Operand ownership and matching types are validated like arithmetic. An
`Unknown` integer predicate returns `ErrorKind::InvalidArgument` with
`unknown integer comparison predicate`; an out-of-range floating predicate
returns `ErrorKind::InvalidArgument` with
`unknown floating-point comparison predicate`.

## Casts and freeze

| Method | Source to destination |
|--------|----------------------|
| `build_trunc(value, destination_type, name)` | Integer to narrower integer |
| `build_zext(value, destination_type, name)` | Integer to wider integer |
| `build_sext(value, destination_type, name)` | Integer to wider integer |
| `build_fptrunc(value, destination_type, name)` | Floating-point to narrower floating-point |
| `build_fpext(value, destination_type, name)` | Floating-point to wider floating-point |
| `build_fptoui(value, destination_type, name)` | Floating-point to integer |
| `build_fptosi(value, destination_type, name)` | Floating-point to integer |
| `build_uitofp(value, destination_type, name)` | Integer to floating-point |
| `build_sitofp(value, destination_type, name)` | Integer to floating-point |
| `build_ptrtoint(value, destination_type, name)` | Pointer `Value` to integer |
| `build_inttoptr(value, destination_type, name)` | Integer to pointer `Value` |
| `build_bitcast(value, destination_type, name)` | Pointer or same-width scalar/fixed-vector `Value` |
| `build_addrspacecast(value, destination_type, name)` | Pointer to pointer with a different address space |
| `build_freeze(value, name)` | Any first-class `Value` |

Integer and floating casts return the matching typed value handle; pointer and
`freeze` operations return `Value<'m, 'ctx>`. Destination types must belong to
the builder's context, and values must belong to its module. Validation errors
include:

- wrong destination category: `trunc destination must be an integer type`,
  `zext destination must be an integer type`, `sext destination must be an
  integer type`, `fptrunc destination must be a floating-point type`, `fpext
  destination must be a floating-point type`, `fptoui destination must be an
  integer type`, `fptosi destination must be an integer type`, `uitofp
  destination must be a floating-point type`, `sitofp destination must be a
  floating-point type`, `ptrtoint destination must be an integer type`, or
  `inttoptr destination must be a pointer type`;
- wrong destination width: `trunc requires source width greater than
  destination width`, `zext requires destination width greater than source
  width`, `sext requires destination width greater than source width`,
  `fptrunc requires source width greater than destination width`, or `fpext
  requires destination width greater than source width`;
- wrong source or destination pointer form: `ptrtoint source must be a pointer
  value`, `addrspacecast source must be a pointer value`, `addrspacecast
  destination must be a pointer type`, `bitcast cannot change address space;
  use build_addrspacecast`, `bitcast cannot convert between pointer and
  non-pointer types`, or `addrspacecast requires different source and
  destination address spaces`;
- unsupported bitcast type or width: `bitcast requires scalar or fixed-vector
  types`, `bitcast requires source and destination types of the same bit
  width`, or `bitcast pointer width is not known without a data layout`;
- non-first-class `freeze`: `freeze requires a first-class value`.

## Extended terminators

`build_switch(condition, default_destination, case_values, case_blocks)`
requires a non-empty case list with equal value and block lengths; every case
value must be an integer constant of the condition type and distinct, and every
destination must be in the current function. Errors include `switch requires at
least one case`, `switch case values and destinations must have the same
length`, `switch case value must be an integer constant`, `switch case value
type must match condition type`, `switch case values must be distinct`, and
`too many switch cases`.

`build_indirectbr(address, destinations)` takes a pointer `Value` and a
non-empty distinct destination list. Errors include `indirectbr address must be
a pointer value`, `indirectbr requires at least one destination`, `indirectbr
destinations must be distinct`, and `too many indirect branch destinations`.

`build_invoke(function, arguments, then_block, catch_block, name)` validates
arguments like `build_call`; the two destinations must be different blocks in
the current function (otherwise `invoke then and catch destinations must be
different`). LLVM verification requires the unwind destination to begin with a
`landingpad` or other exceptional instruction.

`build_landingpad(result_type, cleanup, clauses, name)` returns a `Value`.
The current function must have a personality (`landingpad requires a function
personality`); `result_type` must be a struct type in the builder's context
(`landingpad result type must be a struct type`); each clause must be a
constant pointer or array in the context (`landingpad clause must be a pointer
or array constant`); and an empty clause list requires cleanup
(`landingpad requires cleanup or at least one clause`). Excess clauses return
`too many landingpad clauses`.

`build_resume(exception)` requires a non-void exception value and a function
personality; errors are `resume requires a function personality` and `resume
requires a non-void value`.

`build_callbr(function, arguments, default_destination, indirect_destinations,
name)` requires an LLVM intrinsic callee (`llvm.` prefix) and returns
`callbr callee must be inline assembly or an LLVM intrinsic` otherwise. The
indirect destination list must be non-empty, distinct from the default and
from each other (`callbr requires at least one indirect destination`, `too
many callbr indirect destinations`, `callbr destinations must be distinct`).
For inline assembly use `build_callbr_inline_asm(callee, arguments,
default_destination, indirect_destinations, name)`; the inline assembly must
belong to the builder's context and have a label constraint (`!`), otherwise
`callbr inline assembly requires a label constraint`. Both forms validate call
arguments like `build_call` and destinations like `build_br`.

`build_ret_float(value)` builds a floating-point `ret` and validates the
current function with the same errors as `build_ret`: mismatched types return
`return value type does not match function return type` and a void function
returns `function return type is void; use build_ret_void`.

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
