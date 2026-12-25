# Módulos

`Module<'ctx>` é dono de um módulo do LLVM associado a um `Context`. O módulo
empresta o contexto durante a vida do módulo, então descartar ou emprestar o
contexto mutavelmente enquanto um módulo está vivo é erro de compilação.
`Module` não é `Copy`; ele libera o módulo do LLVM exatamente uma vez no drop.

A API pública é Seal puro: sem ponteiros raw, handles C nem blocos `unsafe`.

## Criando um módulo

`Module::new(&context, name)` cria um módulo vazio com o nome dado:

```seal
let context = Context::new()?;
let mut module = Module::new(&context, "unit-module")?;
```

O LLVM inicializa tanto o identificador do módulo quanto o nome do arquivo
fonte com `name`. Nome vazio é válido. Um byte zero interno em `name` retorna
`ErrorKind::NulInString` com a posição do byte antes de chamar o LLVM. Uma
alocação nula do LLVM retorna `ErrorKind::AllocationFailed`.

`module.context()` retorna o `*Context` dono do módulo.

Metadados nomeados e flags de módulo estão documentados em
[metadata.md](metadata.md): `named_metadata`, `named_metadata_or_insert`,
`named_metadata_first`, `named_metadata_last`, `named_metadata_operands`,
`add_named_metadata_operand`, `add_module_flag`, `module_flag` e
`module_flags`.

## Metadados

Todos os getters de metadados retornam uma cópia com dono como
`Result<String, Error>`; todos os setters exigem `*mut Module` e retornam
`Result<(), Error>`.

| Getter | Setter | Conceito do LLVM |
|--------|--------|------------------|
| `identifier()` | `set_identifier(identifier)` | Identificador do módulo |
| `source_filename()` | `set_source_filename(source_filename)` | Nome do arquivo fonte original |
| `target_triple()` | `set_target_triple(triple)` | Triple de destino |
| `data_layout()` | `set_data_layout(layout)` | String de data layout |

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

Setters aceitam strings Unicode e string vazia limpa o valor. Um byte zero
interno retorna `ErrorKind::NulInString` com a posição do byte; o valor
anterior permanece inalterado. Os getters de identificador e nome de arquivo
fonte usam o comprimento exato em bytes informado pelo LLVM, então bytes NUL
internos são preservados se o LLVM algum dia expuser algum; UTF-8 inválido
retorna `ErrorKind::InvalidUtf8`.

`set_target_triple` apenas guarda a string. A validação do triple acontece
quando uma máquina de destino é criada.

## Validação do data layout

O setter C de data layout do LLVM aborta o processo com entrada malformada. O
sllvm evita isso antes de chamar o setter:

- Um byte zero interno retorna `ErrorKind::NulInString`.
- Caracteres ASCII não imprimíveis, aspas e barras invertidas retornam
  `ErrorKind::InvalidArgument` com
  `data layout must contain printable ASCII characters without quotes or backslashes`.
- Outros layouts malformados são validados pelo próprio parser de IR do LLVM
  em um contexto temporário isolado. Uma falha de parsing retorna
  `ErrorKind::InvalidArgument` com a mensagem copiada do parser do LLVM.
- O layout anterior permanece inalterado em todos os caminhos de erro.
- String vazia limpa o layout.

O contexto temporário e o módulo temporário parseado são liberados em sucesso e
em todos os caminhos de erro.

## Verificação e impressão

`module.verify()` executa o verificador de módulos do LLVM e retorna
`Result<(), Error>`:

```seal
module.verify()?;
```

Ele chama `LLVMVerifyModule` com `LLVMReturnStatusAction`, então o LLVM devolve
um status e uma mensagem com dono em vez de imprimir em stderr ou abortar. Um
módulo válido retorna `Ok(())`; um módulo inválido retorna
`ErrorKind::VerifyFailed` com uma cópia da mensagem do LLVM quando disponível.
A verificação não modifica o módulo nem consome handles, e usa empréstimo
compartilhado do módulo, então pode rodar enquanto handles de função ou bloco
estão vivos.

`module.print_to_string()` retorna a IR textual do LLVM como
`Result<String, Error>` com dono:

```seal
let ir = module.print_to_string()?;
```

A string alocada pelo LLVM é copiada para memória Seal e liberada em sucesso e
em todos os caminhos de erro. A impressão funciona para declarações, definições
e módulos que ainda não verificam; use `verify()` quando a IR precisar ser
válida.

## Saída em arquivo e bitcode

`module.write_ir_to_file(path)` imprime a IR do módulo e a grava por
`io::write_file_atomic`. `module.write_bitcode_to_memory_buffer()` retorna um
`MemoryBuffer` com dono produzido pelo LLVM; `module.write_bitcode_to_file(path)`
copia esse bitcode e o grava atomicamente. O escritor de bitcode por caminho do
LLVM não é usado. Falhas de arquivo retornam `IoFailed` e preservam um destino
existente; caminhos vazios retornam `InvalidArgument` e bytes NUL internos
retornam `NulInString`. Nenhum desses métodos verifica o módulo implicitamente.

Veja [io.md](io.md) para `MemoryBuffer`, regras de escrita atômica e a
superfície completa de saída.

## Ciclo de vida e segurança

`Module` é dono do handle do módulo do LLVM e o libera exatamente uma vez no
`Drop`. O wrapper público guarda a referência ao contexto e o handle raw
privado; nenhum tipo FFI aparece em campo, assinatura ou alias público.

Um módulo não pode sobreviver ao contexto: a referência ao contexto em
`Module<'ctx>` torna descartar o contexto com um módulo vivo um erro de
compilação. Depois que o módulo é descartado, o contexto volta a ser
utilizável, inclusive em operações mutáveis como `set_discard_value_names`.
Laços repetidos de criação e descarte não vazam nem liberam duas vezes.
