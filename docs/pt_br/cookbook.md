# Cookbook

As receitas abaixo são implementadas como pacotes testados em `examples/`.
`tests/examples_acceptance.sl` compila e executa cada pacote em modo release a
partir da raiz do repositório e verifica seu status de saída e marcador de
saída. As receitas apontam para o código testado em vez de duplicar código que
poderia divergir da API.

Execute um exemplo com:

```console
$ seal run -p <package> --release --offline --color=never
```

Ou execute todos os exemplos com:

```console
$ seal task examples
```

## Construir e verificar um módulo

Referência: [`examples/minimal-ir/src/main.sl`](../../examples/minimal-ir/src/main.sl)

Passos mostrados pelo exemplo testado:

1. Crie um `Context` e um `Module` com dono desse contexto.
2. Obtenha o tipo `i32` do contexto e monte um tipo de função sem parâmetros.
3. Adicione a função e anexe um bloco básico `entry`.
4. Crie um `Builder`, posicione-o no fim de `entry` e construa uma constante
   inteira e `ret`.
5. Chame `module.verify()` e imprima a IR do módulo com
   `module.print_to_string()`.
6. Verifique se a IR retornada contém a função e a constante esperadas.

O exemplo imprime `minimal-ir: answer returns i32 42`. Use esta receita como
esqueleto inicial para produtores de IR; a receita de tratamento de erros mostra
como inspecionar falhas de cada passo.

## Compilar uma expressão para um arquivo de objeto

Referência: [`examples/kaleidoscope/src/main.sl`](../../examples/kaleidoscope/src/main.sl)

O compilador estilo Kaleidoscope testado demonstra um pipeline pequeno completo:

1. Faça o lexer de caracteres e transforme tokens em uma AST em arena.
2. Emita IR do LLVM recursivamente: literais numéricos viram constantes
   `double` e expressões binárias constroem aritmética de ponto flutuante no
   bloco atual.
3. Configure uma `TargetMachine` com `TargetMachineOptions`, registre triple e
   data layout no módulo e execute `PassPipelinePreset::O2` com `run_passes`.
4. Depois da execução dos passes, readquira handles por nome em vez de reutilizar
   handles obsoletos de antes dos passes.
5. Chame `module.verify()` e emita um objeto nativo para
   `/tmp/sllvm-example-kaleidoscope.o` com `CodeGenFileType::ObjectFile`.

O exemplo imprime a IR otimizada e
`kaleidoscope: emitted native object to /tmp/sllvm-example-kaleidoscope.o`.
Use loops `while true` com retorno `Result::Err` final no Seal onde um resultado
tipado é exigido; o Seal não tem a palavra-chave `loop`.

## Anexar informação de debug

Referência: [`examples/debug-info/src/main.sl`](../../examples/debug-info/src/main.sl)

O exemplo de debug testado mostra o caminho mais curto para um módulo
verificado com metadados DWARF:

1. Crie um `DIBuilder` a partir do módulo.
2. Construa um `DIFile` e um `DICompileUnit` com linguagem, arquivo, produtor e
   flags de otimização.
3. Construa um tipo de sub-rotina e um `DISubprogram` para a função, depois
   anexe-o.
4. Crie localizações de debug e anexe-as às instruções construídas pelo
   builder.
5. Finalize o builder e chame `module.verify()`; imprima a IR e verifique os
   marcadores `!DICompileUnit` e `!DISubprogram`.

O exemplo imprime
`debug-info: attached DWARF compile unit and subprogram`. Veja
[debug.md](debug.md) para todos os handles de tipos e escopos de debug.

## Inspecionar targets e data layout

Referência: [`examples/target-layout/src/main.sl`](../../examples/target-layout/src/main.sl)

O exemplo de target testado cobre a superfície de descoberta de targets:

1. Chame `initialize_targets()` e `initialize_native_targets()`.
2. Enumere targets com `Target::target_count()` / `Target::target_at()` e
   consulte target, triple, CPU e features do host.
3. Crie um `TargetData` a partir de uma string de layout e consulte tamanho,
   alinhamento ABI, tamanho de ponteiro, ordem de bytes e o tipo intptr padrão de
   um `Context`.
4. Imprima o triple normalizado, propriedades do layout e a grafia do intptr.

O exemplo imprime `target-layout: default intptr type is i64` no host 64-bit
atual. Use `targets::normalize_triple()` ao consumir triples fornecidos pelo
usuário.

## Otimizar com um pipeline de passes

Referência: [`examples/pass-pipeline/src/main.sl`](../../examples/pass-pipeline/src/main.sl)

O exemplo de passes testado mostra:

