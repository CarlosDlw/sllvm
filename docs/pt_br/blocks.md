# Blocos básicos

`BasicBlock<'m, 'ctx>` é um handle emprestado `Copy` para um bloco básico do
LLVM. O LLVM é dono do bloco dentro da sua função e do módulo; o handle nunca
libera memória do LLVM. Descartar o módulo enquanto um handle de bloco está
vivo é erro de compilação, e todos os métodos de bloco usam empréstimo
compartilhado do módulo.

A API pública é Seal puro: sem ponteiros raw, handles C nem blocos `unsafe`.

## Anexando blocos

Uma função recém-criada é uma declaração com zero blocos básicos.
`function.append_basic_block(name)` adiciona um bloco à função:

```seal
let function = module.add_function("blocks", function_type)?;
assert!(function.is_declaration());
assert_eq!(function.basic_block_count(), 0);
let entry = function.append_basic_block("entry")?;
assert!(function.is_definition());
assert_eq!(entry.name()?.as_str(), "entry");
```

Anexar o primeiro bloco transforma a função em definição e faz desse bloco o
bloco de entrada. Um byte zero interno em `name` retorna
`ErrorKind::NulInString` antes de chamar o LLVM e deixa a função inalterada.
Nome vazio cria um bloco sem nome. Nomes duplicados recebem do LLVM um sufixo
numérico único; o nome armazenado está disponível em `block.name()`.

`append_basic_block` aceita empréstimo compartilhado `*Function`, então uma
declaração ou definição existente pode receber mais blocos enquanto handles
permanecem vivos.

## Consultando blocos

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `function.basic_block_count()` | `usize` | Número de blocos; zero para declaração. |
| `function.entry_block()` | `Option<BasicBlock<'m, 'ctx>>` | Primeiro bloco, ou `None` para declaração. |
| `function.basic_block_at(index)` | `Option<BasicBlock<'m, 'ctx>>` | Bloco em `index`, ou `None` fora da faixa. |
| `function.named_basic_block(name)` | `Result<Option<BasicBlock<'m, 'ctx>>, Error>` | Busca por nome exato; `NulInString` para byte zero interno. |

`block.is_same(other)` compara o handle do LLVM subjacente, então um bloco
obtido por `append_basic_block`, `entry_block`, `basic_block_at` ou
`named_basic_block` compara igual para o mesmo bloco do LLVM.

Os acessores infalíveis de função `basic_block_count`, `entry_block`,
`last_basic_block` e `basic_block_at` validam a época da função e entram em
pânico com `function is no longer valid` para handle de função obsoleto.
Consultas falíveis de bloco como `append_basic_block`, `named_basic_block` e
métodos de edição retornam `ErrorKind::InvalidArgument` com
`function is no longer valid` para função obsoleta,
`basic block is no longer valid` para bloco obsoleto, e
`ErrorKind::WrongOwner` com `basic block belongs to a different LLVM module`
para módulo estrangeiro.

## Nomes de blocos

`block.name()` retorna um `Result<String, Error>` com dono e é vazio para bloco
sem nome. `block.set_name(name)` substitui o nome por string Unicode ou vazia,
rejeita bytes zero internos com `ErrorKind::NulInString` sem alterar o nome
anterior e deixa o LLVM atribuir um sufixo numérico único quando outro bloco da
mesma função já tem aquele nome.

Renomear um bloco atualiza `named_basic_block`: o nome antigo deixa de
resolver e o novo nome armazenado resolve para o mesmo bloco.

## Editando e movendo blocos

`Function` expõe métodos de edição de blocos. Todos validam que as referências
pertencem à mesma função e módulo e estão atuais antes de chamar o LLVM.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `function.insert_basic_block_before(before, name)` | `Result<BasicBlock, Error>` | Insere bloco imediatamente antes de `before`. |
| `function.insert_basic_block_after(after, name)` | `Result<BasicBlock, Error>` | Insere bloco imediatamente depois de `after`; depois do último bloco anexa. |
| `function.last_basic_block()` | `Option<BasicBlock>` | Último bloco, ou `None` para declaração. |
| `function.move_basic_block_before(block, position)` | `Result<(), Error>` | Move `block` antes de `position`; mover um bloco antes de si é no-op. |
| `function.move_basic_block_after(block, position)` | `Result<(), Error>` | Move `block` depois de `position`; mover um bloco depois de si é no-op. |
| `function.delete_basic_block(block)` | `Result<(), Error>` | Exclusão atômica validada de `block` e suas instruções. |

