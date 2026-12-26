# Execução JIT

O módulo `sllvm::jit` fornece uma camada de execução LLJIT segura e com dono. Ela
é opcional para compiladores AOT: um programa pode construir IR, otimizá-la,
emitir um objeto ou assembly, ou entregar a mesma IR verificada a `Jit` e
chamar o resultado no próprio processo. A API pública nunca expõe ponteiros raw
ou handles C opacos e nunca exige `unsafe`.

`Jit` possui uma instância LLJIT, cada módulo e contexto LLVM transferido para
ela e todo o código gerado pelo JIT. `JitSymbol` empresta seu engine, então o
compilador impede que um símbolo lembrado sobreviva ao engine ou seja usado
enquanto o engine estiver emprestado mutavelmente para adicionar outro módulo.

## Ciclo de vida do engine

```seal
use sllvm::Jit;

func create() -> Result<Jit, Error> {
  Jit::new_host()
}
```

- `Jit::new_host()` verifica a versão do LLVM, inicializa todos os backends de
  target e detecta o target do host.
- `Jit::new(machine)` consome um `TargetMachine` com dono e constrói o target
  machine do LLJIT a partir dele. A máquina é consumida em todo resultado
  porque o construtor de target machine do JIT do LLVM assume sua posse.
- `Jit::triple()` e `Jit::data_layout()` retornam cópias com dono das strings
  de target e layout do engine.
- `Jit::global_prefix()` retorna o byte de prefixo de símbolos (`0u8` em
  targets ELF, `b'_'` em targets Mach-O).
- `Jit::mangled_name(name)` retorna a forma mangleada e internada de um nome
  de símbolo no engine. Um nome vazio retorna `InvalidArgument` com
  `symbol name must not be empty`; um byte zero interno retorna `NulInString`.
- `Jit::enable_debug_support()` instala o suporte de debug JIT GDB do LLVM
  para o código adicionado depois. Falhas retornam `JitFailed` com o
  diagnóstico copiado do LLVM.
- Dropar `Jit` descarta a instância LLJIT uma vez, o que libera toda alocação
  de código JIT, todo módulo adicionado e todo contexto privado. Um diagnóstico
  de erro de descarte é consumido e liberado para que o drop não vaze.

## Adicionar código

Toda operação de adição valida e prepara sua entrada em um contexto privado
com dono do engine. O módulo preparado recebe o triple de target e o data
layout do engine e é verificado pelo LLVM antes da transferência. Os contextos
e diagnósticos do chamador não são tocados.

### IR em texto: `add_ir`

```seal
let mut jit = Jit::new_host()?;
jit.add_ir("define i32 @main() {\nentry:\n  ret i32 42\n}\n")?;
```

Um byte zero interno no texto retorna `NulInString` antes do parsing. Sintaxe
inválida retorna `InvalidArgument` com o diagnóstico copiado do parser. Sintaxe
válida rejeitada pelo verificador retorna `VerifyFailed` com a mensagem de
verificação do LLVM. Adicionar uma string vazia adiciona um módulo vazio
válido.

### Bitcode: `add_bitcode`

`add_bitcode(bytes)` recebe uma slice de bytes emprestada. Uma slice vazia
retorna `InvalidArgument` com `bitcode buffer must not be empty`; bitcode
malformado retorna `InvalidArgument` com o diagnóstico copiado do leitor.
Bitcode válido é verificado e configurado para o target do engine antes da
transferência.

### Módulo fonte: `add_module`

`add_module(module)` consome um `Module<'ctx>` por valor. Ele verifica o módulo
fonte primeiro, copia sua IR para o engine e deixa o `Context` do chamador
válido e independente. Um módulo já inválido retorna `VerifyFailed` antes de
qualquer cópia. O chamador não pode usar o módulo consumido depois da chamada,
e o contexto pode criar imediatamente novos módulos ou tipos.

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Jit;
use sllvm::Module;
use sllvm::Type;

