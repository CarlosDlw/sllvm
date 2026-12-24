# DIBuilder, debug scopes, types, variables, and debug locations

sllvm exposes LLVM debug information through `DIBuilder` and context-owned
borrowed debug handles. Every fallible operation returns a typed `Result`, and
no public signature exposes a raw pointer, C handle, C scalar, or `unsafe`.
The complete metadata surface is available in 4c; native object emission of
DWARF debug sections is validated in Phase 6 after the target-machine API
exists.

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

### Debug type constructors

Type constructors require an active builder and a compile unit in the module
(`debug builder requires a compile unit`) and validate every metadata argument
for kind, context, module ownership, and parent compatibility before calling
LLVM. `basic_type` and `subroutine_type` keep their 4b behavior.

| Method | Result and rules |
|--------|------------------|
| `unspecified_type(name)` | Creates an unspecified `DIBasicType`. |
| `pointer_type(pointee, size_in_bits, align_in_bits, address_space, name)` | Creates a pointer `DIDerivedType`; `pointee` must be a debug type. |
| `qualified_type(tag, ty)` / `const_type(ty)` / `volatile_type(ty)` / `restrict_type(ty)` / `atomic_type(ty)` | Creates qualified `DIDerivedType`; `qualified_type` accepts only `DW_TAG_const_type`, `DW_TAG_volatile_type`, `DW_TAG_restrict_type`, or `DW_TAG_atomic_type` (`qualified type tag is not supported`). |
| `reference_type(ty)` / `rvalue_reference_type(ty)` | Creates reference `DIDerivedType`. |
| `typedef_type(name, file, line, scope, ty, align_in_bits)` | Creates a typedef `DIDerivedType`; `file` must be `DIFile` and `scope` a debug scope. |
| `member_type(scope, name, file, line, size_in_bits, align_in_bits, offset_in_bits, flags, ty)` | Creates a member `DIDerivedType`; `scope` must be a class, structure, or union (`member scope must be a class, structure, or union type`). |
| `bit_field_member_type(scope, name, file, line, size_in_bits, offset_in_bits, storage_offset_in_bits, flags, ty)` | Creates a bit-field member with the same composite-scope rule. |
| `member_pointer_type(pointee, class_type, size_in_bits, align_in_bits, flags)` | Creates a member-pointer `DIDerivedType`; `class_type` must be a class, structure, or union (`member pointer class must be a class, structure, or union type`). |
| `inheritance(ty, base_ty, base_offset, vptr_offset, flags)` | Creates an inheritance `DIDerivedType`; `ty` must be a class or structure (`inheritance types must be class or structure types`). |
| `struct_type(scope, name, file, line, size_in_bits, align_in_bits, flags, derived_from, members, runtime_lang, vtable_holder, unique_id)` | Creates a structure `DICompositeType`; every member must be a member of a structure and have `scope` equal to the structure or a replaceable composite type (`member type belongs to a different composite kind` on a tag mismatch). |
| `class_type(scope, name, file, line, size_in_bits, align_in_bits, offset_in_bits, flags, derived_from, members, vtable_holder, template_params, unique_id)` | Creates a class `DICompositeType`; members and optional `derived_from`/`vtable_holder` must match class/structure kinds (`derived type must be a class or structure type`). |
| `union_type(scope, name, file, line, size_in_bits, align_in_bits, flags, members, runtime_lang, unique_id)` | Creates a union `DICompositeType`; every member must have union scope. |
| `array_type(size_in_bits, align_in_bits, element_type, dimensions)` / `vector_type(...)` | Creates an array or vector `DICompositeType` from `DIType` and `DISubrange` dimensions; a vector carries the `Vector` debug flag. |
| `enumeration_type(scope, name, file, line, size_in_bits, align_in_bits, elements, class_type)` | Creates an enumeration `DICompositeType` from `DIEnumerator` elements; optional `class_type` must be a debug type. |
| `subrange_type(scope, name, line, file, size_in_bits, align_in_bits, flags, base_type, lower_bound, upper_bound, stride, bias)` | Creates `DISubrangeType`; optional bounds are metadata handles and are validated when present. |
| `enumerator(name, value, is_unsigned)` / `enumerator_words(name, size_in_bits, words, is_unsigned)` | Creates `DIEnumerator` for a signed/unsigned 64-bit value or a word-sized unsigned value. |
| `subrange(lower_bound, count)` | Creates numeric `DISubrange`. |
| `forward_decl(tag, name, scope, file, line, runtime_lang, size_in_bits, align_in_bits, unique_id)` | Creates a forward-declaration `DICompositeType` for a class, structure, union, or enumeration tag. |
| `replaceable_composite_type(tag, name, scope, file, line, runtime_lang, size_in_bits, align_in_bits, flags, unique_id)` | Creates a replaceable temporary `DICompositeType` for cyclic or forward-referenced definitions. |
| `replace_composite_type(temporary, replacement)` | Replaces all uses of `temporary` with `replacement`; both must be composite types and must differ. After success LLVM consumes `temporary`, so later construction and queries use `replacement`. |
| `type_array(types)` | Creates a `DITypeArray`; every entry must be a debug type. |
| `string_type(name, size_in_bits, encoding)` | Creates a string-encoding `DIBasicType` (`ASCII`, `UTF`, or `UCS` encoding); LLVM 23.1 has no C API for `LLVMDIBuilderCreateStringType`, so the C++ ABI is not called. `DIStringType` remains available for wrapping and inspecting string-type metadata with `from_metadata` and its getters. |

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
| `DIType` | `kind()`, `tag()`, `name()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `file()`, `scope()`, `flags()`, `base_type()`, `as_basic_type()`, `as_subroutine_type()`, `as_derived_type()`, `as_composite_type()`, `as_string_type()`, `as_subrange_type()`, `as_scope()`. |
| `DIBasicType` | `tag()`, `name()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `file()`, `scope()`, `flags()`, `encoding()`, `as_type()`, `as_scope()`. |
| `DISubroutineType` | `tag()`, `file()`, `scope()`, `flags()`, `type_array()`, `return_type()`, `parameter_types()`, `as_type()`, `as_scope()`. |
| `DIDerivedType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `class_type()`, `is_bit_field()`, `storage_offset_in_bits()`, `as_type()`, `as_scope()`. |
| `DICompositeType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `element_type()`, `identifier()`, `runtime_lang()`, `member_count()`, `member_at(index)`, `members()`, `base_classes()`, `array_dimensions()`, `enum_values()`, `as_type()`, `as_scope()`. Out-of-range member indexes return `composite type member index N is out of bounds`. |
| `DITypeArray` | `len()`, `get(index)`, `as_metadata()`, `print_to_string()`. |
| `DIEnumerator` | `name()`, `value()`, `value_u64()`, `is_unsigned()`, `as_metadata()`, `print_to_string()`. |
| `DISubrange` | `count()`, `lower_bound()`, `upper_bound()`, `stride()`, `as_metadata()`, `print_to_string()`. |
| `DISubrangeType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `lower_bound()`, `upper_bound()`, `stride()`, `bias()`, `as_type()`, `as_scope()`. |
| `DIStringType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `encoding()`, `string_length()`, `string_length_expression()`, `string_location_expression()`, `as_type()`, `as_scope()`. |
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

