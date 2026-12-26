# Metadata, named metadata, module flags, and attachments

sllvm exposes LLVM metadata through context-owned borrowed handles. Every
fallible operation returns a typed `Result`, and no public signature exposes a
raw pointer, C handle, C scalar, or `unsafe`.

## Ownership and kinds

- `Metadata<'ctx>` is a `Copy` borrowed handle to context-owned metadata.
- `MetadataValue<'ctx>` is a `Copy` borrowed handle to a metadata-as-value
  value (`ValueKind::MetadataAsValue`).
- `NamedMetadata<'m, 'ctx>` is a `Copy` borrowed handle tied to the module that
  owns the named metadata node.
- `ModuleFlag<'ctx>` is returned by `Module::module_flags`; it owns its key
  string and keeps the context alive for its metadata value.
- `MetadataKind` mirrors all 38 `LLVMMetadataKind` codes in LLVM 23.1 and
  preserves unknown codes as `Unknown(u32)`. `code()` returns the numeric code;
  `name()` returns the stable name. `Unknown(n)` compares equal to another
  `Unknown(n)` with the same code.
- Dropping the owning context or module while a borrowed handle is live is a
  compile error.

| Code | Kind | Code | Kind |
|------|------|------|------|
| 0 | `MDString` | 19 | `DILexicalBlockFile` |
| 1 | `ConstantAsMetadata` | 20 | `DINamespace` |
| 2 | `LocalAsMetadata` | 21 | `DIModule` |
| 3 | `DistinctMDOperandPlaceholder` | 22 | `DITemplateTypeParameter` |
| 4 | `MDTuple` | 23 | `DITemplateValueParameter` |
| 5 | `DILocation` | 24 | `DIGlobalVariable` |
| 6 | `DIExpression` | 25 | `DILocalVariable` |
| 7 | `DIGlobalVariableExpression` | 26 | `DILabel` |
| 8 | `GenericDINode` | 27 | `DIObjCProperty` |
| 9 | `DISubrange` | 28 | `DIImportedEntity` |
| 10 | `DIEnumerator` | 29 | `DIMacro` |
| 11 | `DIBasicType` | 30 | `DIMacroFile` |
| 12 | `DIDerivedType` | 31 | `DICommonBlock` |
| 13 | `DICompositeType` | 32 | `DIStringType` |
| 14 | `DISubroutineType` | 33 | `DIGenericSubrange` |
| 15 | `DIFile` | 34 | `DIArgList` |
| 16 | `DICompileUnit` | 35 | `DIAssignID` |
| 17 | `DISubprogram` | 36 | `DISubrangeType` |
| 18 | `DILexicalBlock` | 37 | `DIFixedPointType` |

## Creating and querying metadata

`Context` constructors:

| Method | Behavior |
|--------|----------|
| `md_string(text)` | Creates an `MDString`; embedded NUL bytes are preserved. |
| `md_node(operands)` | Creates an `MDTuple` from metadata operands in the same context. |
| `md_tuple(operands)` | Named tuple form of `md_node`; empty slices create an empty tuple. |
| `metadata_as_value(metadata)` | Wraps metadata as a `MetadataValue` in the same context. |
| `metadata_kind_id(name)` | Registers or looks up an LLVM metadata kind id. |

`Metadata` queries:

- `kind()` returns the `MetadataKind`.
- `is_same(other)` reports identity.
- `string_bytes()` returns `Option<Vec<u8>>`; `string()` returns
  `Option<String>`. Embedded NUL bytes are preserved; invalid UTF-8 returns
  `InvalidUtf8`; a non-string returns `Option::None`.
- `node_operands()` returns `Option<Vec<Metadata<'ctx>>>`; a non-node returns
  `Option::None` and an empty node returns an empty vector.
- `operand_count()` returns `Option<usize>`.
- `operand(index)` returns the operand at `index`. A non-node returns
  `InvalidArgument` with `metadata is not a node`; an out-of-range index returns
  `InvalidArgument` with `metadata operand index N is out of bounds`.
- `print_to_string()` returns LLVM's textual metadata representation.
- `context()`, `as_value()`, and `is_same(other)` match the original metadata
  handle API.

`MetadataValue` exposes `context`, `kind`, `as_metadata`, `string_bytes`,
`string`, `node_operands`, `print_to_string`, and `is_same`.

Operands from another context return `WrongOwner` with
`metadata belongs to a different LLVM context`.

### Metadata kind names

Metadata kind names use the IR spelling without the leading `!` (`tbaa`,
`range`, `dbg`). `Context::metadata_kind_id` rejects invalid names before
calling LLVM:

- empty name: `InvalidArgument` with
  `metadata kind name must not be empty`;
- leading `!`: `InvalidArgument` with
  `metadata kind name must not start with '!'`;
- interior zero byte: `NulInString` with the byte position.

## Named metadata

Named metadata names also use the IR spelling without the leading `!`.

`Module` methods:

- `named_metadata(name)` returns `Result<Option<NamedMetadata>, Error>`.
- `named_metadata_or_insert(name)` returns the existing node or creates an
  empty one; duplicate insertion returns the same node.
