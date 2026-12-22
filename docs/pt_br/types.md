# Tipos

`Type<'ctx>` é um handle emprestado `Copy` para um tipo do LLVM pertencente a
um `Context`. A região liga o handle ao contexto: descartar ou emprestar o
contexto mutavelmente enquanto um `Type` está vivo é erro de compilação. O
handle nunca é dono da memória do LLVM; o LLVM deduplica e é dono dos tipos
durante a vida do contexto.

```seal
let context = Context::new()?;
let i32_type = context.int32_type()?;
let empty_params: [Type; 0] = [];
let function_type = context.function_type(
  i32_type,
  &empty_params[..],
  false,
)?;
```

Todo construtor retorna `Result<Type<'ctx>, Error>`. A API pública usa apenas
tipos Seal seguros e não expõe ponteiros raw, handles C nem `unsafe`.

## Métodos do handle de tipo

- `context()` retorna o `*Context` dono do tipo.
- `is_same(other)` informa se dois handles nomeiam o mesmo tipo do LLVM. O
  LLVM unifica todo tipo dentro do contexto, então handles iguais significam o
  mesmo tipo no mesmo contexto.
- `print_to_string()` retorna a grafia textual do tipo no LLVM como uma
  `String` com dono.
- `kind()` retorna a categoria [`TypeKind`](#typekind).

```seal
let first = context.int32_type()?;
let second = context.int_type(32u32)?;
assert(first.is_same(second));
assert(first.kind() == TypeKind::Integer);
let text = first.print_to_string()?;
assert_eq!(text.as_str(), "i32");
```

## Tipos escalares

| Construtor | Tipo LLVM |
|-------------|-----------|
| `void_type()` | `void` |
| `int1_type()` | `i1` |
| `int8_type()` | `i8` |
| `int16_type()` | `i16` |
| `int32_type()` | `i32` |
| `int64_type()` | `i64` |
| `int128_type()` | `i128` |
| `int_type(bits)` | `i<bits>` para `1 <= bits <= 8388608` |
| `byte_type(bits)` | `b<bits>` para `1 <= bits <= 8388608` |
| `half_type()` | `half` |
| `bfloat_type()` | `bfloat` |
| `float_type()` | `float` |
| `double_type()` | `double` |
| `x86_fp80_type()` | `x86_fp80` |
| `fp128_type()` | `fp128` |
| `ppc_fp128_type()` | `ppc_fp128` |
| `pointer_type()` | `ptr` |
| `pointer_type_with_address_space(address_space)` | `ptr` ou `ptr addrspace(N)` |

Largura inteira zero ou maior que 8388608 retorna `ErrorKind::InvalidArgument`
com a mensagem `integer bit width must be between 1 and 8388608` antes de
chamar o LLVM. Largura de byte fora da mesma faixa retorna
`ErrorKind::InvalidArgument` com
`byte bit width must be between 1 and 8388608`. Larguras arbitrárias que não
são potência de dois são válidas para inteiros e bytes.

## Tipos especiais

| Construtor | Tipo LLVM |
|-------------|-----------|
| `label_type()` | `label` |
| `metadata_type()` | `metadata` |
| `token_type()` | `token` |
| `x86_amx_type()` | `x86_amx` |

Esses tipos não são sized. Ainda assim podem ser classificados, impressos,
comparados e passados a checagens de construção que rejeitam posições
inválidas.

## TypeKind

`TypeKind` espelha os valores de `LLVMTypeKind` do LLVM 23.1: `Void`, `Half`,
`BFloat`, `Float`, `Double`, `X86FP80`, `FP128`, `PPCFP128`, `Label`,
`Integer`, `Function`, `Struct`, `Array`, `Pointer`, `Vector`, `Metadata`,
`Token`, `ScalableVector`, `X86AMX`, `TargetExt`, `Byte` e
`Unknown(u32)`.

`TypeKind` implementa `Copy`, `Clone`, `PartialEq` e `Eq`. `name()` retorna o
nome de desenvolvedor, `label()` retorna o rótulo em minúsculas, e
`Format<Human>` e `Format<Developer>` são implementados. Um valor desconhecido
do LLVM é preservado em `Unknown(code)` e formatado como `unknown(code)` ou
`TypeKind::Unknown(code)` em vez de ser descartado.

## Predicados de classificação

Predicados retornam `bool` e não têm modo de falha:

- `is_sized()` delega à classificação de sized do LLVM.
- `is_void()`, `is_integer()`, `is_pointer()`, `is_function()`, `is_struct()`,
  `is_array()`, `is_vector()`, `is_scalable_vector()`, `is_label()`,
  `is_metadata()` e `is_token()` classificam o kind do tipo.
- `is_byte()`, `is_x86_amx()` e `is_target_ext()` classificam os kinds
  correspondentes do LLVM.
- `is_half()`, `is_bfloat()`, `is_float()`, `is_double()`, `is_x86_fp80()`,
  `is_fp128()` e `is_ppc_fp128()` classificam formatos de ponto flutuante
  individuais; `is_floating_point()` é verdadeiro para qualquer um deles.
- `is_vector()` é verdadeiro para vetores fixos e escaláveis;
  `is_scalable_vector()` distingue vetores escaláveis.

## Consultas detalhadas

Consultas detalhadas validam a categoria do tipo antes de chamar o LLVM. Uma
categoria errada retorna `ErrorKind::InvalidArgument` com a mensagem
documentada em vez de chegar a uma asserção do LLVM.

| Consulta | Resultado | Mensagem de erro em categoria errada |
|----------|-----------|---------------------------------------|
| `integer_bit_width()` | `Result<u32, Error>` | `type is not an integer type` |
| `byte_bit_width()` | `Result<u32, Error>` | `type is not a byte type` |
| `pointer_address_space()` | `Result<u32, Error>` | `type is not a pointer type` |
| `element_type()` | `Result<Type<'ctx>, Error>` | `type is not an array or vector type` |
| `array_length()` | `Result<u64, Error>` | `type is not an array type` |
| `vector_length()` | `Result<u32, Error>` | `type is not a vector type` |
| `function_return_type()` | `Result<Type<'ctx>, Error>` | `type is not a function type` |
| `function_param_count()` | `Result<usize, Error>` | `type is not a function type` |
| `function_param_types()` | `Result<Vec<Type<'ctx>>, Error>` | `type is not a function type` |
| `function_is_vararg()` | `Result<bool, Error>` | `type is not a function type` |

`element_type()` funciona para arrays, vetores fixos e vetores escaláveis.
Ponteiros opacos não têm tipo de elemento. `array_length()` retorna o
comprimento `u64` completo. `vector_length()` retorna a contagem de elementos
do LLVM; para um vetor escalável é a contagem mínima. `function_param_types()`
mantém a ordem dos parâmetros e retorna `ErrorKind::AllocationFailed` se o vetor
de saída não puder ser alocado. Para tipos que não são função, toda consulta de
função usa a mensagem `type is not a function type`.

## Tipos de função

`function_type(return_type, param_types, is_vararg)` cria um tipo de função a
partir de um tipo de retorno e de uma fatia de tipos de parâmetro.

- O tipo de retorno não pode ser função, label, metadata nem token; retorno
  `void` e struct opaca nomeada são válidos.
- Todo parâmetro deve ser sized e não pode ser void, função, label, metadata
  nem token.
- Retorna `ErrorKind::InvalidArgument` com `function return type is invalid` ou
  `function parameter type at index N is invalid` para entrada inválida.
- Mais de `4_294_967_295` parâmetros retorna `ErrorKind::InvalidArgument` com
  `too many function parameters` antes de chegar ao LLVM.

Grafias LLVM: `i32 (i32, ptr)`, `i32 (i32, ...)`, `void ()`,
`void ({ i32, ptr })`.

## Tipos de struct

`struct_type(field_types, packed)` cria um struct literal. `packed` seleciona a
grafia compacta `<{ ... }>`; uma fatia vazia cria `{}`.

- Os tipos de campo não podem ser void, label, metadata, token nem função.
  Structs opacas nomeadas são campos válidos.
- Campos inválidos retornam `ErrorKind::InvalidArgument` com
  `struct element type at index N is invalid`.

`opaque_struct_type(name)` cria um struct opaco nomeado. Cada chamada cria um
novo struct identificado; o LLVM acrescenta um sufixo numérico quando o nome
colide com um tipo nomeado existente. Um byte zero interno em `name` retorna
`ErrorKind::NulInString` com a posição do byte. Nome vazio é aceito pelo LLVM.

Grafias LLVM: `{ i32, double }`, `<{ i32, double }>`, `{}` e
`%Node = type opaque`.

## Tipos de array e vetor

`array_type(element_type, length)` cria um array com comprimento `u64`. O tipo
do elemento deve ser sized; comprimento zero é válido e produz `[0 x T]`. Um
elemento inválido retorna `ErrorKind::InvalidArgument` com
`array element type must be sized`.

`vector_type(element_type, count)` cria um vetor de largura fixa com `count`
`u32` não zero. O tipo do elemento deve ser inteiro, ponto flutuante, ponteiro
ou byte. Entrada inválida retorna `ErrorKind::InvalidArgument` com
`vector element count must be greater than zero` ou
`vector element type must be an integer, floating-point, pointer, or byte type`.

Grafias LLVM: `[4 x i32]`, `[0 x i32]`, `<4 x i32>`, `<2 x float>`,
`<1 x ptr>`, `<4 x b16>` e `[3 x b16]`.

## Checagens de posse do contexto

Todo construtor que recebe outro tipo verifica em tempo de execução que o tipo
pertence ao contexto receptor. Passar um tipo de outro contexto retorna
`ErrorKind::WrongOwner` com a mensagem
`type belongs to a different LLVM context` antes de chamar o LLVM. Handles
nulos retornam `ErrorKind::NullHandle` na fronteira FFI.

Tipos são valores ligados ao contexto; nenhum ponteiro raw, handle C ou bloco
`unsafe` aparece em qualquer assinatura pública.
