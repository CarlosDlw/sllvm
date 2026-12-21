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

```seal
let first = context.int32_type()?;
let second = context.int_type(32u32)?;
assert(first.is_same(second));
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
| `float_type()` | `float` |
| `double_type()` | `double` |
| `pointer_type()` | `ptr` |
| `pointer_type_with_address_space(address_space)` | `ptr` ou `ptr addrspace(N)` |

Largura inteira zero ou maior que 8388608 retorna `ErrorKind::InvalidArgument`
com a mensagem `integer bit width must be between 1 and 8388608` antes de
chamar o LLVM. Larguras arbitrárias que não são potência de dois são válidas.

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
`u32` não zero. O tipo do elemento deve ser inteiro, ponto flutuante ou
ponteiro. Entrada inválida retorna `ErrorKind::InvalidArgument` com
`vector element count must be greater than zero` ou
`vector element type must be an integer, floating-point, or pointer type`.

Grafias LLVM: `[4 x i32]`, `[0 x i32]`, `<4 x i32>`, `<2 x float>`,
`<1 x ptr>`.

## Checagens de posse do contexto

Todo construtor que recebe outro tipo verifica em tempo de execução que o tipo
pertence ao contexto receptor. Passar um tipo de outro contexto retorna
`ErrorKind::WrongOwner` com a mensagem
`type belongs to a different LLVM context` antes de chamar o LLVM. Handles
nulos retornam `ErrorKind::NullHandle` na fronteira FFI.

Tipos são valores ligados ao contexto; nenhum ponteiro raw, handle C ou bloco
`unsafe` aparece em qualquer assinatura pública.
