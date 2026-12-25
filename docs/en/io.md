# Memory buffers, module input, and atomic file output

`sllvm::io` owns LLVM memory buffers and atomic byte-file output. It is
re-exported by the root module as `MemoryBuffer` and `write_file_atomic`. The
`Module` type adds parsing, cloning, linking, and inline-assembly operations
that use these buffers. The API is pure Seal: it never exposes raw handles or
requires `unsafe`.

## MemoryBuffer

`MemoryBuffer` owns one LLVM memory buffer and copies or borrows its bytes. It is
independent of every LLVM context and module, and it disposes its buffer exactly
once when dropped.

| Method | Result | Meaning |
|--------|--------|---------|
| `MemoryBuffer::from_bytes(bytes, name)` | `Result<MemoryBuffer, Error>` | Copies `bytes` into a new buffer with `name`. |
| `MemoryBuffer::from_file(path)` | `Result<MemoryBuffer, Error>` | Reads the file at `path` into a new buffer. |
| `len()` | `usize` | Number of stored bytes. |
| `is_empty()` | `bool` | True when the buffer stores zero bytes. |
| `bytes()` | `Result<*[u8], Error>` | Borrowed byte view valid while the buffer is borrowed. |
| `to_vec()` | `Result<Vec<u8>, Error>` | Owned copy of every byte. |

```seal
let bytes: [u8; 4] = [0u8, 1u8, 254u8, 255u8];
let buffer = MemoryBuffer::from_bytes(&bytes[..], "unit-buffer")?;
assert_eq!(buffer.len(), 4usize);
assert!(!buffer.is_empty());
let view = buffer.bytes()?;
assert_eq!(view.len(), 4usize);
let copied = buffer.to_vec()?;
assert_eq!(copied.len(), 4usize);

let file_buffer = MemoryBuffer::from_file("input.bin")?;
assert!(file_buffer.len() >= 0usize);
```

`from_bytes` copies the input, so mutating or dropping the source slice after
creation does not change the buffer. `from_file` reads the complete file; an
empty file creates an empty buffer. The `bytes()` view borrows the buffer and
cannot outlive it; `to_vec()` allocates an independent copy. An empty buffer
returns an empty view and an empty `Vec`.

Validation and errors:

- An empty buffer name returns `ErrorKind::InvalidArgument` with
  `buffer name must not be empty`; an interior zero byte returns
  `ErrorKind::NulInString` with the byte position.
- An empty file path returns `ErrorKind::InvalidArgument` with
  `path must not be empty`; an interior zero byte returns
  `ErrorKind::NulInString` with the byte position.
- A missing or unreadable file returns `ErrorKind::IoFailed` with LLVM's copied
  diagnostic when available.
- Allocation failures return `ErrorKind::AllocationFailed`.
- A non-empty buffer whose LLVM start pointer is null returns
  `ErrorKind::NullHandle` defensively.

## Atomic file writes

`io::write_file_atomic(path, bytes)` writes every byte to `path` atomically:

```seal
let payload: [u8; 3] = [1u8, 2u8, 3u8];
write_file_atomic("output/module.ll", &payload[..])?;
```

The algorithm is:

1. Validate that `path` is non-empty and contains no interior zero byte.
2. Try sibling temporary names `path.sllvm-tmp.0` through
   `path.sllvm-tmp.1023`, opening each with write access and exclusive creation.
   Collisions with existing files are skipped without modifying them.
3. Write every byte to the temporary file, call `sync_all` to sync file data and
   metadata, then close it.
4. Rename the temporary file over `path`.
5. On any failure, remove the temporary file before returning. If removal also
   fails, both failures appear in the returned `IoFailed` message. The previous
   destination is preserved because the rename never completed.

The temporary file is a sibling in the destination directory, so it is on the
same file system and the final rename is atomic. Parent directories are not
created implicitly. An empty path returns `ErrorKind::InvalidArgument` with
`path must not be empty`; an interior zero byte returns `ErrorKind::NulInString`
with the byte position. Every operating-system failure returns
`ErrorKind::IoFailed` with the operation, path, OS message, and raw OS code when
available. Successful writes and failures leave no temporary file behind.

## Module output methods

`Module` adds three output methods:

| Method | Result | Meaning |
|--------|--------|---------|
| `write_ir_to_file(path)` | `Result<(), Error>` | Prints LLVM IR text and writes it atomically. |
| `write_bitcode_to_memory_buffer()` | `Result<MemoryBuffer, Error>` | Writes bitcode into an owned independent buffer. |
| `write_bitcode_to_file(path)` | `Result<(), Error>` | Writes bitcode atomically through an owned memory buffer. |

```seal
module.write_ir_to_file("output/module.ll")?;
let bitcode = module.write_bitcode_to_memory_buffer()?;
assert!(!bitcode.is_empty());
module.write_bitcode_to_file("output/module.bc")?;
```

LLVM's path-based bitcode writer is never used: bitcode is generated with
`LLVMWriteBitcodeToMemoryBuffer`, copied into a Seal byte vector, and written by
`write_file_atomic`. File failures return the same typed errors as the atomic
writer and preserve an existing destination. Printing, bitcode generation, or
allocation failures return their own typed errors without touching the path.
These methods do not verify the module implicitly; call `verify()` first when
the output must be valid IR.

