# Constantes, expressões constantes, assembly inline, endereços de bloco e metadados

Este guia cobre a API de constantes. Todo construtor e consulta retorna um
`Result` tipado quando pode falhar, e nenhuma assinatura pública expõe ponteiro
cru, handle C, escalar C ou `unsafe`.

## Modelo de posse

- `ConstantValue<'ctx>` é um handle emprestado `Copy` para uma constante LLVM
  com dono do contexto. O LLVM unifica e possui constantes durante a vida do
  contexto. `ConstantValue::to_value(module)` a envolve como um `Value` ligado
  ao módulo; um módulo de outro contexto retorna `ErrorKind::WrongOwner` com
  `constant belongs to a different LLVM context`.
- `InlineAsmValue<'ctx>` é um handle emprestado `Copy` para um valor de assembly
  inline com dono do contexto.
- `BlockAddressValue<'m, 'ctx>` é um handle emprestado `Copy` preso ao módulo
  que possui a função e o bloco básico. Ele fica separado de `ConstantValue`
  porque um endereço de bloco não pode sobreviver ao módulo.
- `Metadata<'ctx>` e `MetadataValue<'ctx>` são handles emprestados `Copy` para
  metadados e metadados-como-valor com dono do contexto.
- Soltar ou emprestar mutavelmente o contexto ou módulo dono enquanto um destes
  handles está vivo é erro de compilação.

## Construtores em `Context`

| Categoria | Métodos |
|-----------|---------|
| Nulo e especiais | `const_null`, `const_undef`, `const_poison`, `const_all_ones`, `const_pointer_null` |
| Inteiros | `const_int`, `const_int_words`, `const_int_of_string` |
| Bytes | `const_byte`, `const_byte_words`, `const_byte_of_string` |
| Ponto flutuante | `const_real`, `const_real_from_bits`, `const_real_of_string` |
| Strings e dados | `const_string`, `const_data_array` |
| Agregados | `const_struct`, `const_named_struct`, `const_array`, `const_vector`, `const_pointer_auth` |
| Tamanho e alinhamento | `const_align_of`, `const_size_of` |
| Assembly inline | `inline_asm` |
| Metadados | `md_string`, `md_node`, `metadata_as_value` |

`Function::block_address(block)` cria um `BlockAddressValue`.

### Regras de validação

- Constantes nulo, undef e poison exigem tipo sized no mesmo contexto.
- `const_all_ones` aceita apenas tipos inteiros e byte.
- `const_pointer_null` aceita apenas tipos ponteiro.
- Construtores de inteiro exigem tipo inteiro; construtores de byte exigem tipo
  byte. Outros tipos, incluindo o outro tipo inteiro-like, são rejeitados.
- Construtores de inteiro e byte a partir de string exigem radix de 2 a 36 e
  literal com sinal opcional e dígitos válidos. Texto inválido retorna
  `InvalidArgument` com `invalid integer literal`.
- Construtores de real a partir de string aceitam sintaxe decimal e hexadecimal,
  `inf` com sinal opcional, e `nan` ou `snan` minúsculos com sinal de menos
  opcional. Outro texto retorna `InvalidArgument` com
  `invalid floating-point literal`. Grafias que o LLVM interpretaria em
  silêncio como zero são rejeitadas.
- `const_real_from_bits` aceita uma palavra de 64 bits para half, bfloat,
  float e double, e duas palavras para x86_fp80, fp128 e ppc_fp128.
- `const_data_array` aceita apenas i8, i16, i32, i64, half, bfloat, float e
  double como tipo de elemento e exige comprimento em bytes múltiplo do
  tamanho do elemento.
- `const_named_struct` exige tipo struct não opaco, contagem exata de campos e
  tipo constante correspondente em cada campo.
- `const_array` exige tipo de elemento sized e tipos de elemento iguais.
- `const_vector` exige ao menos um elemento, um tipo de elemento vetorial
  válido comum e no máximo `u32::MAX` elementos.
- `const_pointer_auth` exige constante ponteiro, chave inteira i32,
  discriminador inteiro i64 e discriminador de endereço ponteiro.
- `inline_asm` exige tipo de função no contexto, dialeto `Att` ou `Intel` e
  strings sem byte NUL interno.
- `md_node` rejeita metadados de outro contexto com `WrongOwner` e
  `metadata belongs to a different LLVM context`.
- `block_address` rejeita bloco básico de outra função com `InvalidArgument` e
  `basic block does not belong to function`.

## Expressões constantes em `ConstantValue`

- Aritmética inteira: `neg`, `nsw_neg`, `not`, `add`, `nsw_add`, `nuw_add`,
  `sub`, `nsw_sub`, `nuw_sub`, `xor`. Operandos devem ser constantes inteiras
  ou vetores de inteiros de um único tipo correspondente. Byte e ponto
  flutuante são rejeitados.
