# Atributos

O módulo `attributes` expõe atributos enum e string pertencentes ao contexto, o
catálogo de atributos enum do LLVM 23.1 e operações CRUD validadas em funções,
parâmetros, valores de retorno e call sites. Toda assinatura pública usa apenas
Seal seguro.

## Handles e catálogo

`Attribute<'ctx>` é um handle emprestado e `Copy` pertencente ao `Context`.
`AttributeLocation` é `Return`, `Function` ou `Parameter(usize)`. Os índices de
parâmetro são baseados em zero na API pública; a biblioteca traduz para o índice
um-based da chamada LLVM. `AttributeKind` é `Enum`, `String` ou `Type`.

`EnumAttribute` cobre todos os atributos enum e inteiros do LLVM 23.1: variantes
para os códigos 1 a 84 e 91 a 103, além de `Unknown(u32)` para qualquer outro
código. Atributos de tipo (85 a 90) e `Range`/`Initializes` (104 e 105) são
classes separadas do LLVM e não são construíveis por este catálogo. Cada
variante fornece:

- `code()`: código numérico do atributo no LLVM;
- `name()`: nome textual exato do atributo no LLVM, ou `"unknown"` para
  `Unknown`;
- `takes_value()`: informa se o atributo carrega um inteiro;
- `allows_function()`, `allows_parameter()` e `allows_return()`: aplicabilidade
  ao local, segundo o LLVM;
- `is_known()`: falso apenas para `Unknown`;
- `from_code(code)`: mapeia um código numérico para uma entrada do catálogo.

## Criação de atributos

`Context::enum_attribute(kind)` cria um atributo enum puro.
`Context::enum_attribute_with_value(kind, value)` cria um atributo inteiro.
`Context::string_attribute(key, value)` cria um atributo string de chave/valor.

Erros de validação:

- `EnumAttribute::Unknown(_)` retorna `ErrorKind::InvalidArgument` com
  `unknown enum attribute kind` nos dois construtores enum.
- `enum_attribute` em um tipo que exige valor retorna
  `ErrorKind::InvalidArgument` com `enum attribute 'NAME' requires a value`.
- `enum_attribute_with_value` em um tipo puro retorna
  `ErrorKind::InvalidArgument` com
  `enum attribute 'NAME' does not take a value`.
- `align` e `alignstack` exigem um valor não nulo potência de dois; zero ou
  qualquer outro valor retorna `ErrorKind::InvalidArgument` com
  `alignment attribute must be a non-zero power of two`.
- `string_attribute` rejeita chave vazia com `ErrorKind::InvalidArgument` e
  `string attribute key cannot be empty`. Bytes zero internos em qualquer uma
  das strings retornam `ErrorKind::NulInString` antes de chamar o LLVM.

## Consultas

`Attribute` fornece `context()`, `is_same(other)`, `is_enum_attribute()`,
`is_string_attribute()`, `is_type_attribute()`, `kind()`, `enum_kind()`,
`enum_value()`, `string_key()` e `string_value()`.

- `kind()` retorna `Result<AttributeKind, Error>` com `Enum`, `String` ou
  `Type`; categoria não reconhecida retorna `ErrorKind::InvalidArgument` com
  `unknown attribute kind`.
- `enum_kind()` retorna `Result<EnumAttribute, Error>` e `enum_value()` retorna
  `Result<u64, Error>`; ambos rejeitam atributos não enum com
  `ErrorKind::InvalidArgument` e `attribute is not an enum attribute`.
  Atributos enum puros retornam zero em `enum_value()`.
- `string_key()` e `string_value()` retornam `Result<String, Error>` e rejeitam
  atributos não string com `ErrorKind::InvalidArgument` e
  `attribute is not a string attribute`.

## Atributos de função, parâmetro e retorno

Métodos de `Function` usam `AttributeLocation::Return`, `Function` ou
`Parameter(index)`:

| Método | Significado |
|--------|-------------|
| `add_attribute(location, attribute)` | Anexa um atributo. |
| `attribute_count(location)` | Conta atributos no slot. |
| `attribute_at(location, offset)` | Retorna o atributo no `offset`, ou `Option::None`. |
| `enum_attribute(location, kind)` | Busca um atributo enum pelo tipo. |
| `string_attribute(location, key)` | Busca um atributo string pela chave. |
| `remove_enum_attribute(location, kind)` | Remove um atributo enum; ausência é válida. |
| `remove_string_attribute(location, key)` | Remove um atributo string; ausência é válida. |
| `remove_attribute(location, attribute)` | Remove o tipo enum ou a chave string correspondente. |

`Parameter` fornece o mesmo CRUD sem argumento de local: `add_attribute`,
`attribute_count`, `attribute_at`, `enum_attribute`, `string_attribute`,
`remove_enum_attribute`, `remove_string_attribute` e `remove_attribute`. O
parâmetro resolve a função pai e o índice baseado em zero antes de delegar.

A validação ocorre antes de chamar o LLVM:

- atributo de outro contexto retorna `ErrorKind::WrongOwner` com
  `attribute belongs to a different LLVM context`;
- índice de parâmetro fora de `0..param_count` retorna
  `ErrorKind::InvalidArgument` com `parameter index N is out of bounds`;
- atributo de retorno em função void retorna `ErrorKind::InvalidArgument` com
  `void function cannot have return attributes`;
- tipo enum inválido no local retorna `ErrorKind::InvalidArgument` com
  `attribute 'NAME' does not apply at this location`;
- tipo enum desconhecido retorna `ErrorKind::InvalidArgument` com
  `unknown enum attribute kind`;
- atributos de tipo retornam `ErrorKind::InvalidArgument` com
  `type attributes are not supported`; os construtores públicos nunca os criam.

## Atributos em call sites

`InstructionValue` fornece CRUD de call site para instruções `call`, `invoke` e
`callbr`:

| Método | Significado |
|--------|-------------|
| `add_call_attribute(location, attribute)` | Anexa um atributo ao call site. |
| `call_attribute_count(location)` | Conta atributos no slot do call site. |
| `call_attribute_at(location, offset)` | Retorna o atributo no `offset`, ou `Option::None`. |
| `call_enum_attribute(location, kind)` | Busca um atributo enum pelo tipo. |
| `call_string_attribute(location, key)` | Busca um atributo string pela chave. |
| `remove_call_enum_attribute(location, kind)` | Remove atributo enum do call site. |
| `remove_call_string_attribute(location, key)` | Remove atributo string do call site. |
| `remove_call_attribute(location, attribute)` | Remove o atributo correspondente do call site. |

Instrução que não é call site retorna `ErrorKind::InvalidArgument` com
`instruction is not a call site`. Índices de argumento são baseados em zero,
precisam estar dentro da quantidade de argumentos da chamada e são traduzidos
para o índice um-based do LLVM. Atributo de retorno em chamada void retorna
`ErrorKind::InvalidArgument` com `void call cannot have return attributes`.
Demais erros de posse, aplicabilidade e categoria seguem os atributos de
função.