## Debug type rules

- Every type handle is a context-owned borrowed view over `Metadata`; type
  views such as `as_type()` return a `DIType` over the same node without
  allocation. `from_metadata(metadata)` validates the exact metadata kind.
- Composite members must be `DIDerivedType` member kinds with the matching
  container tag: struct and union members must be member types, class members
  may also be inheritance/member-pointer forms, and a tag mismatch returns
  `member type belongs to a different composite kind`. Member scopes must be
  the containing composite or a replaceable composite replaced by it.
- Inheritance and derived links require class or structure types
  (`inheritance types must be class or structure types`, `derived type must be
  a class or structure type`); member pointers require a class, structure, or
  union class type.
- Replaceable composite types solve cycles: create the replaceable temporary,
  build members that reference it, build the real composite with those members,
  then call `replace_composite_type(temporary, replacement)`. The replacement
  updates all references in the module. The temporary is consumed by LLVM at
  that point and must not be used for later construction.
- `string_type` returns `DIBasicType` with a string encoding because LLVM 23.1
  exposes no C constructor for `DIStringType`; `DIStringType` getters and
  `from_metadata` cover inspection and already-built string metadata.
- Debug type constructors also validate the active builder state, compile unit
  presence, module/context ownership, and flags (`debug flags contain
  unsupported bits`, `DWARF source language`/tag errors) before LLVM calls.

## Module debug state