func run() -> Result<i32, Error> {
  let context = Context::new()?;
  let module = Module::new(&context, "jit-demo")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 0] = [];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("main", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let answer = builder.int_constant(i32_type, 42)?;
  let _ = builder.build_ret(answer)?;
  drop(builder);
  module.verify()?;

  let mut jit = Jit::new_host()?;
  jit.add_module(module)?;
  let symbol = jit.lookup("main")?;
  symbol.call_i32()
}
```

### Objetos nativos: `add_object`

`add_object(buffer)` consome um `MemoryBuffer` contendo um arquivo de objeto
nativo e transfere a posse do buffer ao LLJIT em todo resultado após a
chamada. IR compilada pelo JIT pode chamar funções definidas no objeto através
da camada de link de objetos do LLVM. Um erro de formato de objeto retorna
`JitFailed` com o diagnóstico copiado do LLVM; uma definição duplicada retorna
`JitDuplicateSymbol` quando o LLVM a informa.

Formatos de objeto não carregam assinatura tipada de função. Buscar um símbolo
definido apenas por um objeto retorna `JitSignature::Unsupported`, e os helpers
de chamada tipados o rejeitam antes de qualquer chamada. Defina a entrada
chamada diretamente em IR, bitcode ou módulo fonte para chamá-la por helpers
tipados.

### Símbolos duplicados

Uma definição cujo nome já é conhecido por este engine é rejeitada antes da
chamada de adição do LLVM com `ErrorKind::JitDuplicateSymbol` e a mensagem
estável `symbol '<name>' is already defined in this JIT`. Os símbolos
registrados e o código já adicionado permanecem inalterados. Definições não
registradas pelo engine, como símbolos de um arquivo de objeto, são
classificadas pelo diagnóstico do LLVM quando ele informa duplicata.

## Busca de símbolos

```seal
let symbol = jit.lookup("main")?;
assert(symbol.name() == "main");
let value = symbol.call_i32()?;
```

`Jit::lookup(name)` resolve o símbolo no JITDylib principal e retorna um
`JitSymbol` emprestado. Um nome vazio retorna `InvalidArgument` com
`symbol name must not be empty`; um byte zero interno retorna `NulInString`;
um símbolo não resolvido retorna `JitLookupFailed` com o diagnóstico copiado do
LLVM. Um endereço resolvido nulo também é rejeitado com `JitLookupFailed`.

`JitSymbol` expõe:

- `name() -> *str`: o nome usado na busca.
- `signature() -> JitSignature`: a assinatura registrada da função que definiu
  o símbolo, ou `Unsupported`.
- `jit() -> *'j Jit`: o engine dono.
- Os métodos `call_*` tipados listados a seguir.

`JitSymbol<'j>` empresta o engine com o tempo de vida `'j`. O empréstimo termina
no último uso do símbolo, então chame `drop(symbol)` ou termine de usá-lo antes
de chamar `add_ir`, `add_bitcode`, `add_module`, `add_object` ou outra operação
mutável do engine.

## Chamadas tipadas e o contrato da ABI C

Quando um módulo é adicionado, o engine registra a assinatura LLVM de cada
função definida e nomeada. Apenas funções com a convenção de chamada C padrão
e uma das seguintes formas escalares podem ser chamadas por helpers tipados:

| `JitSignature` | Assinatura C | Helper |
|----------------|--------------|--------|
| `Void` | `void ()` | `call_void() -> Result<(), Error>` |
| `I32` | `int32_t ()` | `call_i32() -> Result<i32, Error>` |
| `I32FromI32` | `int32_t (int32_t)` | `call_i32_with(value) -> Result<i32, Error>` |
| `I32FromI32I32` | `int32_t (int32_t, int32_t)` | `call_i32_with_two(left, right) -> Result<i32, Error>` |
| `I64` | `int64_t ()` | `call_i64() -> Result<i64, Error>` |
| `I64FromI64` | `int64_t (int64_t)` | `call_i64_with(value) -> Result<i64, Error>` |
| `I64FromI64I64` | `int64_t (int64_t, int64_t)` | `call_i64_with_two(left, right) -> Result<i64, Error>` |
| `F64` | `double ()` | `call_f64() -> Result<f64, Error>` |
| `F64FromF64` | `double (double)` | `call_f64_with(value) -> Result<f64, Error>` |
| `F64FromF64F64` | `double (double, double)` | `call_f64_with_two(left, right) -> Result<f64, Error>` |
| `Unsupported` | qualquer outra forma | rejeitada por todo helper |