1. Construir e verificar um módulo contendo uma função dobrável.
2. Capturar `module.print_to_string()` antes da otimização.
3. Criar uma `TargetMachine`, configurar o módulo para ela e executar um
   pipeline validado com `PassBuilderOptions` e `PassPipelinePreset::O2`.
4. Depois que a execução dos passes invalida handles de antes da execução,
   verificar o módulo e readquirir valores por nome para imprimir a IR otimizada.
5. Confirmar que a IR otimizada continua válida e mantém a função `fold_me`.

O exemplo imprime a IR antes/depois e
`pass-pipeline: O2 kept a valid fold_me function`. Para presets de tamanho,
`Os` e `Oz` usam os atributos `optsize`/`minsize` do LLVM 23 tratados por
`run_passes`.

## Tratar erros e recuperar

Referência: [`examples/error-handling/src/main.sl`](../../examples/error-handling/src/main.sl)

O exemplo de erro testado demonstra o contrato de recuperação:

1. Dispare `NulInString` com um byte zero embutido, verifique o tipo e o offset
   da mensagem e tente de novo com um nome válido.
2. Dispare `WrongOwner` usando um operando de outro módulo, substitua-o por um
   operando do módulo de destino e reconstrua a instrução.
3. Dispare `VerifyFailed` omitindo um terminador, adicione um `ret` e verifique
   novamente.
4. Remova um global e observe `InvalidArgument` com
   `global value is no longer valid`; readquira um global vivo.
5. Dispare `EmitFailed` com uma configuração de target/emissão incompatível,
   corrija a configuração, emita de novo e verifique o módulo recuperado.

O exemplo imprime `error-handling: recovered module still verifies`. Use
funções auxiliares com `&Error` ao inspecionar um erro e passá-lo adiante,
porque `Error` não é `Copy`. Veja [errors.md](errors.md) para todos os
`ErrorKind` e a estabilidade das mensagens.

## Avaliar expressões com LLJIT

Referência: [`examples/jit-repl/src/main.sl`](../../examples/jit-repl/src/main.sl)

Use `Jit` quando o módulo ou a expressão precisa rodar no processo atual em vez
de ser emitido para disco:

1. Construa e verifique a função em um `Context` e `Module` normais, ou prepare
   IR textual ou bitcode.
2. Crie `let mut jit = Jit::new_host()?;` (ou `Jit::new(machine)` para consumir
   uma `TargetMachine` configurada) e chame `jit.add_module(module)?`,
   `jit.add_ir(&text)?`, `jit.add_bitcode(bytes)?` ou `jit.add_object(buffer)?`.
   Definições duplicadas falham com `JitDuplicateSymbol` antes de adicionar um
   objeto ou módulo.
3. Resolva o ponto de entrada com `let symbol = jit.lookup("main")?;` e chame o
   helper tipado correspondente, como `symbol.call_i32()?` ou
   `symbol.call_i64_with_two(a, b)?`. Uma divergência de assinatura retorna
   `InvalidArgument` antes de qualquer chamada de função.
4. Mantenha empréstimos de símbolo mais curtos que operações mutáveis do
   engine; chame `drop(symbol)` antes de adicionar mais código. Dropar `Jit`
   libera todo código JIT e módulos pendentes.

O exemplo REPL compila uma expressão por módulo, mantém todos os módulos em um
engine e imprime cada resultado:

```console
$ seal run -p jit-repl --release --offline --color=never -- "7 * 6" "100 - 58"
42
42
jit-repl: executed 2 expression(s) with LLJIT
```

Veja [jit.md](jit.md) para todas as `JitSignature` suportadas, regras de link
de objetos, suporte de debug e mensagens de erro.

## Guia de seleção de receitas

| Objetivo | Comece por | Módulos principais |
|----------|------------|--------------------|
| Primeiro módulo e IR verificada | `minimal-ir` | `context`, `modules`, `types`, `builder` |
| Compilador de expressões de ponta a ponta | `kaleidoscope` | `builder`, `passes`, `target_machine`, `io` |
| Metadados de debug DWARF | `debug-info` | `debug`, `modules` |
| Consultas de target e layout | `target-layout` | `targets`, `context`, `types` |
| Otimização e invalidação pós-passe | `pass-pipeline` | `passes`, `target_machine`, `modules` |
| Validação e recuperação | `error-handling` | `error`, `globals`, `builder`, `target_machine` |
| Execução JIT in-process e REPL | `jit-repl` | `jit`, `builder`, `modules`, `types` |
| Parsing, clonagem e link de módulos | Guias existentes | [modules.md](modules.md) |
| Atributos e metadados | Guias existentes | [attributes.md](attributes.md), [metadata.md](metadata.md) |
