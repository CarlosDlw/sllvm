# Memory buffers and atomic file output

`sllvm::io` owns LLVM memory buffers and atomic byte-file output. It is
re-exported by the root module as `MemoryBuffer` and `write_file_atomic`. The
API is pure Seal: it never exposes raw handles or requires `unsafe`.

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
