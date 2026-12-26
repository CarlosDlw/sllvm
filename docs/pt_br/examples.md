# Exemplos

Sete pacotes de exemplo independentes ficam em `examples/`. Cada um tem seu
próprio `seal.toml` e `src/main.sl`, depende da raiz do repositório por path e
é testado em modo release por `tests/examples_acceptance.sl`. Execute qualquer
exemplo a partir da raiz do repositório com seleção de pacote do workspace:

```console
$ seal run -p minimal-ir --release --offline --color=never
$ seal run -p kaleidoscope --release --offline --color=never
$ seal run -p debug-info --release --offline --color=never
$ seal run -p target-layout --release --offline --color=never
$ seal run -p pass-pipeline --release --offline --color=never
$ seal run -p error-handling --release --offline --color=never
$ seal run -p jit-repl --release --offline --color=never
$ seal run -p jit-repl --release --offline --color=never -- "7 * 6" "100 - 58"
```

Os sete comandos, ou `seal task examples`, devem sair com status 0. O manifesto
raiz lista os exemplos como membros do workspace (`members = ["examples/*"]`),
portanto `-p <package>` resolve a partir da raiz do repositório. Executar
`seal run --project examples/<name>` diretamente é rejeitado pelo Seal porque a
dependência de path até a raiz do repositório sai daquela raiz de projeto.

## Índice de exemplos

| Pacote | Fonte | O que demonstra | Marcador de aceitação |
|--------|-------|-----------------|-----------------------|
| `minimal-ir` | [`examples/minimal-ir/src/main.sl`](../../examples/minimal-ir/src/main.sl) | O menor pipeline útil: contexto, módulo, função `i32`, bloco de entrada, `ret 42`, verificação e impressão de IR. | `minimal-ir: answer returns i32 42` |
| `kaleidoscope` | [`examples/kaleidoscope/src/main.sl`](../../examples/kaleidoscope/src/main.sl) | Um pequeno compilador de expressões com lexer, parser, AST em arena, geração recursiva de IR, otimização O2 pelo New Pass Manager, configuração de target machine e emissão de objeto nativo. | `kaleidoscope: emitted native object to /tmp/sllvm-example-kaleidoscope.o` |
| `debug-info` | [`examples/debug-info/src/main.sl`](../../examples/debug-info/src/main.sl) | Compile unit, subprogram, metadados de debug de parâmetro, anexo de localização de debug e impressão de registros de debug na IR via `DIBuilder`. | `debug-info: attached DWARF compile unit and subprogram` |
| `target-layout` | [`examples/target-layout/src/main.sl`](../../examples/target-layout/src/main.sl) | Inicialização de targets, enumeração do registro, consultas de target/triple/CPU/features do host, consultas de layout `TargetData` e tipos `ByteOrder`/intptr. | `target-layout: default intptr type is i64` |
| `pass-pipeline` | [`examples/pass-pipeline/src/main.sl`](../../examples/pass-pipeline/src/main.sl) | Construção de módulo, captura de IR antes da otimização, execução de O2 por uma `TargetMachine` com `PassBuilderOptions` e impressão de IR verificado depois. | `pass-pipeline: O2 kept a valid fold_me function` |
| `error-handling` | [`examples/error-handling/src/main.sl`](../../examples/error-handling/src/main.sl) | Recuperação tipada de falhas: `NulInString`, `WrongOwner`, `VerifyFailed`, global obsoleto (`InvalidArgument`) e `EmitFailed`, com correções e verificação final. | `error-handling: recovered module still verifies` |
| `jit-repl` | [`examples/jit-repl/src/main.sl`](../../examples/jit-repl/src/main.sl) | Avaliação estilo REPL de expressões inteiras: interpreta `+`, `-`, `*` e parênteses, gera uma função LLVM por expressão em um único `Jit` com dono, busca o símbolo e executa pelo helper tipado `call_i32`. | `jit-repl: executed 3 expression(s) with LLJIT` |

## `minimal-ir`

Cria um módulo chamado `answer` com uma função `answer` que retorna `i32 42`,
verifica o módulo e imprime a IR. É o ponto de partida de referência para um
novo programa sllvm. Veja
[cookbook.md](cookbook.md#construir-e-verificar-um-módulo) para a receita que
aponta para este arquivo.

## `kaleidoscope`

Implementa uma linguagem de expressões estilo Kaleidoscope: lexer de
caracteres, parser descendente recursivo, AST em arena, geração de IR do LLVM
para expressões numéricas e binárias, pipeline de passes O2 e emissão de objeto
nativo em `/tmp/sllvm-example-kaleidoscope.o`. Usa loops `while true` com
retorno `Result::Err` final onde o Seal exige resultado explícito. Veja
[cookbook.md](cookbook.md#compilar-uma-expressão-para-um-arquivo-de-objeto).

## `debug-info`

Constrói metadados de debug para compile unit e subprogram com parâmetros,
anexa uma localização de debug e verifica e imprime o módulo. Usa os handles do
módulo `debug` de `DIBuilder`; veja [debug.md](debug.md) para o guia completo de
debug.

## `target-layout`

Inicializa targets, enumera o registro, consulta target, triple, CPU e features
do host, constrói `TargetData` a partir de uma string de layout e consulta
tamanho, alinhamento, tamanho de ponteiro, ordem de bytes e tipo intptr. Veja
[targets.md](targets.md) e [target_machine.md](target_machine.md).

## `pass-pipeline`

Constrói uma função que dobra sob otimização, mostra a IR antes da otimização,
cria uma `TargetMachine` a partir de `TargetMachineOptions`, executa
`PassPipelinePreset::O2` com `run_passes`, imprime a IR otimizada e verifica o
módulo depois que os passes invalidaram handles antigos. Veja
[passes.md](passes.md).

## `error-handling`

Exercita o contrato de erros de ponta a ponta: dispara erro de string com NUL,
operando de outro dono, falha de verificação, global obsoleto após remoção e
falha de emissão, corrige cada condição e verifica o módulo final. Usa helpers
com `&Error` para inspecionar o erro sem movê-lo. Veja [errors.md](errors.md)
para a tabela de tipos e as regras de recuperação.

## `jit-repl`

Interpreta cada argumento como expressão inteira com `+`, `-`, `*`,
literais inteiros sem unário e parênteses, constrói uma função LLVM nova por
expressão, adiciona ao mesmo engine `Jit` com dono, busca o símbolo gerado e o
chama com `call_i32`. Sem argumentos, avalia três expressões padrão
(`20 + 22`, `6 * 7`, `(10 - 4) * 7`) e imprime um resultado por linha seguido
de `jit-repl: executed 3 expression(s) with LLJIT`. Expressões inválidas falham
com erro tipado e status de saída 1. Veja [jit.md](jit.md) para o guia JIT e
[cookbook.md](cookbook.md#avaliar-expressoes-com-lljit) para a receita.

## Executar a suíte de aceitação

A suíte de aceitação executa cada pacote como subprocesso e verifica tanto o
status de saída quanto o marcador no stdout capturado:

```console
$ seal test --release --offline --color=never -j 1 examples_acceptance
```

Ela também faz parte da suíte completa
`seal test --release --offline --color=never -j 1` e de `seal task ci`. O
exemplo `kaleidoscope` grava o arquivo objeto em
`/tmp/sllvm-example-kaleidoscope.o`; ele não modifica o repositório.
