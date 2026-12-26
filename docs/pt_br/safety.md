# Contrato de segurança

O sllvm expõe a API C do LLVM como Seal seguro. A camada privada `sllvm::ffi`
concentra toda declaração `extern "c"`, conversão de ponteiro raw e bloco
`unsafe`. Os módulos públicos expõem apenas tipos Seal seguros e retornam
`Result<T, Error>` em toda operação que pode falhar.

## Modelo de posse

- Objetos LLVM com dono (`Context`, `Module`, `DIBuilder`, `MemoryBuffer`,
  `TargetData`, `TargetMachine`, `TargetMachineOptions`, `PassBuilderOptions`,
  `Jit`, diagnósticos e outros valores com dono) liberam seu recurso LLVM com
  `Drop`.
- Handles emprestados (`Type`, `Function`, `Parameter`, `BasicBlock`, `Value`,
  views tipadas de valor, globais, `Comdat`, handles de metadados, handles de
  debug, views de instrução e `JitSymbol`) não têm dono e nunca liberam
  memória do LLVM. `JitSymbol` empresta seu engine com tempo de vida Seal; os
  demais handles emprestados são `Copy` e amarrados à região do dono.
- Regiões Seal amarram handles emprestados ao dono de origem. Um handle não
  pode viver mais que seu `Context`, `Module` ou `DIBuilder`.
- A biblioteca é confinada a uma única thread e não mantém estado global
  mutável. Não envie um valor LLVM com dono nem um handle emprestado para outra
  thread.
- Descartar um `Module` invalida todos os handles emprestados dele. Descarte
  valores com dono na ordem inversa da criação quando os tempos de vida forem
  relacionados.

## Épocas de handles e handles obsoletos

Objetos LLVM podem ser removidos ou substituídos por chamadas da API enquanto
handles antigos continuam copiáveis em registros Seal. Cada família mutável
mantém uma época interna, e todo acesso falível valida a época do handle antes
de chamar o LLVM:

- Módulos incrementam sua época quando funções, globais, aliases, IFuncs,
  comdats, metadados nomeados ou estado anexado são invalidados por remoção,
  clonagem, link, parsing, execução de passes ou emissão.
- Funções, parâmetros, valores de função, comdats, metadados nomeados, block
  addresses, blocos, instruções, globais, aliases, IFuncs, valores de metadados
  e handles de debug validam o objeto dono e o módulo antes do uso.

Um handle obsoleto retorna `ErrorKind::InvalidArgument` com uma mensagem
específica, como `function is no longer valid`, `parameter is no longer valid`,
`function value is no longer valid`, `comdat is no longer valid`,
`named metadata is no longer valid`, `basic block is no longer valid`,
`instruction is no longer valid`,
`global value is no longer valid` ou `value is no longer valid`.

Handles de outro módulo ou contexto retornam `ErrorKind::WrongOwner` com uma
mensagem que nomeia a divergência de dono, por exemplo
`function belongs to a different LLVM module` ou
`basic block belongs to a different LLVM module`.

## Acessores infalíveis

Um pequeno conjunto de acessores de `Function` faz parte da API pública estável
com retorno infalível: `is_declaration`, `is_definition`, `param_count`,
`basic_block_count`, `entry_block`, `last_basic_block` e
`basic_block_at`. Eles fazem a mesma checagem de época e entram em pânico com
uma mensagem de invariante documentada se o handle de função estiver obsoleto.
Use os métodos falíveis correspondentes quando um handle obsoleto for possível,
como `function.name()` ou os acessores de bloco que retornam `Result`.

## Fronteira de validação

Toda entrada externa é validada antes de chegar ao LLVM:

- Nomes, seções, nomes de arquivo fonte e assembly inline rejeitam bytes NUL
  embutidos com `ErrorKind::NulInString`.
- Larguras de tipo, valores de alinhamento, espaços de endereço, contagens de
  instruções e comprimentos de string são checados por faixa.
- Tipos de operandos, assinaturas de função, posição de terminadores, posição
  de inserção do builder e combinações de opções são verificados antes de
  construir IR.
- IR, bitcode, strings de layout e nomes de target malformados retornam erros
  tipados de parsing ou target, nunca asserções internas do LLVM.
- Operações que falham não deixam estado parcial no módulo quando a API
  documenta rollback (a configuração de módulo da target machine faz rollback
  em falha).
- A saída de arquivo usa arquivo temporário e rename atômico; nenhum arquivo
  parcial é observado após uma falha.

## Segurança da execução JIT

- `Jit` possui uma instância LLJIT e cada módulo, contexto LLVM privado e
  alocação de código gerado transferidos para ela. Dropar o engine libera
  módulos pendentes que nunca foram materializados e todo código JIT exatamente
  uma vez.
