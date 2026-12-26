# Compatibilidade e versionamento

## Linha de base do LLVM

O sllvm tem como alvo a API C do LLVM 23.1. A feature padrão do pacote é
`llvm_23_1`, que seleciona as declarações do LLVM 23.1. Em tempo de execução:

- `llvm_version()` informa a versão do `libLLVM` carregado.
- `is_supported_version()` e `require_supported_version()` comparam a versão
  carregada com as constantes de linha de base `SUPPORTED_LLVM_MAJOR` (23) e
  `SUPPORTED_LLVM_MINOR` (1).
- `initialize_native_targets()` e `targets::initialize_native()` validam que o
  backend do host existe antes de começar o trabalho de target machine.

A biblioteca liga contra o `libLLVM` compartilhado do host e lê headers
`llvm-c` em tempo de build/auditoria; ela não empacota o LLVM. Geração de código
nativo está disponível pela emissão de target machine e, no módulo `jit`, pelo
engine de execução ORC/LLJIT in-process do mesmo LLVM 23.1.

## Toolchain e plataforma

- Seal 0.1 (`seal` e `sealc`) com edição 2026, conforme declarado no manifesto
  do pacote.
- Headers da API C do LLVM 23.1 e `libLLVM` compartilhado instalados no host.
- Semântica POSIX de arquivo e rename atômico para `write_file_atomic` e saída
  atômica de target.
- O JIT usa o suporte de memória executável do processo host (testado em Linux
  x86_64 com o target host do LLVM) e exige um target registrado no LLVM;
  execução JIT cross-target depende de o backend do host suportar código
  in-process para aquele target.
- A API pública é confinada a uma única thread e não tem estado global mutável.
- A tarefa de auditoria FFI precisa de Python 3, `clang`, `nm` e `llvm-config`
  (ou headers `llvm-c` e `libLLVM` descobríveis).
- Os testes de aceitação dos exemplos invocam `seal run` e portanto precisam
  de `seal` no `PATH`.

## Comportamento suportado

A superfície suportada é o snapshot da API pública em
[`api/sllvm-api.json`](../api/sllvm-api.json). Ele inclui a fachada raiz e os
módulos públicos `sllvm`, `sllvm::error`, `sllvm::support`, `sllvm::targets`,
`sllvm::target_machine`, `sllvm::passes`, `sllvm::jit`, `sllvm::context`,
`sllvm::types`, `sllvm::modules`, `sllvm::functions`, `sllvm::blocks`,
`sllvm::values`, `sllvm::builder`, `sllvm::metadata`, `sllvm::debug`,
`sllvm::enums`, `sllvm::globals`, `sllvm::attributes` e `sllvm::io`.

O snapshot é gerado com:

```console
$ seal api --project . --json > /tmp/sllvm-api.json
$ diff -u api/sllvm-api.json /tmp/sllvm-api.json
```

O snapshot não contém ponteiros raw, `unsafe` nem declarações públicas da
camada FFI privada; a entrada do módulo `ffi` aparece como não exposta e sem
itens. O comportamento coberto pelo snapshot inclui:

- regras de tempo de vida com dono/emprestado e invalidação por época de
  handles obsoletos;
- erros `Result` tipados com valores estáveis de `ErrorKind` e mensagens de
  diagnóstico do LLVM copiadas quando disponíveis;
- todas as operações de target, data layout, target machine, emissão de
  objeto/assembly e New Pass Manager;
- metadados, informação de debug, globais, atributos, constantes, assembly
  inline, block addresses, entrada/saída de módulo, clonagem e link;
- comportamento do LLVM 23 para `PassPipelinePreset::Os` e `Oz` (atributos
  `optsize`/`minsize`), rollback de configuração de módulo e invalidação de
  handles após passes e após emissão;
- engines LLJIT com dono no host ou em uma `TargetMachine` existente, entrega
  verificada de IR/bitcode/módulo/objeto, detecção de símbolos duplicados,
  busca no JITDylib principal, checagens de `JitSignature` registrada para 10
  formatos C ABI escalares, suporte opcional de debug JIT e tipos de erro JIT
  tipados.

## Política de compatibilidade

- Adições à API pública são retrocompatíveis dentro de uma release menor.
- Assinaturas públicas existentes e tipos de erro observáveis não mudam sem uma
  quebra de compatibilidade documentada e um novo snapshot de API.
- Comportamento dependente de internals do LLVM é documentado na fronteira
  pública: versões não suportadas do LLVM falham via
  `require_supported_version()` ou pelo erro tipado de compatibilidade das
  operações de target machine.
- Execução JIT usa a API C experimental Orc/LLJIT do LLVM 23.1. A superfície
  suportada é o módulo seguro `sllvm::jit`: `Jit` com dono, entrega verificada
de entrada, buscas tipadas para assinaturas C escalares e link de objetos.
  Símbolos definidos por objeto intencionalmente não têm assinatura tipada e
  resolvem como `JitSignature::Unsupported`; endereços executáveis raw e
  chamadas de ponteiro de função C arbitrárias ficam fora da API segura.
  `Target::has_jit()` continua informando a capacidade do backend
  independentemente deste módulo.

## Tarefas de CI

O manifesto define tarefas reproduzíveis:

```console
$ seal task ci          # check, build, testes, docs, saída de API, auditoria FFI
$ seal task examples    # executa todos os pacotes de exemplo independentes
$ seal task ffi_audit   # audita protótipos e símbolos FFI privados
```

Os passos de tarefa rodam no sandbox de tarefas do Seal com ambiente vazio
mais os valores declarados, portanto o manifesto define explicitamente `PATH`
como `/usr/local/bin:/usr/bin:/bin` em cada passo. Se o Seal estiver instalado
em outro diretório, adicione esse diretório aos valores de `PATH` dos passos.

A tarefa `ci` executa, nesta ordem: `seal check --release --offline --color=never`,
`seal build --release --offline --color=never`,
`seal test --release --offline --color=never -j 1`,
`seal doc --project . --format json`, `seal api --project . --json` e
`python3 tools/ffi_audit.py`. Um pipeline de CI também deve executar
`seal verify-repro` e comparar artefatos gerados de execuções repetidas. Os
alvos focados de hardening e aceitação de exemplos estão disponíveis com:

```console
$ seal test --release --offline --color=never -j 1 hardening
$ seal test --release --offline --color=never -j 1 examples_acceptance
```

O Valgrind Memcheck faz parte da verificação de release, não da tarefa `ci`.
Os binários testados são `seal/target/release/hardening`,
`seal/target/release/jit`, `seal/target/release/unit` e
`seal/target/release/examples_acceptance`; execute cada teste com
`--run <test-name>` sob `valgrind --leak-check=full`, conforme registrado em
[safety.md](safety.md).

## Checklist de mudança incompatível

Antes de mudar uma assinatura pública, tipo, variante de enum ou mensagem de
erro:

1. Atualize a implementação, os testes e os dois diretórios de documentação.
2. Regenere e revise `api/sllvm-api.json`.
3. Confirme que a auditoria FFI continua reportando zero falhas.
4. Execute o gate de release, as checagens Valgrind focadas, os testes de
   aceitação dos exemplos e `seal verify-repro`.
