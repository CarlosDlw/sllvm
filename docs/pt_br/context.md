# Context

`Context` é dono de um contexto do LLVM. Todo objeto do LLVM que pertence a
esse contexto fica ligado a ele; o contexto é confinado a uma única thread e é
liberado exatamente uma vez quando o valor é descartado.

A API pública é Seal puro. Ela não expõe ponteiros raw, handles C nem blocos
`unsafe`, e toda operação falível retorna `Result<T, Error>`.

## Criando um contexto

`Context::new()` cria um contexto com as opções padrão:

```seal
let context = Context::new()?;
```

`Context::with_options(options)` aplica `ContextOptions` na criação:

```seal
let options = ContextOptions {
  discard_value_names: true,
  capture_diagnostics: true,
};
let context = Context::with_options(options)?;
```

`ContextOptions::new()` retorna os padrões: `discard_value_names = false` e
`capture_diagnostics = false`. A struct é `Copy`, `Clone`, `PartialEq` e `Eq`,
e os dois campos são públicos.

A criação do contexto retorna `ErrorKind::AllocationFailed` quando o contexto
ou seu buffer de diagnóstico não pode ser alocado. Se a criação do contexto
falhar depois que o buffer foi alocado, o buffer é liberado antes de retornar
o erro.

## Descartando nomes de valores

`set_discard_value_names(discard)` altera se o contexto descarta nomes de
valores. `should_discard_value_names()` informa a configuração atual. Descartar
nomes economiza memória e tempo; apenas nomes de valores globais continuam
disponíveis na IR impressa.

A configuração pertence a um contexto: alterar um contexto nunca altera outro.

```seal
context.set_discard_value_names(true);
assert(context.should_discard_value_names());
```

## Capturando diagnósticos

A captura de diagnósticos é opcional. Sem captura, o LLVM usa seu handler de
diagnóstico padrão. Ative com `enable_diagnostics()` ou com a opção
`capture_diagnostics`. `disable_diagnostics()` remove o callback e restaura o
handler padrão do LLVM; diagnósticos em buffer continuam disponíveis até serem
retirados ou limpos. Ativar ou desativar mais de uma vez é uma operação sem
efeito.

- `diagnostics_enabled()` informa se a captura está ativa.
- `diagnostic_count()` retorna a quantidade de diagnósticos em buffer.
- `take_diagnostics()` esvazia o buffer e retorna os valores na ordem de
  captura. Retorna `ErrorKind::AllocationFailed` se o vetor de resultado não
  puder ser alocado, mantendo o buffer intacto nesse caso.
- `clear_diagnostics()` descarta todos os diagnósticos em buffer.
- `discarded_diagnostic_count()` retorna a quantidade de diagnósticos que não
  puderam ser guardados porque uma cópia ou alocação de vetor falhou desde a
  criação do contexto.

```seal
context.enable_diagnostics();
let diagnostics = context.take_diagnostics()?;
```

Cada `Diagnostic` é dono da própria mensagem. `severity()` retorna um
`DiagnosticSeverity` (`Error`, `Warning`, `Remark`, `Note` ou `Unknown(u32)`) e
`message()` retorna um `*str` emprestado. `Diagnostic` e `DiagnosticSeverity`
implementam `Format<Human>` e `Format<Developer>`:

```text
warning: unused value
```

Uma mensagem de diagnóstico do LLVM é copiada para uma `String` do Seal e
liberada com `LLVMDisposeMessage` em todos os caminhos. Se a mensagem não for
UTF-8 válido, o diagnóstico guardado registra o erro explícito de conversão
`invalid UTF-8 at byte N` em vez de guardar texto corrompido. O callback nunca
entra em pânico através da fronteira C: falhas de alocação incrementam o
contador de descartados e deixam o contexto utilizável.

## Escopos de sincronização

`context.sync_scope_id(name)` mapeia um nome de escopo de sincronização para
seu id numérico local ao contexto e retorna `Result<u32, Error>`. O nome vazio
seleciona o escopo de sistema (id 1), `singlethread` seleciona o escopo de
thread única (id 0), e um nome específico de alvo como `agent` registra e
retorna um id local ao contexto acima de 1. Passe o id retornado para
`LoadOptions::sync_scope`, `StoreOptions::sync_scope`,
`AtomicCmpXchgOptions::sync_scope`, `Builder::build_fence` ou
`Builder::build_atomic_rmw`. Um byte zero interno retorna
`ErrorKind::NulInString` antes de chamar o LLVM.

## Ciclo de vida e segurança

`Context` é dono da entidade do LLVM e implementa `Drop`. Descartá-lo remove
primeiro o callback de diagnóstico, libera o contexto do LLVM uma vez e depois
libera os diagnósticos em buffer. Nenhum callback pode executar depois que o
buffer é liberado.

O contexto é confinado a uma única thread. O sllvm não mantém estado global
mutável. Wrappers futuros ligados ao contexto vão emprestar o contexto, para
que o sistema de regiões impeça usar um tipo, valor ou módulo depois que seu
contexto for descartado.
