# Arquitetura do sllvm

## Propósito

O sllvm permite que programas Seal construam e processem IR do LLVM sem tocar
na ABI C do LLVM. Os usuários alvo são compiladores: um front end cria tipos,
funções, globais e instruções pela API segura, executa o pipeline de otimização
e emite arquivos objeto, assembly ou bitcode.

## Camadas

A biblioteca tem três camadas. As dependências apontam apenas para baixo.

```text
código Seal consumidor
  -> API pública segura
     -> helpers internos seguros (conversão, validação, mapeamento de erro)
        -> módulo FFI privado (extern "c", tipos opacos, ponteiros raw, unsafe)
           -> API C do LLVM do sistema (libLLVM)
```

### API pública segura

A API pública é Seal puro:

- structs e enums nomeados, não handles C nem flags inteiras;
- referências `*T` e `*mut T` com regiões inferidas ou escritas;
- `*str` / `String` para texto, `*[u8]` / `Vec<u8>` para bytes, `*Path` para
  caminhos;
- `Option` para objetos ausentes e `Result<T, Error>` para operações falíveis;
- `Drop` em wrappers com dono e `Copy` em handles emprestados sem dono;
- nenhum `*raw`, nenhum tipo escalar C, nenhum tipo FFI opaco e nenhum
  `unsafe` exigido dos chamadores.

Os conceitos do LLVM mantêm seus nomes (`Context`, `Module`, `Builder`, `Type`,
`Function`, `BasicBlock`, `TargetMachine`, entre outros). Nomes e funções
específicos de C não vazam para esta camada.

Os módulos públicos atuais são `sllvm` (fachada raiz e reexports),
`sllvm::error`, `sllvm::support` e `sllvm::targets`.

### Helpers internos seguros

Esta camada converte valores Seal para valores FFI e vice-versa. Na fundação
atual ela:

- converte `*str` / `String` para buffers terminados em NUL e rejeita bytes NUL
  internos com um erro tipado que carrega o deslocamento do byte;
- copia strings C com dono do LLVM para valores `String` do Seal e libera o
  original com o disposer correspondente do LLVM;
- envolve referências de erro do LLVM e mensagens `char *` em valores `Error`,
  consumindo a referência de erro do LLVM;
- rejeita handles nulos e mapeia falhas de alocação para erros tipados;
- valida a versão do LLVM em tempo de execução contra a linha de base do build.

### Camada FFI privada

O módulo `ffi` é interno e não é exposto pela API do pacote. Ele contém:

- protótipos `extern "c"` para funções da API C do LLVM, agrupados por assunto;
- um `extern type` opaco por handle opaco do LLVM, para que handles diferentes
  não sejam misturados por acidente;
- grafia exata dos escalares C (`c_uint`, `c_int`, `c_char`, `size_t`);
- toda conversão de ponteiro raw e todo bloco `unsafe`.

Seus arquivos são:

| Caminho | Responsabilidade |
|---------|------------------|
| `ffi/handles.sl` | Handles opacos `extern type` e aliases de escalares C. |
| `ffi/core.sl` | Declarações C do LLVM 23.1 e a diretiva `link "LLVM"`. |
| `ffi/init.sl` | Declarações dos inicializadores do registro de targets para todos os backends da `libLLVM`. |
| `ffi/raw.sl` | Wrappers internos seguros para as chamadas unsafe de versão e inicialização. |
| `ffi/strings.sl` | Conversão de strings C, tratamento de UTF-8, referências de erro e mensagens do LLVM com dono. |
| `ffi/target.sl` | Busca de target e conversão do nome do target. |
| `ffi/memory_buffer.sl` | Wrapper `RawMemoryBuffer` com dono e `Drop`. |
| `ffi/tests.sl` | Testes unitários da camada FFI privada. |

Todo bloco `unsafe` documenta seu invariante: não nulo, dono vivo, inicializado
e argumentos corretos para a ABI.

## Fundação implementada

| Módulo | Itens públicos |
|--------|----------------|
| `root` | Reexporta `Error`, `ErrorKind`, `LlvmVersion`, `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, `is_supported_version`, `llvm_version`, `require_supported_version` e `initialize_targets`. |
| `error` | `ErrorKind` com `NulInString`, `InvalidUtf8`, `NullHandle`, `InvalidArgument`, `WrongOwner`, `VerifyFailed`, `EmitFailed`, `PassPipelineFailed`, `UnsupportedVersion`, `LlvmMessage` e `AllocationFailed`; `Error` com `new`, `with_message`, `kind`, `message` e `is`; `ErrorKind::name`. |
| `support` | `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, `LlvmVersion`, `llvm_version`, `is_supported_version` e `require_supported_version`. |
| `targets` | `initialize`, retornando `Result<(), Error>`. |

`ErrorKind` implementa `Copy`, `Clone`, `PartialEq`, `Eq`, `Format<Human>` e
`Format<Developer>`. `Error` implementa `Format<Human>`, `Format<Developer>` e
`std::error::Error`. `LlvmVersion` tem os campos públicos `major`, `minor` e
`patch` e implementa `Copy`, `Clone`, `PartialEq`, `Eq`, `Format<Human>` e
`Format<Developer>`.

Todas as declarações FFI sensíveis à versão são controladas pela feature
padrão `llvm_23_1`.

## Modelo de erros

Toda operação falível retorna `Result<T, Error>`. `Error` armazena um
`ErrorKind` e uma mensagem de diagnóstico `Option<String>` com dono do Seal. A
mensagem é copiada de qualquer texto de diagnóstico do LLVM, então um `Error`
nunca empresta do LLVM depois de criado.

