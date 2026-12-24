# Constants, constant expressions, inline assembly, block addresses, and metadata

This guide covers the constant API. Every constructor and query returns a
typed `Result` when it can fail, and no public signature exposes a raw pointer,
C handle, C scalar, or `unsafe`.

## Ownership model

- `ConstantValue<'ctx>` is a `Copy` borrowed handle to a context-owned LLVM
  constant. LLVM uniques and owns constants for the lifetime of the context.
  `ConstantValue::to_value(module)` wraps it as a module-bound `Value`; a
  module from another context returns `ErrorKind::WrongOwner` with `constant
  belongs to a different LLVM context`.
- `InlineAsmValue<'ctx>` is a `Copy` borrowed handle to a context-owned inline
  assembly value.
- `BlockAddressValue<'m, 'ctx>` is a `Copy` borrowed handle tied to the module
  that owns the function and basic block. It is separate from `ConstantValue`
  because a block address cannot outlive its module.
- `Metadata<'ctx>` and `MetadataValue<'ctx>` are `Copy` borrowed handles to
  context-owned metadata and metadata-as-value entities.
- Dropping or mutably borrowing the owning context or module while one of these
  handles is live is a compile error.

## Constructors on `Context`

| Category | Methods |
|----------|---------|
| Null and special | `const_null`, `const_undef`, `const_poison`, `const_all_ones`, `const_pointer_null` |
| Integers | `const_int`, `const_int_words`, `const_int_of_string` |
| Bytes | `const_byte`, `const_byte_words`, `const_byte_of_string` |
| Floating point | `const_real`, `const_real_from_bits`, `const_real_of_string` |
| Strings and data | `const_string`, `const_data_array` |
| Aggregates | `const_struct`, `const_named_struct`, `const_array`, `const_vector`, `const_pointer_auth` |
| Size and alignment | `const_align_of`, `const_size_of` |
| Inline assembly | `inline_asm` |
| Metadata | `md_string`, `md_node`, `metadata_as_value` |

`Function::block_address(block)` creates a `BlockAddressValue`.

### Validation rules

- Null, undef, and poison constants require a sized type in the same context.
- `const_all_ones` accepts only integer and byte types.
- `const_pointer_null` accepts only pointer types.
- Integer constructors require an integer type; byte constructors require a
  byte type. They reject other types, including the other integer-like type.
- Integer and byte string constructors require a radix from 2 through 36 and a
  literal with an optional sign and valid digits. Invalid text returns
  `InvalidArgument` with `invalid integer literal`.
- Real string constructors accept decimal and hexadecimal float syntax,
  `inf` with an optional sign, and lowercase `nan` or `snan` with an optional
  minus sign. Other text returns `InvalidArgument` with
  `invalid floating-point literal`. Unsupported spellings that LLVM would
  silently parse as zero are rejected.
- `const_real_from_bits` accepts one 64-bit word for half, bfloat, float, and
  double, and two words for x86_fp80, fp128, and ppc_fp128.
- `const_data_array` accepts only i8, i16, i32, i64, half, bfloat, float, and
  double as element types and requires a byte length that is a multiple of the
  element byte size.
- `const_named_struct` requires a non-opaque struct type, the exact field
  count, and a matching constant type for every field.
- `const_array` requires a sized element type and matching element types.
- `const_vector` requires at least one element, one common valid vector
  element type, and at most `u32::MAX` elements.
- `const_pointer_auth` requires a pointer constant, an i32 integer key, an i64
  integer discriminator, and a pointer address discriminator.
- `inline_asm` requires a function type in the context, an `Att` or `Intel`
  dialect, and strings without interior NUL bytes.
- `md_node` rejects metadata from another context with `WrongOwner` and
  `metadata belongs to a different LLVM context`.
- `block_address` rejects a basic block that belongs to another function with
  `InvalidArgument` and `basic block does not belong to function`.

## Constant expressions on `ConstantValue`

- Integer arithmetic: `neg`, `nsw_neg`, `not`, `add`, `nsw_add`, `nuw_add`,
  `sub`, `nsw_sub`, `nuw_sub`, `xor`. Operands must be integer or
  integer-vector constants of one matching type. Byte and floating-point
  operands are rejected.
- Casts: `trunc`, `ptr_to_int`, `int_to_ptr`, `bit_cast`, `addr_space_cast`,
  `trunc_or_bit_cast`, `pointer_cast`. The wrappers validate integer widths,
  vector shapes, scalar bit widths, aggregate rejection, pointer address
  spaces, and pointer cast destinations before LLVM is called.