## Module input methods

`Module` provides six parsing constructors. Parsed modules borrow the supplied
`Context` and are independent of the input buffer after the call.

| Method | Result | Meaning |
|--------|--------|---------|
| `Module::parse_ir(context, ir)` | `Result<Module, Error>` | Parses IR text into a module. |
| `Module::parse_ir_file(context, path)` | `Result<Module, Error>` | Reads a file and parses its IR text. |
| `Module::parse_ir_buffer(context, buffer)` | `Result<Module, Error>` | Parses IR text from a borrowed `MemoryBuffer`. |
| `Module::parse_bitcode(context, bytes)` | `Result<Module, Error>` | Parses arbitrary bitcode bytes into a module. |
| `Module::parse_bitcode_file(context, path)` | `Result<Module, Error>` | Reads a file and parses its bitcode. |
| `Module::parse_bitcode_buffer(context, buffer)` | `Result<Module, Error>` | Parses bitcode from a borrowed `MemoryBuffer`. |

```seal
let ir = module.print_to_string()?;
let from_text = Module::parse_ir(&context, ir.as_str())?;
let from_bytes = Module::parse_bitcode(&context, bitcode.as_slice())?;
let from_buffer = Module::parse_ir_buffer(&context, &buffer)?;
let from_file = Module::parse_ir_file(&context, "input.ll")?;
```

IR parsing uses `LLVMParseIRInContext2`; bitcode parsing uses
`LLVMParseBitcodeInContext2`. Both readers are non-consuming: the input buffer
only needs to stay live for the parse call. Bitcode input accepts arbitrary
bytes, including empty input and embedded zero bytes. IR text rejects an
interior zero byte with `ErrorKind::NulInString` before parsing. Invalid IR or
bitcode returns `ErrorKind::InvalidArgument` with the copied LLVM diagnostic
when one is available; file-open failures return `ErrorKind::IoFailed`; empty
paths return `ErrorKind::InvalidArgument`; and interior NUL bytes in paths
return `ErrorKind::NulInString`.

The parsed module identifier starts as the memory buffer name: `sllvm-parse-ir`
for `parse_ir`, `sllvm-parse-bitcode` for `parse_bitcode`, the file path for
file readers, and the supplied buffer name for buffer readers. The IR
`source_filename` is preserved when present. Use `set_identifier` to restore a
preferred identifier after an IR text or file round trip. Parse failures never
change the caller's diagnostic handler, payload, enabled flag, or buffered
diagnostics: parsing runs with a private scoped capture sink and restores the
previous state on success and failure.

## Cloning, linking, and inline assembly

`module.clone()` returns an independent module in the same context. The clone
has fresh private epoch state and fresh handles; modifying the clone does not
change the original. An allocation failure returns `ErrorKind::AllocationFailed`.

`module.link_from(source)` links `source` into the destination and consumes
`source` by value, because `LLVMLinkModules2` destroys the source module on
success and failure. A source from another context returns
`ErrorKind::WrongOwner` with
`source module belongs to a different LLVM context`; the destination stays
unchanged and the source is still consumed. A link error returns
`ErrorKind::LinkFailed` with the captured LLVM diagnostic when one is available.
Linking can replace or remove destination symbols, so all destination global,
block, and instruction handle epochs advance before the call returns, on
success and failure. The destination is not transactional after a failed link;
callers must reload handles and verify it. Link diagnostics use a private
scoped sink, so the caller's handler, payload, and buffered diagnostics stay
unchanged.

```seal
let mut destination = Module::new(&context, "destination")?;
destination.link_from(source)?;
destination.verify()?;
```

Module-level inline assembly is module text, separate from value-level
`InlineAsmValue`:

| Method | Result | Meaning |
|--------|--------|---------|
| `inline_asm()` | `Result<String, Error>` | Returns an owned copy of the stored inline assembly. |
| `set_inline_asm(text)` | `Result<(), Error>` | Replaces the inline assembly; empty text clears it. |
| `append_inline_asm(text)` | `Result<(), Error>` | Appends non-empty text; empty text is a no-op. |

```seal
module.set_inline_asm("nop")?;
module.append_inline_asm("int3")?;
let asm = module.inline_asm()?;
assert_eq!(asm.as_str(), "nop\nint3\n");
module.set_inline_asm("")?;
```

All three methods reject interior zero bytes with `ErrorKind::NulInString` and
leave the previous text unchanged on error. LLVM may normalize non-empty text
with trailing or separating newlines; `inline_asm()` returns LLVM's stored
text, and printed IR emits `module asm` lines.

## Text output surface

Existing text output methods copy LLVM-allocated strings and dispose every
allocation on success and error paths:

- `Module::print_to_string()` prints textual IR.
- `Value`, `ConstantValue`, `InlineAsmValue`, and `BlockAddressValue`
  `print_to_string()` print values.
- `Type::print_to_string()` prints type spellings.
- `Metadata` and `MetadataValue` `print_to_string()` print metadata.
- Debug metadata handles expose `print_to_string()` for their LLVM text and the
  module debug helpers use it for structured queries.

`Module::verify()` returns `VerifyFailed` with LLVM's copied message.
`Function::verify()` returns the same kind with the copied module-verifier
message when available; see [functions.md](functions.md).
