# DIBuilder, debug scopes, variables, and debug locations

sllvm exposes LLVM debug information through `DIBuilder` and context-owned
borrowed debug handles. Every fallible operation returns a typed `Result`, and
no public signature exposes a raw pointer, C handle, C scalar, or `unsafe`.

## Ownership and lifecycle

`DIBuilder<'m, 'ctx>` owns one LLVM debug builder and borrows the module it
edits. Debug handles (`DIFile`, `DICompileUnit`, `DISubprogram`, and the other
types below) borrow the context, are `Copy` and `Clone`, and remain valid while
the owning context and module are alive.

- `DIBuilder::new(&module)` uses `LLVMCreateDIBuilder`, which allows unresolved
  debug references until finalization. This is the default for cyclic and
  forward-referenced debug metadata.
- `DIBuilder::new_disallow_unresolved(&module)` uses
  `LLVMCreateDIBuilderDisallowUnresolved` for callers that reject unresolved
  references at finalization.
- `finalize()` finalizes all deferred metadata and is idempotent: a second call
  returns `Ok(())`.
- `Drop` finalizes the builder when it was not finalized explicitly, then
  disposes the LLVM builder exactly once.
- Mutating methods after `finalize()` return `ErrorKind::InvalidArgument` with
  `debug builder is already finalized`.
- `finalize_subprogram(subprogram)` finalizes one subprogram and is idempotent.
  Creating variables, labels, lexical blocks, or locations under that
  subprogram afterward returns `ErrorKind::InvalidArgument` with
  `subprogram is already finalized`. A builder finalized before the subprogram
  returns the builder error first.
- A builder accepts at most one module. Passing a handle from another module
  returns `ErrorKind::WrongOwner` with
  `debug metadata belongs to a different LLVM module`; passing metadata from
  another context returns `ErrorKind::WrongOwner` with
  `debug metadata belongs to a different LLVM context`.
- `file()` and `file_with_checksum()` work before any compile unit exists.
  Every other constructor requires a compile unit in the module and returns
  `ErrorKind::InvalidArgument` with `debug builder requires a compile unit`
  otherwise.

Interior NUL bytes in any string argument return `ErrorKind::NulInString`.
Invalid handles and scope chains return typed `InvalidArgument` errors before
LLVM is called.

## Enumerations

- `DWARFSourceLanguage` mirrors `LLVMDWARFSourceLanguage` (for example `C89`,
  `C`, `C99`, `CPlusPlus`, `Rust`, `Swift`, and `Zig`), preserves unknown codes
  as `Unknown(u32)`, and provides `code()` and `name()`. Compile-unit
  construction rejects `Unknown` with
  `DWARF source language code is not supported`.
- `DWARFEmissionKind` has `None`, `Full`, `LineTablesOnly`, and
  `Unknown(u32)`; compile-unit construction rejects `Unknown` with
  `DWARF emission kind code is not supported`.
- `ChecksumKind` has `MD5`, `SHA1`, `SHA256`, and `Unknown(u32)`. File
  construction requires exactly 32, 40, or 64 hexadecimal digits; a wrong
  length returns `InvalidArgument` with
  `checksum must contain N hexadecimal digits`, a non-hexadecimal character
  returns `InvalidArgument` with `checksum must contain hexadecimal digits`,
  and unknown kinds return `checksum kind code is not supported`.
- `TypeEncoding` mirrors the DWARF `DW_ATE_*` encodings (`Void`, `Address`,
  `Boolean`, `ComplexFloat`, `Float`, `Signed`, `Unsigned`, `ASCII`, and so
  on) with `Unknown(u32)`. Unknown codes are rejected by `basic_type()` with
  `type encoding code is not supported`.
- `DebugFlag` mirrors LLVM `DIFlag*` bits and provides `code()`, `name()`, and
  `ir_name()`. `DebugFlags` is a validated bit set with `none()`,
  `from_bits(bits)`, `bits()`, `is_empty()`, `with(flag)`, `without(flag)`, and
  `contains(flag)`. `from_bits` and constructor arguments reject unsupported
  bits with `InvalidArgument` and `debug flags contain unsupported bits`.
  `SingleInheritance` and `VirtualInheritance` share the inheritance field;
  `with` replaces the field value.

## Constructors

`DIBuilder` constructors:

| Method | Result and rules |
|--------|------------------|
| `file(filename, directory)` | Creates `DIFile`. `filename` must not be empty (`file name must not be empty`); `directory` may be empty. |
| `file_with_checksum(filename, directory, kind, checksum, source)` | Creates `DIFile` with checksum and embedded source. Validates the filename, known checksum kind, exact hexadecimal length, and hexadecimal characters. |
| `compile_unit(language, file, producer, is_optimized, flags, runtime_version, split_name, emission_kind, dwo_id, split_debug_inlining, debug_info_for_profiling, sys_root, sdk)` | Creates `DICompileUnit`. `file` must be a compatible `DIFile`. |
| `module(scope, name, config_macros, include_path, api_notes_file)` | Creates `DIModule`; `scope` must be a debug scope. |
| `namespace(scope, name, export_symbols)` | Creates `DINamespace`; `scope` must be a debug scope. |
| `subprogram(scope, name, linkage_name, file, line, function_type, is_local_to_unit, is_definition, scope_line, flags, is_optimized)` | Creates `DISubprogram`; `file` must be a `DIFile`, `function_type` a `DISubroutineType`. |
| `lexical_block(scope, file, line, column)` | Creates `DILexicalBlock`; `scope` must be a local debug scope (`DISubprogram`, `DILexicalBlock`, or `DILexicalBlockFile`). |
| `lexical_block_file(scope, file, discriminator)` | Creates `DILexicalBlockFile` with the same local-scope rule. |
| `imported_module_from_namespace(scope, namespace, file, line)` | Creates `DIImportedEntity` from a `DINamespace`. |
| `imported_module_from_module(scope, module, file, line, elements)` | Creates `DIImportedEntity` from a `DIModule` with imported entities. |
| `imported_module_from_alias(scope, imported_entity, file, line, elements)` | Creates `DIImportedEntity` aliasing another imported entity. |
| `imported_declaration(scope, declaration, file, line, name, elements)` | Creates a declaration `DIImportedEntity`; `declaration` must be a function, type, or global variable metadata handle. |
| `debug_location(line, column, scope, inlined_at)` | Creates `DILocation`; `scope` must be a local debug scope and `inlined_at` an optional `DILocation`. |
| `expression(operations)` | Creates `DIExpression` from numeric DWARF operations; an empty slice creates an empty expression. |
| `constant_value_expression(value)` | Creates a constant-value `DIExpression`. |
| `basic_type(name, size_in_bits, encoding, flags)` | Creates `DIBasicType` with validated `TypeEncoding` and `DebugFlags`. |
| `subroutine_type(file, return_type, parameter_types, flags)` | Creates `DISubroutineType`. The optional return type is a `DIType`; each parameter is a debug type. |
| `global_variable_expression(scope, name, linkage_name, file, line, ty, local_to_unit, expression, declaration, align_in_bits)` | Creates `DIGlobalVariableExpression`; the optional declaration is a `DIGlobalVariable`. |
| `auto_variable(scope, name, file, line, ty, always_preserve, flags, align_in_bits)` | Creates an automatic `DILocalVariable` in a local scope. |
| `parameter_variable(scope, name, arg_no, file, line, ty, always_preserve, flags)` | Creates a parameter `DILocalVariable`. `arg_no` must be at least 1 (`parameter argument number must be at least 1`). |
| `label(scope, name, file, line, always_preserve)` | Creates a `DILabel` in a local scope. |

A scope argument must be a metadata kind accepted as a debug scope; a non-scope
returns `InvalidArgument` with `metadata is not a debug scope`. Constructors
that require a local scope return `InvalidArgument` with
`scope metadata must be a local debug scope`. Wrong-handle-kind errors use
`metadata is not a <KindName>`.

## Debug handles and queries

All debug handles expose `context()`, `is_same(other)`, and either
`as_metadata()` (context-bound handles) or `as_scope()` (scope handles).
`from_metadata(metadata)` wraps existing metadata after validating the exact
kind. `print_to_string()` returns LLVM's metadata text.