- Conversões: `trunc`, `ptr_to_int`, `int_to_ptr`, `bit_cast`,
  `addr_space_cast`, `trunc_or_bit_cast`, `pointer_cast`. Os wrappers validam
  larguras inteiras, formas vetoriais, larguras em bits escalares, rejeição de
  agregados, espaços de endereço de ponteiro e destinos de conversão de ponteiro
  antes de chamar o LLVM.
- GEP: `gep`, `in_bounds_gep`, `gep_with_flags`. A travessia completa dos
  índices é verificada: a base deve ser ponteiro ou vetor de ponteiros, índices
  de array e vetor devem ser constantes inteiras, índices de struct devem ser
  `ConstantInt` i32 dentro da faixa, travessia de não agregado é rejeitada,
  formas de índices vetoriais devem concordar e as flags devem ser bits válidos
  de `GEPNoWrapFlags`.
- Vetores: `extract_element`, `insert_element`, `shuffle_vector`. Operandos
  vetoriais devem ser vetores, índices devem ser constantes inteiras escalares,
  elementos inseridos devem corresponder ao tipo de elemento do vetor e a
  máscara de shuffle deve ser vetor de i32 com a mesma escalabilidade dos
  operandos.
- `GEPNoWrapFlags` oferece `none`, `in_bounds`, `nusw`, `nuw`, `from_bits`,
  `bits`, `contains`, `union` e `is_empty`. Bits desconhecidos são rejeitados.

## Consultas e impressão

`ConstantValue` expõe `kind`, `value_type`, `is_same`, `is_null`, `is_undef`,
`is_poison`, `int_zext`, `int_sext`, `byte_zext`, `byte_sext`, `real_value`,
`string_bytes`, `raw_data_bytes`, `aggregate_element`, `const_expr_opcode` e
`print_to_string`.

- `ValueKind` espelha `LLVMValueKind` e preserva códigos desconhecidos como
  `Unknown(u32)`.
- `Opcode` espelha `LLVMOpcode` e preserva códigos desconhecidos como
  `Unknown(u32)`.
- `is_undef` e `is_poison` distinguem seus tipos exatos. O `LLVMIsUndef` do
  LLVM retorna verdadeiro também para poison; esta API retorna verdadeiro apenas
  para undef.
- `real_value` retorna `RealConstant { value, loses_info }`.
- `string_bytes` retorna bytes com dono para um array i8 concreto: constant data arrays, constant arrays de elementos i8 e arrays i8 zeroinitializer. NULs embutidos são preservados. Undef, poison e constantes que não são arrays i8 retornam `Option::None`.
- `raw_data_bytes` retorna os bytes host-endian de constantes data array e data
  vector; outros tipos retornam `InvalidArgument`.
- `aggregate_element` retorna `Option::None` quando o LLVM não consegue
  determinar o elemento e rejeita índices acima de `u32::MAX`.
- Strings e arrays vazios podem ser representados como `AggregateZero`; uma
  string vazia reporta zero bytes de string e um array i8 zeroinitializer não
  vazio reporta um byte zero por elemento. O `LLVMIsConstantString` do LLVM
  testa apenas o tipo do array, então o wrapper trata esses tipos sem chamar
  `LLVMGetAsString` em uma constante não sequencial.

## Assembly inline

`Context::inline_asm` retorna um `InlineAsmValue` com consultas `asm_string`,
`constraints`, `dialect`, `function_type`, `has_side_effects`,
`needs_aligned_stack`, `can_unwind` e `print_to_string`.
`InlineAsmDialect` tem `Att`, `Intel` e `Unknown(u32)`.

## Endereços de bloco

`Function::block_address(block)` retorna um `BlockAddressValue` com consultas
`kind`, `function`, `basic_block`, `value_type`, `print_to_string` e `is_same`.

## Metadados

`Metadata` expõe `context`, `as_value`, `is_same`, `kind`, `string_bytes`,
`string`, `node_operands`, `operand_count`, `operand` e `print_to_string`.
`MetadataValue` expõe `context`, `kind`, `as_metadata`, `string_bytes`,
`string`, `node_operands`, `print_to_string` e `is_same`. Strings de metadados
preservam NULs embutidos; operandos de nó em `MetadataValue` retornam handles
`MetadataValue` com dono, enquanto `Metadata::node_operands` retorna handles de
metadados. `MetadataKind` espelha todos os tipos de metadados do LLVM 23.1 com
preservação de `Unknown(u32)`. `Context` adiciona `md_tuple` e
`metadata_kind_id`.

Metadados nomeados, flags de módulo, anexos de metadados e suas regras de
validação estão documentados em [metadata.md](metadata.md).

## Exemplo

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