- GEP: `gep`, `in_bounds_gep`, `gep_with_flags`. The full index walk is
  checked: the base must be a pointer or vector of pointers, array and vector
  indices must be integer constants, struct indices must be in-range i32
  `ConstantInt` values, non-aggregate traversal is rejected, vector index
  shapes must agree, and flags must be valid `GEPNoWrapFlags` bits.
- Vectors: `extract_element`, `insert_element`, `shuffle_vector`. Vector
  operands must be vectors, indices must be integer scalar constants, inserted
  elements must match the vector element type, and the shuffle mask must be an
  i32 vector with the same scalability as the operands.
- `GEPNoWrapFlags` provides `none`, `in_bounds`, `nusw`, `nuw`, `from_bits`,
  `bits`, `contains`, `union`, and `is_empty`. Unknown bits are rejected.

## Queries and printing

`ConstantValue` exposes `kind`, `value_type`, `is_same`, `is_null`, `is_undef`,
`is_poison`, `int_zext`, `int_sext`, `byte_zext`, `byte_sext`, `real_value`,
`string_bytes`, `raw_data_bytes`, `aggregate_element`, `const_expr_opcode`,
and `print_to_string`.

- `ValueKind` mirrors `LLVMValueKind` and preserves unknown codes as
  `Unknown(u32)`.
- `Opcode` mirrors `LLVMOpcode` and preserves unknown codes as
  `Unknown(u32)`.
- `is_undef` and `is_poison` distinguish their exact value kinds. LLVM's
  `LLVMIsUndef` reports true for poison as well; this API reports true only for
  undef.
- `real_value` returns `RealConstant { value, loses_info }`.
- `string_bytes` returns owned bytes for a concrete i8 array: constant data arrays, constant arrays of i8 elements, and zeroinitializer i8 arrays. Embedded NULs are preserved. Undef, poison, and non-i8 constants return `Option::None`.
- `raw_data_bytes` returns the host-endian bytes of data-array and data-vector
  constants; other constant kinds return `InvalidArgument`.
- `aggregate_element` returns `Option::None` when LLVM cannot determine the
  element, and rejects indices beyond `u32::MAX`.
- Empty strings and arrays can be represented as `AggregateZero`; an empty
  string reports zero string bytes, and a non-empty zeroinitializer i8 array
  reports one zero byte per element. LLVM's `LLVMIsConstantString` tests only
  the array type, so the wrapper handles these kinds without calling
  `LLVMGetAsString` on a non-sequential constant.

## Inline assembly

`Context::inline_asm` returns an `InlineAsmValue` with queries `asm_string`,
`constraints`, `dialect`, `function_type`, `has_side_effects`,
`needs_aligned_stack`, `can_unwind`, and `print_to_string`.
`InlineAsmDialect` has `Att`, `Intel`, and `Unknown(u32)`.

## Block addresses

`Function::block_address(block)` returns a `BlockAddressValue` with queries
`kind`, `function`, `basic_block`, `value_type`, `print_to_string`, and
`is_same`.

## Metadata

`Metadata` exposes `context`, `as_value`, `is_same`, `kind`,
`string_bytes`, `string`, `node_operands`, `operand_count`, `operand`, and
`print_to_string`. `MetadataValue` exposes `context`, `kind`, `as_metadata`,
`string_bytes`, `string`, `node_operands`, `print_to_string`, and `is_same`.
Metadata strings preserve embedded NULs; node operands from `MetadataValue` are
returned as owned `MetadataValue` handles, while `Metadata::node_operands`
returns metadata handles. `MetadataKind` mirrors all LLVM 23.1 metadata kinds
with `Unknown(u32)` preservation. `Context` adds `md_tuple` and
`metadata_kind_id`.

Named metadata, module flags, metadata attachments, and their validation rules
are documented in [metadata.md](metadata.md).

## Example

```seal
use sllvm::Context;
use sllvm::Error;

func constants_example(context: *Context) -> Result<(), Error> {
  let i32_type = context.int32_type()?;
  let one = context.const_int(i32_type, 1u64, false)?;
  let two = context.const_int(i32_type, 2u64, false)?;
  let sum = one.add(two)?;
  let text = sum.print_to_string()?;
  assert(text.as_str() == "i32 3");
  let pointer = context.pointer_type()?;
  let null_pointer = context.const_pointer_null(pointer)?;
  let array_type = context.array_type(i32_type, 4u64)?;
  let zero = context.const_int(context.int64_type()?, 0u64, false)?;
  let gep = null_pointer.gep(array_type, &[zero, one][..])?;
  assert(gep.print_to_string()?.contains("getelementptr"));
  Result::Ok(())
}
```
