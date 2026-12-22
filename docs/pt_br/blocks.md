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

## Nomes de blocos

`block.name()` retorna um `Result<String, Error>` com dono e é vazio para bloco
sem nome. `block.set_name(name)` substitui o nome por string Unicode ou vazia,
rejeita bytes zero internos com `ErrorKind::NulInString` sem alterar o nome
anterior e deixa o LLVM atribuir um sufixo numérico único quando outro bloco da
mesma função já tem aquele nome.

Renomear um bloco atualiza `named_basic_block`: o nome antigo deixa de
resolver e o novo nome armazenado resolve para o mesmo bloco.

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
