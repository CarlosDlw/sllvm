# Referência de erros

Toda operação falível do sllvm retorna `Result<T, Error>`. `Error` carrega um
`ErrorKind` estável e uma mensagem de diagnóstico opcional com dono Seal. As
mensagens são copiadas de diagnósticos do LLVM ou produzidas pela validação do
sllvm, portanto não emprestam do LLVM depois que o erro é criado.

`Error` implementa formatação humana e de desenvolvedor e o trait padrão
`std::error::Error`. `error.kind()`, `error.message()` e `error.is(kind)`
inspecionam o erro sem consumi-lo; verifique o tipo antes de mover o erro para
um `Result::Err` ou outro dono.

## Tipos de erro

| Tipo | Significado | Causa típica |
|------|-------------|--------------|
| `NulInString` | Uma string Seal passada para C tinha byte zero interno. | Nome de função, bloco, global, seção, arquivo ou assembly inline contendo `\0`. |
| `InvalidUtf8` | Bytes retornados pelo LLVM não eram UTF-8 válido. | IR impressa ou bytes de diagnóstico com codificação inválida. |
| `NullHandle` | Um objeto vivo obrigatório era nulo. | Validação FFI interna de objeto LLVM ausente. |
| `InvalidArgument` | Um argumento violou uma pré-condição documentada. | Handle obsoleto, alinhamento inválido, comprimento zero onde positivo é exigido, largura não suportada, posição inválida de terminador, combinação inválida de enum/propriedade, buffer malformado. |
| `WrongOwner` | Um handle pertence a outro contexto, módulo ou função. | Operandos de outro módulo, inserção de bloco em função estrangeira, uso de tipo ou metadado de outro contexto. |
| `VerifyFailed` | O verificador do LLVM rejeitou um módulo ou função. | Terminador ausente, divergência de tipo, estrutura de instrução inválida. |
| `EmitFailed` | A emissão de código nativo falhou. | Falha de compatibilidade de target, estado inválido da target machine, erro de codegen. |
| `IoFailed` | Uma leitura ou escrita de arquivo falhou. | Arquivo ausente, erro de permissão, falha de escrita atômica. |
| `LinkFailed` | O link de um módulo fonte em um destino falhou. | Símbolo duplicado ou conflito de link. |
| `PassPipelineFailed` | Um pipeline de passes não pôde ser interpretado ou executado. | String de pipeline inválida, erro do pass manager, falha de verificação pós-passe. |
| `UnsupportedVersion` | O LLVM carregado não é compatível com este build. | `require_supported_version()` em `libLLVM` não suportado. |
| `LlvmMessage` | Uma operação do LLVM reportou uma mensagem de erro. | Falha genérica da API C do LLVM sem tipo mais específico. |
| `JitFailed` | Uma operação de engine ou JIT do LLVM falhou. | Criação do LLJIT, transferência de módulo thread-safe, link de objeto, suporte de debug ou outra falha JIT do LLVM. |
| `JitLookupFailed` | Um símbolo JIT não pôde ser resolvido. | Símbolo ausente no JITDylib principal ou endereço executável resolvido nulo. |
| `JitDuplicateSymbol` | Uma definição JIT duplicou um símbolo existente. | Adicionar módulo, IR, bitcode ou objeto que define um símbolo já definido. |
| `AllocationFailed` | Uma alocação Seal não pôde ser concluída. | Falta de memória ou falha de alocação. |

Os nomes de desenvolvedor coincidem com os nomes das variantes;
`error.kind().name()` os retorna. `Error` formata como `Kind: message` para
humanos e como `Error { kind: Kind, message: Some("...") }` (ou
`message: None`) para desenvolvedores.

## Validação e mensagens de handles obsoletos

As mensagens são estáveis o suficiente para diagnósticos e testes. Mensagens
observadas com frequência incluem:

- Entrada com NUL: `interior zero byte at position N` (o offset do primeiro
  byte zero), com `ErrorKind::NulInString`.
- Dono errado: `function belongs to a different LLVM module`,
  `value belongs to a different LLVM module`,
  `basic block belongs to a different LLVM module`,
  `basic block does not belong to function`,
  `type belongs to a different LLVM context`,
  `metadata belongs to a different LLVM context`.
- Handles obsoletos: `function is no longer valid`,
  `parameter is no longer valid`, `function value is no longer valid`,
  `comdat is no longer valid`, `named metadata is no longer valid`,
  `basic block is no longer valid`, `instruction is no longer valid`,
  `global value is no longer valid`, `value is no longer valid`.
- Estado do builder: `builder insertion position is no longer valid`.
- Verificação: o texto do verificador do LLVM é copiado para a mensagem.
- Pipelines de passes: `PassPipelineFailed` com o diagnóstico de parsing ou
  execução.
- Link: `LinkFailed` com o diagnóstico do conflito.
- Validação JIT: `symbol name must not be empty` e
  `bitcode buffer must not be empty` com `InvalidArgument`; definições
  duplicadas informam `symbol '<name>' is already defined in this JIT` com
  `JitDuplicateSymbol`; divergências de chamada tipada informam
  `symbol '<name>' has JIT signature <actual>, but <helper> requires <expected>`
  ou a forma de assinatura não suportada com `InvalidArgument`; busca não
  resolvida informa o diagnóstico copiado do LLVM com `JitLookupFailed`.

Acessores infalíveis de `Function` podem entrar em pânico com
`function is no longer valid` quando chamados em um handle obsoleto; veja
[safety.md](safety.md) para a lista e as alternativas falíveis.

## Padrão de recuperação

Erros são valores recuperáveis. O chamador pode verificar o tipo, corrigir a
entrada ou reconstruir o estado obsoleto e repetir a operação:

1. Rejeite ou sanitize bytes NUL antes de repetir a atualização de nome ou
   seção.
2. Substitua um operando de outro módulo/contexto por um valor criado no
   módulo/contexto de destino, ou instale uma posição nova do builder.
3. Recrie ou corrija a IR após `VerifyFailed` e chame `module.verify()`
   novamente.
4. Descarte handles obsoletos depois de remoção, clonagem, link, parsing,
   passes ou emissão, e os readquira por nome ou reconstruindo a consulta.
5. Em falha de configuração de módulo da target machine, a configuração do
   módulo faz rollback antes de o erro retornar, permitindo aplicar uma
   configuração corrigida de novo.
6. Em falha de escrita atômica ou emissão, corrija o destino ou a
   compatibilidade do target e tente novamente; o caminho atômico não deixa
   arquivo parcial.
7. Em falhas JIT, corrija a entrada de IR, bitcode ou objeto inválida antes de
   adicioná-la de novo; um símbolo duplicado deixa o engine inalterado, e uma
   busca não resolvida ou divergência de assinatura pode ser repetida depois de
   adicionar a entrada ausente ou chamar o helper tipado correspondente.

O pacote testado `examples/error-handling` implementa esse padrão de ponta a
ponta. Ele dispara `NulInString`, `WrongOwner`, `VerifyFailed`, um erro de
global obsoleto (`InvalidArgument` com `global value is no longer valid`) e
`EmitFailed`, corrige cada condição e verifica o módulo novamente. Seu teste de
aceitação executa via
`seal run -p error-handling --release --offline --color=never` a partir da raiz
do repositório.

## Captura de diagnósticos do LLVM

`ContextOptions` e a captura opcional de diagnósticos de `Context` são expostos
por `Diagnostic` e `DiagnosticSeverity`. Um diagnóstico capturado é texto Seal
com dono e permanece válido depois que a chamada ao LLVM retorna. Erros que
copiam texto do LLVM usam a mesma representação com dono.
