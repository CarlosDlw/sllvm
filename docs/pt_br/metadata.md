# Metadados, metadados nomeados, flags de módulo e anexos

sllvm expõe metadados do LLVM por meio de handles emprestados com dono no
contexto. Toda operação falível retorna um `Result` tipado, e nenhuma assinatura
pública expõe ponteiro raw, handle C, escalar C ou `unsafe`.

## Posse e tipos

- `Metadata<'ctx>` é um handle emprestado `Copy` para metadados com dono no
  contexto.
- `MetadataValue<'ctx>` é um handle emprestado `Copy` para um valor de
  metadados (`ValueKind::MetadataAsValue`).
- `NamedMetadata<'m, 'ctx>` é um handle emprestado `Copy` vinculado ao módulo
  que possui o nó de metadados nomeados.
- `ModuleFlag<'ctx>` é retornado por `Module::module_flags`; ele possui sua
  string de chave e mantém o contexto vivo para o valor de metadados.
- `MetadataKind` espelha os 38 códigos de `LLVMMetadataKind` do LLVM 23.1 e
  preserva códigos desconhecidos como `Unknown(u32)`. `code()` retorna o código
  numérico; `name()` retorna o nome estável. `Unknown(n)` é igual a outro
  `Unknown(n)` com o mesmo código.
- Soltar o contexto ou o módulo dono enquanto um handle emprestado está vivo é
  erro de compilação.

| Código | Tipo | Código | Tipo |
|--------|------|--------|------|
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

## Criação e consulta de metadados

Construtores em `Context`:

| Método | Comportamento |
|--------|---------------|
| `md_string(text)` | Cria um `MDString`; bytes NUL embutidos são preservados. |
| `md_node(operands)` | Cria um `MDTuple` a partir de operandos de metadados no mesmo contexto. |
| `md_tuple(operands)` | Forma nomeada de tupla de `md_node`; slices vazios criam uma tupla vazia. |
| `metadata_as_value(metadata)` | Envolve metadados como `MetadataValue` no mesmo contexto. |
| `metadata_kind_id(name)` | Registra ou busca um id de tipo de metadados do LLVM. |

Consultas em `Metadata`:

- `kind()` retorna o `MetadataKind`.
- `is_same(other)` informa identidade.
- `string_bytes()` retorna `Option<Vec<u8>>`; `string()` retorna
  `Option<String>`. Bytes NUL embutidos são preservados; UTF-8 inválido retorna
  `InvalidUtf8`; não-string retorna `Option::None`.
- `node_operands()` retorna `Option<Vec<Metadata<'ctx>>>`; não-nó retorna
  `Option::None` e nó vazio retorna vetor vazio.
- `operand_count()` retorna `Option<usize>`.
- `operand(index)` retorna o operando em `index`. Não-nó retorna
  `InvalidArgument` com `metadata is not a node`; índice fora da faixa retorna
  `InvalidArgument` com `metadata operand index N is out of bounds`.
- `print_to_string()` retorna a representação textual de metadados do LLVM.
- `context()`, `as_value()` e `is_same(other)` correspondem à API original de
  handles de metadados.

`MetadataValue` expõe `context`, `kind`, `as_metadata`, `string_bytes`,
`string`, `node_operands`, `print_to_string` e `is_same`.

Operandos de outro contexto retornam `WrongOwner` com
`metadata belongs to a different LLVM context`.

### Nomes de tipos de metadados

Nomes de tipos de metadados usam a grafia de IR sem o `!` inicial (`tbaa`,
`range`, `dbg`). `Context::metadata_kind_id` rejeita nomes inválidos antes de
chamar o LLVM:

- nome vazio: `InvalidArgument` com
  `metadata kind name must not be empty`;
- `!` inicial: `InvalidArgument` com
  `metadata kind name must not start with '!'`;
- byte zero embutido: `NulInString` com a posição do byte.

## Metadados nomeados

Nomes de metadados nomeados também usam a grafia de IR sem o `!` inicial.

Métodos em `Module`:

- `named_metadata(name)` retorna `Result<Option<NamedMetadata>, Error>`.
- `named_metadata_or_insert(name)` retorna o nó existente ou cria um vazio;
  inserção duplicada retorna o mesmo nó.
- `named_metadata_first()` e `named_metadata_last()` retornam
  `Result<Option<NamedMetadata>, Error>`.
- `named_metadata_operands(name)` retorna
  `Result<Option<Vec<Metadata>>, Error>`; nome ausente retorna `Option::None`.
- `add_named_metadata_operand(name, metadata)` anexa um operando e cria o nó
  nomeado quando ele não existe.