`JitSignature` tem valores estáveis de `name()` e `display_name()`, igualdade
e `is_supported()`. Antes de um helper converter um endereço executável em
ponteiro de função C, ele compara a assinatura registrada com a assinatura
exigida. Uma divergência retorna `InvalidArgument` com as assinaturas
registrada e exigida, por exemplo:

```text
symbol 'add_i32' has JIT signature i32 (i32, i32), but call_i32 requires i32 ()
```

Uma assinatura não suportada retorna:

```text
symbol 'many' has an unsupported JIT signature; call_i32 requires i32 ()
```

O endereço nunca é convertido nem chamado em caso de divergência. Um resultado
`void` descarta o valor de retorno vazio; os helpers inteiros e de ponto
flutuante retornam o valor escalar C exato. Funções variádicas e convenções de
chamada não padrão são registradas como `Unsupported`, mas ainda podem ser
chamadas por outra IR compilada pelo JIT que siga a ABI real delas.

Chamadas diretas assumem que a função compilada pelo JIT segue a ABI C para sua
assinatura escalar e não faz unwind através do chamador Rust/Seal. Use os
helpers tipados apenas para código gerado de IR confiável. A API pública não
expõe endereços nem ponteiros raw de função.

## Tipos de erro

| Tipo | Significado |
|------|-------------|
| `JitFailed` | Criação do engine, transferência de módulo thread-safe, link de objeto, suporte de debug ou outra operação JIT do LLVM falhou. |
| `JitLookupFailed` | Um símbolo não pôde ser resolvido ou resultou em endereço executável nulo. |
| `JitDuplicateSymbol` | Um módulo ou objeto definiu um símbolo já definido no engine. |

Erros de validação mantêm seus tipos usuais: `NulInString`, `InvalidArgument`,
`VerifyFailed` e `AllocationFailed`. Toda referência de erro do LLVM é
consumida e convertida em mensagem com dono do Seal; UTF-8 inválido produz
`InvalidUtf8`.

## Regras de ciclo de vida e memória

- O engine possui os módulos adicionados, os contextos privados e o código do
  JIT. Dropar um símbolo não libera código enquanto o engine estiver vivo.
- Dropar um engine com módulos que nunca foram materializados ainda descarta
  cada módulo e contexto pendente exatamente uma vez. Testes de estresse de
  ciclo de vida rodam sob Valgrind com zero erros e zero vazamentos definidos
  ou indiretos.
- `add_module` consome o módulo fonte; seu contexto permanece válido e nunca
  passa a ser do LLJIT.
- `add_object` consome o buffer; nem o chamador nem o engine o descartam duas
  vezes.
- O engine é confinado a uma única thread como o resto do sllvm. Use uma thread
  por vez e nunca chame código JIT depois que o engine for dropado; o tempo de
  vida do símbolo transforma o segundo caso em erro de compilação.

## Exemplo estilo REPL

[`examples/jit-repl`](../../examples/jit-repl/src/main.sl) faz o parsing de
expressões inteiras com `+`, `-`, `*` e parênteses, constrói uma função
verificada por expressão, adiciona-a a um único `Jit` de vida longa, busca a
entrada gerada e a chama por `call_i32()`. Sem argumentos ele imprime um
transcrito roteirizado; passe expressões depois de `--` para avaliá-las
diretamente:

```console
$ seal run -p jit-repl --release --offline --color=never
jit-repl> 20 + 22
jit-repl: result = 42
jit-repl> 6 * 7
jit-repl: result = 42
jit-repl> (10 - 4) * 7
jit-repl: result = 42
jit-repl: executed 3 expression(s) with LLJIT

$ seal run -p jit-repl --release --offline --color=never -- "7 * 6" "100 - 58"
jit-repl> 7 * 6
jit-repl: result = 42
jit-repl> 100 - 58
jit-repl: result = 42
jit-repl: executed 2 expression(s) with LLJIT
```

A suíte de integração [`tests/jit.sl`](../../tests/jit.sl) cobre a entrega de
módulo construído em Seal, todas as assinaturas tipadas, divergências de
assinatura, símbolos duplicados e não resolvidos, IR e bitcode inválidos, link
de objeto a partir de IR, suporte de debug e criação e limpeza repetidas do
ciclo de vida.