`Module` exposes typed debug-state helpers in addition to `verify()` and
`print_to_string()`:

- `debug_metadata_version()` returns the module's `Debug Info Version` flag or
  `0` when absent; `debug_metadata_version()` at module scope returns the
  loaded LLVM `LLVMDebugMetadataVersion()`. `DEBUG_METADATA_VERSION` is the
  LLVM 23.1 baseline (`3`).
- `debug_info_version()` / `set_debug_info_version(version)` read and set the
  `Debug Info Version` module flag with `Warning` behavior. The version must
  equal `debug_metadata_version()`; a mismatch returns `InvalidArgument` with
  `debug info version must match LLVM debug metadata version`. Setting the
  same value again is a no-op; a different existing value returns
  `module debug info version is already set`.
- `dwarf_version()` / `set_dwarf_version(version)` read and set the
  `Dwarf Version` module flag with `Override` behavior. Version zero returns
  `DWARF version must be greater than zero`; a different existing value returns
  `module DWARF version is already set`; setting the same value is a no-op.
- `strip_debug_info()` calls `LLVMStripModuleDebugInfo` and returns `true` when
  the module changed, `false` when it had no debug information. Stripping removes
  debug metadata and the `llvm.dbg.cu` named metadata.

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
use sllvm::Context;
use sllvm::DEBUG_METADATA_VERSION;
use sllvm::DIBuilder;
use sllvm::DIDerivedType;
use sllvm::DebugFlag;
use sllvm::DebugFlags;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Module;
use sllvm::TypeEncoding;

func debug_example(context: *Context) -> Result<(), Error> {
  let mut module = Module::new(context, "debug-example")?;
  module.set_debug_info_version(DEBUG_METADATA_VERSION)?;
  module.set_dwarf_version(5u32)?;
  let mut di = DIBuilder::new(&module)?;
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
  let namespace = di.namespace(unit.as_scope(), "app", false)?;
  let i32_type = di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  )?;
  let temporary = di.replaceable_composite_type(
    19u32,
    "Pair",
    namespace.as_scope(),
    file,
    1u32,
    0u32,
    64u64,
    32u32,
    DebugFlags::none().with(DebugFlag::FwdDecl),
    "app.pair",
  )?;
  let x = di.member_type(
    temporary.as_scope(),
    "x",
    file,
    2u32,
    32u64,
    32u32,
    0u64,
    DebugFlags::none(),
    i32_type.as_type(),
  )?;
  let members: [DIDerivedType; 1] = [x];
  let pair = di.struct_type(
    namespace.as_scope(),
    "Pair",
    file,
    1u32,
    64u64,
    32u32,
    DebugFlags::none(),
    Option::None,
    &members[..],
    0u32,
    Option::None,
    "app.pair",
  )?;
  di.replace_composite_type(temporary, pair)?;
  let no_ops: [u64; 0] = [];
  let expression = di.expression(&no_ops[..])?;
  let _global = di.global_variable_expression(
    namespace.as_scope(),
    "counter",
    "counter",
    file,
    10u32,
    i32_type.as_type(),
    true,
    expression,
    Option::None,
    32u32,
  )?;
  assert_eq!(pair.member_count()?, 1usize);
  assert_eq!(pair.tag()?, 19u32);
  assert_eq!(module.debug_info_version()?.unwrap(), DEBUG_METADATA_VERSION);
  assert_eq!(module.dwarf_version()?.unwrap(), 5u32);
  di.finalize()?;
  Ok(())
}
```

A minimal compile-unit example uses the same lifecycle:

```seal
use sllvm::DIBuilder;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Module;

func compile_unit_example(module: *Module) -> Result<(), Error> {
  let mut di = DIBuilder::new(module)?;
  let file = di.file("main.c", "/src")?;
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
metadata nodes. A complete end-to-end debug module also builds a struct with
member types, a debug global variable expression, a subprogram with parameter
and local variables, and a member access through `build_struct_gep`, then
verifies the module and checks the printed `!DICompositeType`,
`!DIDerivedType`, `!DIGlobalVariableExpression`, `!DISubprogram`,
`!DILocalVariable`, `!DILocation`, and `llvm.module.flags` nodes plus the
debug metadata version and DWARF version flags.

Native debug-section emission in an object file is handled by the Phase 6
target-machine API; slice 4c validates complete metadata, typed validation, and
module verification before that handoff.