- `Error::new(kind)` cria um erro sem mensagem.
- `Error::with_message(kind, message)` copia a mensagem; se a cópia não puder
  ser alocada, o resultado é `AllocationFailed` sem mensagem.
- `Error::kind()` retorna o tipo estável, `Error::message()` retorna
  `Option<*str>` emprestado do erro e `Error::is(kind)` testa o tipo.
- `Format<Human>` imprime `Kind` ou `Kind: message`; `Format<Developer>` imprime
  a forma estruturada `Error { kind: ..., message: ... }`.
- `ErrorKind::name()` retorna o nome estável do tipo voltado ao desenvolvedor.

Conversões de string C rejeitam um NUL interno com `NulInString` e a mensagem
`interior zero byte at position N`. UTF-8 inválido vindo do C retorna
`InvalidUtf8` com a mensagem `invalid UTF-8 at byte N`. Uma string C nula ou
uma referência de erro LLVM nula retorna `NullHandle`. Uma referência de erro
do LLVM vira `LlvmMessage` com sua mensagem copiada; uma falha de busca de
target vira `InvalidArgument` com a mensagem copiada do LLVM quando existe.

Erros do chamador nunca viram comportamento indefinido, asserções do LLVM ou
fallbacks silenciosos. Os métodos públicos desta fundação retornam erros para
entrada inválida e não entram em pânico em falhas recuperáveis pelo chamador.

## Regras de memória

Alocações do LLVM e alocações do Seal são contratos separados:

- strings Seal só cruzam para C por meio de um `CString` criado com
  `CString::try_new`; memória Seal nunca é liberada pelo C;
- mensagens C com dono do LLVM são envolvidas imediatamente em um
  `OwnedMessage` interno, para que o disposer correspondente
  (`LLVMDisposeMessage` ou `LLVMDisposeErrorMessage`) rode exatamente uma vez
  em sucesso e em todos os caminhos de erro;
- `LLVMGetErrorMessage` consome a referência de erro do LLVM e devolve uma
  mensagem com dono que é copiada antes da liberação;
- buffers de memória do LLVM são mantidos pelo dono privado `RawMemoryBuffer`,
  que os libera com `LLVMDisposeMemoryBuffer` no drop; os chamadores recebem
  um `Vec<u8>` copiado;
- falhas de alocação nas conversões Seal são mapeadas para `AllocationFailed`;
- strings C vazias e buffers de memória vazios são válidos; bytes NUL internos
  são rejeitados antes de chegar ao LLVM.

## Versão, link e inicialização de targets do LLVM

A linha de base suportada é o LLVM 23.1 (`SUPPORTED_LLVM_MAJOR = 23`,
`SUPPORTED_LLVM_MINOR = 1`). `llvm_version()` chama `LLVMGetVersion` em tempo
de chamada e informa a versão da biblioteca carregada; não é uma constante de
tempo de compilação. `is_supported_version` aceita a versão principal e a
secundária da linha de base com qualquer número de patch.
`require_supported_version` retorna `ErrorKind::UnsupportedVersion` caso
contrário, com a mensagem
`unsupported LLVM version X.Y.Z; sllvm requires 23.1`.

A feature padrão `llvm_23_1` seleciona as declarações FFI sensíveis à versão
nos módulos privados `ffi`. A biblioteca nativa é solicitada com `link "LLVM"`
dentro do bloco `extern "c"` privado. Os testes de integração de consumidor em
`tests/foundation.sl` compilam, linkam e executam com a `libLLVM` do host e sem
flags extras de linker; eles também verificam que a versão em tempo de execução
coincide com a linha de base.

`targets::initialize()` (reexportado como `initialize_targets()`) valida a
versão em tempo de execução e então chama os inicializadores idempotentes de
target do LLVM para todos os backends compilados na `libLLVM` linkada:
informações de target, target, target MC, asm printer e asm parser quando o
backend fornece. É seguro chamar mais de uma vez. A inicialização altera estado
global do processo no LLVM e é documentada como confinada a uma única thread; o
sllvm não mantém estado global mutável próprio.

## Modelo de segurança

- Assinaturas, campos e aliases de tipo públicos não contêm ponteiros raw,
  tipos escalares C, handles opacos do LLVM nem `unsafe`.
- O snapshot da API pública expõe `root`, `error`, `support` e `targets`; `ffi`
  aparece nos metadados como não exposto e não tem itens públicos.
- `LlvmVersion` é um tipo de valor `Copy`; `Error` é dono da cópia da mensagem.
- Mensagens e buffers de memória com dono do LLVM são possuídos e liberados por
  wrappers privados, nunca pelos chamadores.
- Handles nulos são rejeitados antes da desreferência, bytes NUL são rejeitados
  antes da conversão para C e UTF-8 inválido vira um erro tipado.
- Wrappers futuros do LLVM preservarão estas regras: wrappers com dono usam
  `Drop`, handles emprestados são `Copy` e regiões do Seal impedem uso depois
  que o dono é liberado.

## Concorrência

O Seal ainda não tem threads nem atômicos na versão atual da linguagem. O sllvm
não mantém estado global mutável e confina cada contexto e módulo a uma thread.
A inicialização de targets é idempotente e documentada. O contrato será
revisado com confinamento em tempo de compilação quando o Seal ganhar suporte
a threads.

## Política de documentação

Toda feature concluída é documentada em `docs/en/` e `docs/pt_br/` na mesma
mudança, com estrutura e fatos idênticos. Itens públicos carregam doc comments,
e exemplos são compilados ou testados para que a documentação não divirja da
implementação.