Métodos em `NamedMetadata`:

- `name()` retorna o nome do nó, com dono, sem `!`.
- `is_same(other)` informa identidade.
- `operand_count()` e `operands()` retornam os operandos atuais.
- `operand(index)` verifica limites; índice fora da faixa retorna
  `InvalidArgument` com `named metadata operand index N is out of bounds`.
- `append(metadata)` anexa um operando.
- `next()` e `previous()` navegam na ordem do módulo e retornam
  `Result<Option<NamedMetadata>, Error>`.

Validação:

- nome vazio: `InvalidArgument` com
  `named metadata name must not be empty`;
- `!` inicial: `InvalidArgument` com
  `named metadata name must not start with '!'`;
- byte zero embutido: `NulInString`;
- metadados de outro contexto: `WrongOwner`;
- operando que não é MDNode: `InvalidArgument` com
  `named metadata operand must be an MDNode`;
- handles `NamedMetadata` obsoletos retornam `InvalidArgument` com
  `named metadata is no longer valid` em `name`, `operand_count`, `operands`,
  `operand`, `append`, `next` e `previous` antes de chamar o LLVM. `is_same`
  compara os handles subjacentes sem validação de época.

A API C do LLVM 23.1 não permite excluir um nó de metadados nomeados nem
remover um operando. A API segura cobre consulta, criação, anexação, consulta
de operandos e iteração.

## Flags de módulo

`ModuleFlagBehavior` espelha `LLVMModuleFlagBehavior`:

| Código | Comportamento |
|--------|---------------|
| 0 | `Error` |
| 1 | `Warning` |
| 2 | `Require` |
| 3 | `Override` |
| 4 | `Append` |
| 5 | `AppendUnique` |

Códigos desconhecidos são preservados como `Unknown(u32)`; setters os rejeitam
com `InvalidArgument` e `module flag behavior code is not supported`.

Métodos em `Module`:

- `add_module_flag(behavior, key, value)` adiciona uma entrada. `key` é uma
  chave não vazia sem `!` inicial nem bytes NUL embutidos; `value` deve pertencer
  ao contexto do módulo. `Append` e `AppendUnique` exigem valor MDNode. Adicionar
  uma chave já existente anexa outra entrada, como no LLVM.
- `module_flag(key)` retorna `Result<Option<Metadata>, Error>`. Quando há chaves
  duplicadas, a primeira entrada correspondente é retornada.
- `module_flags()` retorna `Result<Vec<ModuleFlag>, Error>` na ordem do módulo.
  Chaves duplicadas são preservadas na lista retornada.
- `ModuleFlag` expõe `behavior`, `key` (`String` com dono) e
  `value() -> Result<Metadata<'ctx>, Error>`.

Validação:

- chave vazia: `InvalidArgument` com `module flag key must not be empty`;
- `!` inicial: `InvalidArgument` com
  `module flag key must not start with '!'`;
- byte zero embutido: `NulInString`;
- contexto de metadados estrangeiro: `WrongOwner`;
- comportamento desconhecido: `InvalidArgument` com
  `module flag behavior code is not supported`;
- `Append` ou `AppendUnique` com valor que não é nó: `InvalidArgument` com
  `append module flag value must be an MDNode`.

## Anexos de metadados

Instruções, funções e variáveis globais suportam anexos de metadados. `Value`,
`InstructionValue`, `Function` e `GlobalVariable` expõem:

- `metadata(kind)` retorna `Result<Option<Metadata>, Error>`.
- `set_metadata(kind, metadata)` substitui o anexo de `kind`.
- `erase_metadata(kind)` remove o anexo; apagar um tipo ausente é no-op.

Regras:

- `kind` usa a grafia de IR sem `!` e segue a validação de
  `Context::metadata_kind_id`.
- Metadados anexados devem pertencer ao mesmo contexto (`WrongOwner` caso
  contrário) e devem ser um MDNode (`InvalidArgument` com
  `metadata attachment value must be an MDNode` caso contrário).
- O `Value` genérico despacha pelo tipo de valor: valores de instrução, função
  e variável global são suportados. Outros tipos de valor, incluindo constantes,
  retornam `InvalidArgument` com
  `value does not support metadata attachments`.
- Handles obsoletos retornam `InvalidArgument` com `value is no longer valid`
  (ou a mensagem de obsolescência de global existente) antes de chamar o LLVM.
- Substituição, remoção e consulta de anexos preservam o modelo de posse de
  contexto do módulo e nunca expõem handles raw.

## Exemplo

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
