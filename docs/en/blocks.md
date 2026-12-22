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

## Block names

`block.name()` returns an owned `Result<String, Error>` and is empty for an
unnamed block. `block.set_name(name)` replaces the name with a Unicode or empty
string, rejects interior zero bytes with `ErrorKind::NulInString` without
changing the previous name, and lets LLVM assign a unique numeric suffix when
another block in the same function already has that name.

Renaming a block updates `named_basic_block`: the old name stops resolving and
the stored new name resolves to the same block.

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