Um bloco de outro módulo retorna `ErrorKind::WrongOwner` com
`basic block belongs to a different LLVM module`; um bloco de outra função
retorna `ErrorKind::InvalidArgument` com `basic block does not belong to
function`; um bloco obsoleto retorna `ErrorKind::InvalidArgument` com
`basic block is no longer valid`.

Excluir um bloco rejeita um valor de bloco ou de instrução usado fora do bloco
com `basic block is still used`, e rejeita um bloco referenciado por constante
de endereço de bloco com `basic block has a block address`. A verificação de
endereço de bloco cobre constantes em inicializadores de globais, aliases,
resolvers de IFunc, personalidades de função, operandos de instrução, registros
de debug, anexos de metadados e metadados nomeados, incluindo módulos
parseados, clonados e linkados. As duas verificações rodam antes do LLVM, então
uma exclusão rejeitada deixa a função inalterada. Excluir o único bloco deixa
uma declaração de função. O LLVM 23.1 não tem exclusão segura de bloco
destacado, então a exclusão é atômica.

## Consultas de blocos e instruções

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `block.function()` | `Result<Function, Error>` | Função dona do bloco. |
| `block.next_block()` / `block.previous_block()` | `Result<Option<BasicBlock>, Error>` | Bloco vizinho na ordem do módulo. |
| `block.terminator()` | `Result<Option<InstructionValue>, Error>` | Instrução terminadora, se houver. |
| `block.instruction_count()` | `Result<usize, Error>` | Número de instruções no bloco. |
| `block.first_instruction()` / `block.last_instruction()` | `Result<Option<InstructionValue>, Error>` | Primeira ou última instrução, ou `None`. |
| `block.instruction_at(index)` | `Result<Option<InstructionValue>, Error>` | Instrução em `index`, ou `None` fora da faixa. |
| `block.predecessor_count()` | `Result<usize, Error>` | Arestas de predecessão de fluxo de controle na função. |
| `block.predecessor_at(index)` | `Result<Option<BasicBlock>, Error>` | Aresta de predecessão `index`, ou `None` fora da faixa. |

Excluir qualquer bloco avança os epochs de blocos e instruções do módulo. Todo
`BasicBlock`, `InstructionValue`, `Value` de bloco e `IntValue` de escopo de
bloco ou instrução anterior à exclusão retorna `ErrorKind::InvalidArgument`
com `basic block is no longer valid`, `instruction is no longer valid` ou
`value is no longer valid`. Um builder posicionado em bloco excluído ou antes de
instrução excluída retorna `builder insertion position is no longer valid` até
reposicionar ou limpar o ponto de inserção. Buscas novas retornam handles
atuais.

## Verificação e impressão

`module.verify()` verifica a IR com o verificador do LLVM. Um módulo só com
declarações verifica; uma definição cujo bloco não tem terminador retorna
`ErrorKind::VerifyFailed` com a mensagem copiada do LLVM. A verificação não
modifica handles, então os blocos continuam utilizáveis depois de uma falha.

`module.print_to_string()` retorna a IR do módulo como `String` com dono. Mais
detalhes em [modules.md](modules.md); os testes de consumidor em
`tests/blocks.sl` exercitam declarações, blocos nomeados, falha de verificação e
IR impressa.

## Tempo de vida e segurança

`BasicBlock<'m, 'ctx>` empresta o módulo e o contexto donos. É `Copy` e `Clone`
e não tem `Drop`; o LLVM libera todos os blocos com o módulo. A struct pública
mantém seu handle raw e referência de dono privados. A camada FFI valida
handles nulos e bytes NUL antes de chamar o LLVM, e os handles de função/bloco
mantêm seus vínculos de dono intactos.
