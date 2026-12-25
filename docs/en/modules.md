# Modules

`Module<'ctx>` owns one LLVM module associated with a `Context`. The module
borrows its context for the module lifetime, so dropping or mutably borrowing
the context while a module is live is a compile error. `Module` is not `Copy`;
it disposes the LLVM module exactly once when dropped.

The public API is pure Seal: no raw pointers, C handles, or `unsafe` blocks.

## Creating a module

`Module::new(&context, name)` creates an empty module with the given name:

```seal
let context = Context::new()?;
let mut module = Module::new(&context, "unit-module")?;
```

LLVM initializes both the module identifier and the source filename to `name`.
An empty name is valid. An interior zero byte in `name` returns
`ErrorKind::NulInString` with the byte position before LLVM is called. A null
LLVM allocation returns `ErrorKind::AllocationFailed`.

`module.context()` returns the `*Context` that owns the module.

Named metadata and module flags are documented in
[metadata.md](metadata.md): `named_metadata`, `named_metadata_or_insert`,
`named_metadata_first`, `named_metadata_last`, `named_metadata_operands`,
`add_named_metadata_operand`, `add_module_flag`, `module_flag`, and
`module_flags`.

## Metadata

All metadata getters return an owned copy as `Result<String, Error>`; all
setters require `*mut Module` and return `Result<(), Error>`.

| Getter | Setter | LLVM concept |
|--------|--------|--------------|
| `identifier()` | `set_identifier(identifier)` | Module identifier |
| `source_filename()` | `set_source_filename(source_filename)` | Original source filename |
| `target_triple()` | `set_target_triple(triple)` | Target triple |
| `data_layout()` | `set_data_layout(layout)` | Data layout string |

```seal
module.set_identifier("renamed-module")?;
module.set_source_filename("src/main.seal")?;
module.set_target_triple("x86_64-unknown-linux-gnu")?;
module.set_data_layout("e-m:e-p:64:64")?;

assert_eq!(module.identifier()?.as_str(), "renamed-module");
assert_eq!(module.source_filename()?.as_str(), "src/main.seal");
assert_eq!(module.target_triple()?.as_str(), "x86_64-unknown-linux-gnu");
assert_eq!(module.data_layout()?.as_str(), "e-m:e-p:64:64");
```

Setters accept Unicode strings and an empty string clears the value. An
interior zero byte returns `ErrorKind::NulInString` with its byte position; the
previous value stays unchanged. The identifier and source filename getters use
the exact byte length reported by LLVM, so embedded NUL bytes are preserved if
LLVM ever exposes them; invalid UTF-8 returns `ErrorKind::InvalidUtf8`.

`set_target_triple` only stores the string. Triple validation happens when a
target machine is created.

## Data layout validation

LLVM's C setter for data layouts aborts the process on malformed input. sllvm
prevents that before the setter can be reached:

- An interior zero byte returns `ErrorKind::NulInString`.
- Non-printable ASCII characters, quotes, and backslashes return
  `ErrorKind::InvalidArgument` with
  `data layout must contain printable ASCII characters without quotes or backslashes`.
- Other malformed layouts are validated with LLVM's own IR parser in an
  isolated temporary context. A parse failure returns
  `ErrorKind::InvalidArgument` with LLVM's copied parser message.
- The previous layout stays unchanged on every error path.
- An empty string clears the layout.

The temporary context and temporary parsed module are disposed on success and
on every error path.

## Verification and printing

`module.verify()` runs LLVM's module verifier and returns `Result<(), Error>`:

```seal
module.verify()?;
```

It calls `LLVMVerifyModule` with `LLVMReturnStatusAction`, so LLVM returns a
status and an owned message instead of printing to stderr or aborting. A valid
module returns `Ok(())`; an invalid module returns `ErrorKind::VerifyFailed`
with a copied copy of LLVM's message when one is available. Verification does
not modify the module or consume any handle, and it takes a shared borrow of
the module, so it can run while function or block handles are live.