| Handle | Queries |
|--------|---------|
| `DIScope` | `file()` (optional `DIFile`), `as_metadata()`, `print_to_string()`. |
| `DIFile` | `directory()`, `filename()`, `source()`, `as_scope()`. |
| `DICompileUnit` | `file()`, `language()`, `producer()`, `is_optimized()`, `flags()`, `runtime_version()`, `split_name()`, `emission_kind()`, `dwo_id()`, `split_debug_inlining()`, `debug_info_for_profiling()`, `sys_root()`, `sdk()`, `as_scope()`. |
| `DISubprogram` | `name()`, `linkage_name()`, `scope()`, `file()`, `line()`, `scope_line()`, `function_type()`, `unit()`, `flags()`, `is_local_to_unit()`, `is_definition()`, `is_optimized()`, `as_scope()`. |
| `DILexicalBlock` | `scope()`, `file()`, `line()`, `column()`, `as_scope()`. |
| `DILexicalBlockFile` | `scope()`, `file()`, `discriminator()`, `as_scope()`. |
| `DINamespace` | `name()`, `scope()`, `export_symbols()`, `as_scope()`. |
| `DIModule` | `name()`, `scope()`, `config_macros()`, `include_path()`, `api_notes_file()`, `as_scope()`. |
| `DIImportedEntity` | `scope()`, `entity()`, `file()`, `line()`, `name()` (optional for module imports), `tag_name()`. |
| `DIType` | `kind()`, `name()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `as_basic_type()`, `as_subroutine_type()`, `as_scope()`. |
| `DIBasicType` | `name()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `encoding()`, `as_type()`, `as_scope()`. |
| `DISubroutineType` | `flags()`, `as_type()`, `as_scope()`. |
| `DIExpression` | `elements()`, `is_empty()`, `print_to_string()`. |
| `DIGlobalVariable` | `name()`, `linkage_name()`, `scope()`, `file()`, `ty()`, `line()`, `is_local_to_unit()`, `is_definition()`, `align_in_bits()`, `flags()`. |
| `DIGlobalVariableExpression` | `variable()`, `expression()`, `print_to_string()`. |
| `DILocalVariable` | `name()`, `scope()`, `file()`, `line()`, `ty()`, `arg_index()`, `flags()`, `align_in_bits()`, `print_to_string()`. |
| `DILabel` | `name()`, `scope()`, `file()`, `line()`, `print_to_string()`. |
| `DILocation` | `line()`, `column()`, `scope()`, `inlined_at()`, `print_to_string()`. |

Queries that read structured fields parse LLVM's printed metadata text. A
malformed or unsupported text field returns a typed `InvalidArgument` error;
for example, `debug metadata is missing field <name>`, `debug metadata text is
malformed`, or `debug metadata number field is malformed`. A field that LLVM
reports as absent returns `Option::None` where the signature says so.

## Records, locations, and subprogram attachment

Record insertion methods require a compile unit, metadata from the same module,
and current module-owned values, instructions, or basic blocks:

- `insert_declare_before(storage, variable, expression, location, before)`
  inserts a `#dbg_declare` record before an instruction.
- `insert_declare_at_end(storage, variable, expression, location, block)`
  inserts a `#dbg_declare` record at the end of a block. When the block has a
  terminator, the record is inserted before that terminator.
- `insert_dbg_value_before(value, variable, expression, location, before)` and
  `insert_dbg_value_at_end(value, variable, expression, location, block)`
  insert `#dbg_value` records with the same rules.
- `insert_label_before(label, location, before)` and
  `insert_label_at_end(label, location, block)` insert label records.

Stale instructions or blocks and foreign modules return typed errors before
LLVM is called; null insertion references are rejected.

Debug locations attach to instructions and instruction builders:

- `Builder::set_debug_location(location)` sets the current location;
  `Builder::clear_debug_location()` clears it; and
  `Builder::current_debug_location()` returns `Result<Option<DILocation>, Error>`.
- `InstructionValue::debug_location()` returns
  `Result<Option<DILocation>, Error>`; `set_debug_location(location)` and
  `clear_debug_location()` replace or remove it. Stale instructions return
  `InvalidArgument` with `instruction is no longer valid`; foreign modules and
  contexts return `WrongOwner`.
- `Function::subprogram()` returns `Result<Option<DISubprogram>, Error>` and
  `Function::set_subprogram(subprogram)` attaches one. Both validate the
  module and context before calling LLVM.

Line and column values map directly to LLVM `DILocation` line and column
numbers. Nested locations use `inlined_at`; an absent inlined-at location is
returned as `Option::None`.

## Example

```seal
use sllvm::ChecksumKind;
use sllvm::DIBuilder;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Module;

func debug_example(module: *Module) -> Result<(), Error> {
  let mut di = DIBuilder::new(module)?;
  let file = di.file_with_checksum(
    "main.c",
    "/src",
    ChecksumKind::MD5,
    "d41d8cd98f00b204e9800998ecf8427e",
    "int main(void) { return 0; }",
  )?;
  let unit = di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "-g -O0",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    false,
    false,
    "",
    "",
  )?;
  assert_eq!(unit.language()?.name(), "C");
  assert_eq!(file.filename()?, "main.c");
  di.finalize()?;
  Ok(())
}
```

Module verification with line tables, variables, and attached subprograms
passes, and the printed module IR contains the expected `!DICompileUnit`,
`!DISubprogram`, `!DILocalVariable`, `!DIExpression`, and `!DILocation`
metadata nodes.