- `add_ir` e `add_bitcode` fazem parsing em um contexto novo, configuram o
  módulo com o triple de target e o data layout do JIT, o verificam e o
  transferem para um módulo thread-safe. O contexto e os diagnósticos do
  chamador não são tocados.
- `add_module` verifica o módulo fonte antes de copiar sua IR e consome o
  módulo por valor. O contexto do chamador permanece válido e independente.
- `add_object` consome o buffer de memória em todo caminho e linka o objeto
  pela camada de link de objetos do LLVM. Símbolos definidos por objeto não têm
  assinatura tipada observável: a busca informa `JitSignature::Unsupported` e
  helpers tipados os rejeitam. IR compilada pelo JIT ainda pode chamar símbolos
  de objeto usando a declaração da IR.
- Definições duplicadas conhecidas pelo engine são rejeitadas antes da chamada
  de adição do LLVM com `JitDuplicateSymbol`; o engine permanece inalterado.
  Duplicatas informadas pelo LLVM em objetos são classificadas pelo
  diagnóstico de erro consumido.
- `Jit::lookup` valida nomes não vazios e sem NUL, resolve pelo JITDylib
  principal e retorna um `JitSymbol` que empresta o engine. O empréstimo impede
  que o símbolo sobreviva ao engine ou seja usado durante uma operação mutável
  do engine, como adicionar outro módulo.
- Helpers de chamada tipados comparam a assinatura LLVM registrada e a
  convenção de chamada com a assinatura C exigida antes de converter o endereço
  executável em ponteiro de função C. Apenas assinaturas escalares de convenção
  padrão em `JitSignature` são chamáveis; funções variádicas e de convenção não
  padrão são registradas como `Unsupported` e rejeitadas. Uma divergência
  retorna `InvalidArgument` e nunca converte nem chama o endereço. Endereços
  executáveis e ponteiros raw de função nunca aparecem em assinatura pública.
- Chamadas tipadas assumem código JIT confiável que segue a ABI C e não faz
  unwind através do chamador Seal. O engine e os símbolos são confinados a uma
  única thread como o resto do sllvm.

## Fronteira FFI

A camada FFI é privada e auditada mecanicamente por
`python3 tools/ffi_audit.py` (também `seal task ffi_audit`). A auditoria compara
toda declaração privada `LLVM*` com os headers C do LLVM 23.1 instalados e a
biblioteca compartilhada `libLLVM`, procurando declarações ausentes,
divergências de tipo ou aridade de retorno/parâmetros, declarações duplicadas,
símbolos não resolvidos e declarações não usadas. O resultado esperado desta
release é 705 declarações, zero declarações ausentes, zero divergências de
tipo/aridade, zero duplicatas, zero símbolos não resolvidos e zero declarações
não usadas; duas declarações usadas apenas por testes (`LLVMCreateMessage` e
`LLVMCreateStringError`) são exercidas por testes unitários. A auditoria cobre
as declarações LLJIT/Orc, transferências de módulo thread-safe, link de
objetos, busca no pool de símbolos e wrappers de chamadas tipadas.

## Checagens dinâmicas

`tests/hardening.sl` exercita loops de estresse de ciclo de vida de donos,
módulos vazios e verificação repetida, larguras enormes e comprimentos zero,
nomes Unicode longos, retargeting e buffers malformados, e famílias de handles
obsoletos em funções, parâmetros, valores de função, comdats, metadados
nomeados, block addresses, blocos e instruções. `tests/jit.sl` e os testes
unitários privados `src/ffi/jit_tests.sl` exercitam criação de engine, entrega
de posse de módulo e objeto, símbolos duplicados e não resolvidos,
divergências de assinatura, round trip de bitcode, suporte de debug, guardas
de handle nulo e criação/drop repetidos do engine com módulos pendentes não
materializados. O Valgrind Memcheck reporta zero erros e zero vazamentos
definitivos ou indiretos para cada teste de `tests/hardening.sl`, `tests/jit.sl`
e `tests/examples_acceptance.sl`.

## Recuperação de erros

Erros são valores, não término do processo. O chamador pode corrigir a entrada,
descartar um handle obsoleto, recriar um módulo ou posição do builder e tentar
de novo. O pacote `examples/error-handling` demonstra recuperação de nome com
NUL, operando de outro dono, falha de verificação, global obsoleto e falha de
emissão, e depois verifica o módulo corrigido novamente. `tests/jit.sl`
demonstra recuperação JIT de IR ou bitcode inválidos, símbolos duplicados,
busca não resolvida e divergências de assinatura tipada sem deixar o engine em
estado quebrado. Veja [errors.md](errors.md) para a referência de tipos de
erro, [jit.md](jit.md) para o contrato JIT e [architecture.md](architecture.md)
para as fronteiras de camada.