`module.print_to_string()` returns the textual LLVM IR as an owned
`Result<String, Error>`:

```seal
let ir = module.print_to_string()?;
```

The LLVM-allocated string is copied into Seal memory and disposed on success
and on every error path. Printing works for declarations, definitions, and
modules that do not verify yet; use `verify()` when the IR must be valid.

## File and bitcode output

`module.write_ir_to_file(path)` prints the module IR and writes it through
`io::write_file_atomic`. `module.write_bitcode_to_memory_buffer()` returns an
owned `MemoryBuffer` produced by LLVM; `module.write_bitcode_to_file(path)`
copies that bitcode and writes it atomically. The path-based LLVM bitcode
writer is not used. File failures return `IoFailed` and preserve an existing
destination; empty paths return `InvalidArgument` and interior NUL bytes return
`NulInString`. None of these methods verify the module implicitly.

See [io.md](io.md) for `MemoryBuffer`, atomic write rules, and the complete
output surface.

## Parsing, cloning, linking, and inline assembly

`Module::parse_ir(context, ir)`, `Module::parse_ir_file(context, path)`, and
`Module::parse_ir_buffer(context, buffer)` parse textual LLVM IR.
`Module::parse_bitcode(context, bytes)`, `Module::parse_bitcode_file(context,
path)`, and `Module::parse_bitcode_buffer(context, buffer)` parse LLVM bitcode.
Parsed modules borrow the supplied context. Memory buffers are borrowed for the
parse call only and are never consumed; arbitrary bitcode bytes, including
empty input and embedded zero bytes, are accepted. IR text and inline assembly
reject interior NUL bytes with `NulInString`; invalid IR or bitcode returns
`InvalidArgument` with the copied parse diagnostic; file failures return
`IoFailed`. Parsing captures LLVM diagnostics in a private scoped sink and
leaves the caller's diagnostic handler, payload, enabled flag, and buffered
diagnostics unchanged. The parsed module identifier starts as the memory buffer
name (`sllvm-parse-ir`, `sllvm-parse-bitcode`, the file path, or the supplied
buffer name); `source_filename` is preserved when present.

`module.clone()` returns an independent module in the same context with fresh
epoch state and handles. `module.link_from(source)` consumes `source` by value
because LLVM destroys it on every outcome. A foreign-context source returns
`WrongOwner` with `source module belongs to a different LLVM context` and
leaves the destination unchanged. A link error returns `LinkFailed` with the
captured diagnostic. Linking bumps all destination global, block, and
instruction epochs before returning, on success and failure; the destination is
not transactional after a failed link, so reload handles and verify it. Link
diagnostics use the same private scoped capture and leave caller diagnostics
unchanged.

Block-address constants imported by parsing, cloning, or linking remain visible
to `Function::delete_basic_block`, which rejects deleting their target block even
when the constants appear in metadata or debug records.

`module.inline_asm()` returns an owned `String`; `module.set_inline_asm(text)`
replaces the module inline assembly (empty text clears it); and
`module.append_inline_asm(text)` appends non-empty text (empty text is a
no-op). All reject interior NUL bytes with `NulInString`. LLVM may normalize
non-empty text with newlines, and printed IR emits `module asm` lines.

```seal
let parsed = Module::parse_ir(&context, ir.as_str())?;
let mut clone = parsed.clone()?;
clone.set_inline_asm("nop")?;
destination.link_from(clone)?;
```

## Lifecycle and safety

`Module` owns the LLVM module handle and disposes it exactly once in `Drop`.
The public wrapper holds the context reference and the private raw handle; no
FFI type appears in a public field, signature, or alias.

A module cannot outlive its context: the context reference in `Module<'ctx>`
makes dropping the context while a module is live a compile error. After a
module is dropped, the context is usable again, including mutable operations
such as `set_discard_value_names`. Repeated create/drop loops do not leak or
double free.