- `named_metadata_first()` and `named_metadata_last()` return
  `Result<Option<NamedMetadata>, Error>`.
- `named_metadata_operands(name)` returns
  `Result<Option<Vec<Metadata>>, Error>`; a missing name returns `Option::None`.
- `add_named_metadata_operand(name, metadata)` appends an operand and creates
  the named node when it is missing.

`NamedMetadata` methods:

- `name()` returns the owned node name without `!`.
- `is_same(other)` reports identity.
- `operand_count()` and `operands()` return the current operands.
- `operand(index)` checks bounds; an out-of-range index returns
  `InvalidArgument` with
  `named metadata operand index N is out of bounds`.
- `append(metadata)` appends one operand.
- `next()` and `previous()` navigate in module order and return
  `Result<Option<NamedMetadata>, Error>`.

Validation:

- empty name: `InvalidArgument` with
  `named metadata name must not be empty`;
- leading `!`: `InvalidArgument` with
  `named metadata name must not start with '!'`;
- interior zero byte: `NulInString`;
- metadata from another context: `WrongOwner`;
- non-MDNode operand: `InvalidArgument` with
  `named metadata operand must be an MDNode`;
- stale `NamedMetadata` handles return `InvalidArgument` with
  `named metadata is no longer valid` from `name`, `operand_count`,
  `operands`, `operand`, `append`, `next`, and `previous` before LLVM is
  called. `is_same` compares the underlying handles without epoch validation.

LLVM 23.1 has no C API to delete a named metadata node or remove one operand.
The safe API therefore covers lookup, creation, appends, operand queries, and
iteration.

## Module flags

`ModuleFlagBehavior` mirrors `LLVMModuleFlagBehavior`:

| Code | Behavior |
|------|----------|
| 0 | `Error` |
| 1 | `Warning` |
| 2 | `Require` |
| 3 | `Override` |
| 4 | `Append` |
| 5 | `AppendUnique` |

Unknown codes are preserved as `Unknown(u32)`; setters reject them with
`InvalidArgument` and `module flag behavior code is not supported`.

`Module` methods:

- `add_module_flag(behavior, key, value)` adds an entry. `key` is a non-empty
  key without a leading `!` or interior NUL bytes; `value` must belong to the
  module context. `Append` and `AppendUnique` require an MDNode value. Adding
  a key that already exists appends another entry, matching LLVM.
- `module_flag(key)` returns `Result<Option<Metadata>, Error>`. When duplicate
  keys exist, the first matching entry is returned.
- `module_flags()` returns
  `Result<Vec<ModuleFlag>, Error>` in module order. Duplicate keys are
  preserved in the returned list.
- `ModuleFlag` exposes `behavior`, `key` (owned `String`), and
  `value() -> Result<Metadata<'ctx>, Error>`.

Validation:

- empty key: `InvalidArgument` with `module flag key must not be empty`;
- leading `!`: `InvalidArgument` with
  `module flag key must not start with '!'`;
- interior zero byte: `NulInString`;
- foreign metadata context: `WrongOwner`;
- unknown behavior: `InvalidArgument` with
  `module flag behavior code is not supported`;
- `Append` or `AppendUnique` with a non-node value: `InvalidArgument` with
  `append module flag value must be an MDNode`.

## Metadata attachments

Instructions, functions, and global variables support metadata attachments.
`Value`, `InstructionValue`, `Function`, and `GlobalVariable` expose:

- `metadata(kind)` returns `Result<Option<Metadata>, Error>`.
- `set_metadata(kind, metadata)` replaces the attachment for `kind`.
- `erase_metadata(kind)` removes the attachment; erasing an absent kind is a
  no-op.

Rules:

- `kind` uses the IR spelling without `!` and matches
  `Context::metadata_kind_id` validation.
- Attached metadata must belong to the same context (`WrongOwner` otherwise)
  and must be an MDNode (`InvalidArgument` with
  `metadata attachment value must be an MDNode` otherwise).
- Generic `Value` dispatches by value kind: instruction, function, and global
  variable values are supported. Other value kinds, including constants, return
  `InvalidArgument` with `value does not support metadata attachments`.
- Stale handles return `InvalidArgument` with `value is no longer valid` (or
  the global-handle stale message from the existing checks) before LLVM is
  called.
- Attachment replacement, erase, and query preserve the module's context
  ownership model and never expose raw handles.

## Example

```seal
use sllvm::Context;
use sllvm::Module;
use sllvm::ModuleFlagBehavior;

func metadata_example(context: *Context, module: *mut Module) -> Result<(), Error> {
  let text = context.md_string("unit")?;
  let pair = context.md_tuple(&[text, context.md_string("debug")?][..])?;
  assert_eq!(pair.kind().name(), "MDTuple");

  module.add_named_metadata_operand("sllvm.notes", pair)?;
  let notes = module.named_metadata("sllvm.notes")?.unwrap();
  assert_eq!(notes.operand_count()?, 1usize);

  let flag_value = context.md_string("1")?;
  module.add_module_flag(ModuleFlagBehavior::Override, "sllvm.version", flag_value)?;
  assert(module.module_flag("sllvm.version")?.unwrap().is_same(flag_value));
  Result::Ok(())
}
```
