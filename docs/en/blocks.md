# Basic blocks

`BasicBlock<'m, 'ctx>` is a borrowed, `Copy` handle for one LLVM basic block.
LLVM owns the block inside its function and module; the handle never disposes
LLVM memory. Dropping the module while a block handle is live is a compile
error, and all block methods take a shared borrow of the module.

The public API is pure Seal: no raw pointers, C handles, or `unsafe` blocks.

## Appending blocks

A newly created function is a declaration with zero basic blocks.
`function.append_basic_block(name)` adds a block to the function:

```seal
let function = module.add_function("blocks", function_type)?;
assert!(function.is_declaration());
assert_eq!(function.basic_block_count(), 0);
let entry = function.append_basic_block("entry")?;
assert!(function.is_definition());
assert_eq!(entry.name()?.as_str(), "entry");
```

Appending the first block makes the function a definition and makes that block
its entry block. An interior zero byte in `name` returns
`ErrorKind::NulInString` before LLVM is called and leaves the function
unchanged. An empty name creates an unnamed block. Duplicate names receive a
unique numeric suffix from LLVM; the stored name is available through
`block.name()`.

`append_basic_block` accepts a `*Function` shared borrow, so a declaration or
existing definition can receive more blocks while handles remain live.

## Querying blocks

| Method | Result | Meaning |
|--------|--------|---------|
| `function.basic_block_count()` | `usize` | Number of blocks; zero for a declaration. |
| `function.entry_block()` | `Option<BasicBlock<'m, 'ctx>>` | First block, or `None` for a declaration. |
| `function.basic_block_at(index)` | `Option<BasicBlock<'m, 'ctx>>` | Block at `index`, or `None` when out of range. |
| `function.named_basic_block(name)` | `Result<Option<BasicBlock<'m, 'ctx>>, Error>` | Exact-name lookup; `NulInString` for an interior zero byte. |

`block.is_same(other)` compares the underlying LLVM handle, so a block obtained
from `append_basic_block`, `entry_block`, `basic_block_at`, or
`named_basic_block` compares equal for the same LLVM block.

The infallible function accessors `basic_block_count`, `entry_block`,
`last_basic_block`, and `basic_block_at` validate the function epoch and panic
with `function is no longer valid` for a stale function handle. Fallible block
queries such as `append_basic_block`, `named_basic_block`, and block editing
methods return `ErrorKind::InvalidArgument` with `function is no longer valid`
for a stale function, `basic block is no longer valid` for a stale block, and
`ErrorKind::WrongOwner` with
`basic block belongs to a different LLVM module` for a foreign module.

## Block names

`block.name()` returns an owned `Result<String, Error>` and is empty for an
unnamed block. `block.set_name(name)` replaces the name with a Unicode or empty
string, rejects interior zero bytes with `ErrorKind::NulInString` without
changing the previous name, and lets LLVM assign a unique numeric suffix when
another block in the same function already has that name.

Renaming a block updates `named_basic_block`: the old name stops resolving and
the stored new name resolves to the same block.

## Editing and moving blocks

`Function` exposes block editing methods. All of them validate that the
references belong to the same function and module and are current before
calling LLVM.

| Method | Result | Meaning |
|--------|--------|---------|
| `function.insert_basic_block_before(before, name)` | `Result<BasicBlock, Error>` | Inserts a block immediately before `before`. |
| `function.insert_basic_block_after(after, name)` | `Result<BasicBlock, Error>` | Inserts a block immediately after `after`; after the last block appends. |
| `function.last_basic_block()` | `Option<BasicBlock>` | Last block, or `None` for a declaration. |
| `function.move_basic_block_before(block, position)` | `Result<(), Error>` | Moves `block` before `position`; moving a block before itself is a no-op. |
| `function.move_basic_block_after(block, position)` | `Result<(), Error>` | Moves `block` after `position`; moving a block after itself is a no-op. |
| `function.delete_basic_block(block)` | `Result<(), Error>` | Validated atomic deletion of `block` and its instructions. |

A block from another module returns `ErrorKind::WrongOwner` with
`basic block belongs to a different LLVM module`; a block in another function
returns `ErrorKind::InvalidArgument` with `basic block does not belong to
function`; a stale block returns `ErrorKind::InvalidArgument` with
`basic block is no longer valid`.

Deleting a block rejects a block value or instruction value used outside the
block with `basic block is still used`, and rejects a block referenced by a
block-address constant with `basic block has a block address`. The block-address
check covers constants in global initializers, aliases, IFunc resolvers,
function personalities, instruction operands, debug records, metadata
attachments, and named metadata, including parsed, cloned, and linked modules.
Both checks run before LLVM, so a rejected deletion leaves the function
unchanged. Deleting the sole block leaves a function declaration. LLVM 23.1 has
no safe detached-block delete, so deletion is atomic.

## Block and instruction queries

| Method | Result | Meaning |
|--------|--------|---------|
| `block.function()` | `Result<Function, Error>` | Function that owns the block. |
| `block.next_block()` / `block.previous_block()` | `Result<Option<BasicBlock>, Error>` | Neighbor block in module order. |
| `block.terminator()` | `Result<Option<InstructionValue>, Error>` | Terminator instruction, if present. |
| `block.instruction_count()` | `Result<usize, Error>` | Number of instructions in the block. |
| `block.first_instruction()` / `block.last_instruction()` | `Result<Option<InstructionValue>, Error>` | First or last instruction, or `None`. |
| `block.instruction_at(index)` | `Result<Option<InstructionValue>, Error>` | Instruction at `index`, or `None` when out of range. |
| `block.predecessor_count()` | `Result<usize, Error>` | Control-flow predecessor edges from the function. |
| `block.predecessor_at(index)` | `Result<Option<BasicBlock>, Error>` | Predecessor edge `index`, or `None` when out of range. |

Deleting any block advances the module block and instruction epochs. Every
`BasicBlock`, `InstructionValue`, block `Value`, and block-scoped or
instruction-scoped `IntValue` from before the deletion then returns
`ErrorKind::InvalidArgument` with `basic block is no longer valid`,
`instruction is no longer valid`, or `value is no longer valid`. A builder
positioned in a deleted block or before a deleted instruction returns
`builder insertion position is no longer valid` until its insertion point is
repositioned or cleared. Fresh lookups return current handles.

## Verification and printing

`module.verify()` checks the IR with LLVM's verifier. A module with only
declarations verifies; a definition whose block has no terminator returns
`ErrorKind::VerifyFailed` with LLVM's copied message. Verification does not
modify handles, so blocks remain usable after a failed check.

`module.print_to_string()` returns the module IR as an owned `String`. More
details are in [modules.md](modules.md); the consumer tests in
`tests/blocks.sl` exercise declarations, named blocks, verification failure,
and printed IR.

## Lifetimes and safety

`BasicBlock<'m, 'ctx>` borrows the owning module and context. It is `Copy` and
`Clone` and has no `Drop`; LLVM releases all blocks with their module. The
public struct keeps its raw handle and owner reference private. The FFI layer validates null handles and NUL bytes before calling LLVM, and
the function/block handles keep their owner links intact.
