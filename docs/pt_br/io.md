# Buffers de memória, entrada de módulos e saída atômica de arquivos

`sllvm::io` é dono de buffers de memória do LLVM e da saída atômica de bytes em
arquivos. O módulo raiz reexporta `MemoryBuffer` e `write_file_atomic`. O tipo
`Module` adiciona operações de parsing, clonagem, link e assembly inline de
módulo que usam esses buffers. A API é Seal puro: nunca expõe handles raw nem
exige `unsafe`.

## MemoryBuffer

`MemoryBuffer` é dono de um buffer de memória do LLVM e copia ou empresta seus
bytes. É independente de todo contexto e módulo do LLVM e libera o buffer
exatamente uma vez no descarte.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `MemoryBuffer::from_bytes(bytes, name)` | `Result<MemoryBuffer, Error>` | Copia `bytes` para um novo buffer com `name`. |
| `MemoryBuffer::from_file(path)` | `Result<MemoryBuffer, Error>` | Lê o arquivo em `path` para um novo buffer. |
| `len()` | `usize` | Número de bytes armazenados. |
| `is_empty()` | `bool` | Verdadeiro quando o buffer armazena zero bytes. |
| `bytes()` | `Result<*[u8], Error>` | Visão emprestada de bytes válida enquanto o buffer está emprestado. |
| `to_vec()` | `Result<Vec<u8>, Error>` | Cópia com dono de todos os bytes. |

```seal
let bytes: [u8; 4] = [0u8, 1u8, 254u8, 255u8];
let buffer = MemoryBuffer::from_bytes(&bytes[..], "unit-buffer")?;
assert_eq!(buffer.len(), 4usize);
assert!(!buffer.is_empty());
let view = buffer.bytes()?;
assert_eq!(view.len(), 4usize);
let copied = buffer.to_vec()?;
assert_eq!(copied.len(), 4usize);

let file_buffer = MemoryBuffer::from_file("input.bin")?;
assert!(file_buffer.len() >= 0usize);
```

`from_bytes` copia a entrada, então alterar ou descartar a fatia de origem
depois da criação não muda o buffer. `from_file` lê o arquivo completo; um
arquivo vazio cria um buffer vazio. A visão de `bytes()` empresta o buffer e
não pode sobreviver a ele; `to_vec()` aloca uma cópia independente. Um buffer
vazio retorna uma visão vazia e um `Vec` vazio.

Validação e erros:

- Nome de buffer vazio retorna `ErrorKind::InvalidArgument` com
  `buffer name must not be empty`; um byte zero interno retorna
  `ErrorKind::NulInString` com a posição do byte.
- Caminho de arquivo vazio retorna `ErrorKind::InvalidArgument` com
  `path must not be empty`; um byte zero interno retorna
  `ErrorKind::NulInString` com a posição do byte.
- Arquivo ausente ou ilegível retorna `ErrorKind::IoFailed` com o diagnóstico
  copiado do LLVM quando disponível.
- Falhas de alocação retornam `ErrorKind::AllocationFailed`.
- Um buffer não vazio cujo ponteiro inicial do LLVM é nulo retorna
  `ErrorKind::NullHandle` defensivamente.

## Escrita atômica de arquivos

`io::write_file_atomic(path, bytes)` grava todos os bytes em `path` de forma
atômica:

```seal
let payload: [u8; 3] = [1u8, 2u8, 3u8];
write_file_atomic("output/module.ll", &payload[..])?;
```

O algoritmo é:

1. Validar que `path` não é vazio e não contém byte zero interno.
2. Tentar nomes temporários irmãos `path.sllvm-tmp.0` até
   `path.sllvm-tmp.1023`, abrindo cada um para escrita com criação exclusiva.
   Colisões com arquivos existentes são ignoradas sem modificá-los.
3. Gravar todos os bytes no arquivo temporário, chamar `sync_all` para
   sincronizar dados e metadados do arquivo e fechá-lo.
4. Renomear o arquivo temporário sobre `path`.
5. Em qualquer falha, remover o arquivo temporário antes de retornar. Se a
   remoção também falhar, as duas falhas aparecem na mensagem de `IoFailed`. O
   destino anterior é preservado porque o rename nunca foi concluído.

O arquivo temporário é irmão do destino no mesmo diretório, então está no mesmo
sistema de arquivos e o rename final é atômico. Diretórios pais não são criados
implicitamente. Caminho vazio retorna `ErrorKind::InvalidArgument` com
`path must not be empty`; um byte zero interno retorna `ErrorKind::NulInString`
com a posição do byte. Toda falha do sistema operacional retorna
`ErrorKind::IoFailed` com a operação, o caminho, a mensagem do SO e o código
bruto do SO quando disponível. Escritas bem-sucedidas e falhas não deixam
arquivo temporário para trás.

## Métodos de saída do módulo

`Module` adiciona três métodos de saída:

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `write_ir_to_file(path)` | `Result<(), Error>` | Imprime o texto da IR do LLVM e grava atomicamente. |
| `write_bitcode_to_memory_buffer()` | `Result<MemoryBuffer, Error>` | Grava bitcode em um buffer independente com dono. |
| `write_bitcode_to_file(path)` | `Result<(), Error>` | Grava bitcode atomicamente por meio de um buffer de memória com dono. |

```seal
module.write_ir_to_file("output/module.ll")?;
let bitcode = module.write_bitcode_to_memory_buffer()?;
assert!(!bitcode.is_empty());
module.write_bitcode_to_file("output/module.bc")?;
```

O escritor de bitcode por caminho do LLVM nunca é usado: o bitcode é gerado com
`LLVMWriteBitcodeToMemoryBuffer`, copiado para um vetor de bytes do Seal e
gravado por `write_file_atomic`. Falhas de arquivo retornam os mesmos erros
tipados do escritor atômico e preservam um destino existente. Falhas de
impressão, geração de bitcode ou alocação retornam seus próprios erros tipados
sem tocar no caminho. Esses métodos não verificam o módulo implicitamente;
chame `verify()` antes quando a saída precisar ser IR válida.

## Métodos de entrada do módulo

`Module` fornece seis construtores de parsing. Módulos parseados emprestam o
`Context` fornecido e ficam independentes do buffer de entrada depois da
chamada.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `Module::parse_ir(context, ir)` | `Result<Module, Error>` | Faz parsing de texto IR em um módulo. |
| `Module::parse_ir_file(context, path)` | `Result<Module, Error>` | Lê um arquivo e faz parsing da IR textual. |
| `Module::parse_ir_buffer(context, buffer)` | `Result<Module, Error>` | Faz parsing de IR textual de um `MemoryBuffer` emprestado. |
| `Module::parse_bitcode(context, bytes)` | `Result<Module, Error>` | Faz parsing de bytes de bitcode arbitrários em um módulo. |
| `Module::parse_bitcode_file(context, path)` | `Result<Module, Error>` | Lê um arquivo e faz parsing do bitcode. |
| `Module::parse_bitcode_buffer(context, buffer)` | `Result<Module, Error>` | Faz parsing de bitcode de um `MemoryBuffer` emprestado. |

```seal
let ir = module.print_to_string()?;
let from_text = Module::parse_ir(&context, ir.as_str())?;
let from_bytes = Module::parse_bitcode(&context, bitcode.as_slice())?;
let from_buffer = Module::parse_ir_buffer(&context, &buffer)?;
let from_file = Module::parse_ir_file(&context, "input.ll")?;
```

O parsing de IR usa `LLVMParseIRInContext2`; o parsing de bitcode usa
`LLVMParseBitcodeInContext2`. Os dois leitores não consomem a entrada: o buffer
só precisa permanecer vivo durante a chamada de parsing. A entrada de bitcode
aceita bytes arbitrários, incluindo entrada vazia e bytes zero internos. O
texto IR rejeita byte zero interno com `ErrorKind::NulInString` antes do
parsing. IR ou bitcode inválido retorna `ErrorKind::InvalidArgument` com o
diagnóstico copiado do LLVM quando disponível; falha ao abrir arquivo retorna
`ErrorKind::IoFailed`; caminho vazio retorna `ErrorKind::InvalidArgument`; e
bytes NUL internos em caminhos retornam `ErrorKind::NulInString`.

O identificador do módulo parseado começa como o nome do buffer de memória:
`sllvm-parse-ir` para `parse_ir`, `sllvm-parse-bitcode` para `parse_bitcode`,
o caminho do arquivo para leitores de arquivo e o nome do buffer fornecido
para leitores de buffer. O `source_filename` da IR é preservado quando existe.
Use `set_identifier` para restaurar um identificador preferido depois de uma
ida e volta por texto IR ou arquivo. Falhas de parsing nunca mudam o handler de
diagnóstico, o payload, a flag de ativação nem os diagnósticos em buffer do
chamador: o parsing roda com um sink de captura privado e delimitado e restaura
o estado anterior em sucesso e em falha.

## Clonagem, link e assembly inline

`module.clone()` retorna um módulo independente no mesmo contexto. O clone tem
estado privado de epochs novo e handles novos; modificar o clone não altera o
original. Uma falha de alocação retorna `ErrorKind::AllocationFailed`.

`module.link_from(source)` faz link de `source` no destino e consome `source`
por valor, porque `LLVMLinkModules2` destrói o módulo fonte em sucesso e em
falha. Uma fonte de outro contexto retorna `ErrorKind::WrongOwner` com
`source module belongs to a different LLVM context`; o destino permanece
inalterado e a fonte ainda é consumida. Um erro de link retorna
`ErrorKind::LinkFailed` com o diagnóstico capturado do LLVM quando disponível.
O link pode substituir ou remover símbolos do destino, então todos os epochs de
handles de global, bloco e instrução do destino avançam antes de a chamada
retornar, em sucesso e em falha. O destino não é transacional depois de um link
com falha; os chamadores devem recarregar handles e verificar o módulo.
Diagnósticos de link usam um sink privado e delimitado, então o handler, o
payload e os diagnósticos em buffer do chamador permanecem inalterados.

```seal
let mut destination = Module::new(&context, "destination")?;
destination.link_from(source)?;
destination.verify()?;
```

O assembly inline de módulo é texto de módulo, separado do `InlineAsmValue`
de valor:

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `inline_asm()` | `Result<String, Error>` | Retorna uma cópia com dono do assembly inline armazenado. |
| `set_inline_asm(text)` | `Result<(), Error>` | Substitui o assembly inline; texto vazio limpa. |
| `append_inline_asm(text)` | `Result<(), Error>` | Anexa texto não vazio; texto vazio não faz nada. |

```seal
module.set_inline_asm("nop")?;
module.append_inline_asm("int3")?;
let asm = module.inline_asm()?;
assert_eq!(asm.as_str(), "nop\nint3\n");
module.set_inline_asm("")?;
```

Os três métodos rejeitam bytes zero internos com `ErrorKind::NulInString` e
mantêm o texto anterior inalterado em erro. O LLVM pode normalizar texto não
vazio com quebras de linha finais ou separadoras; `inline_asm()` retorna o
texto armazenado pelo LLVM, e a IR impressa emite linhas `module asm`.

## Superfície de saída de texto

Os métodos de saída de texto existentes copiam strings alocadas pelo LLVM e
liberam toda alocação em caminhos de sucesso e de erro:

- `Module::print_to_string()` imprime a IR textual.
- `Value`, `ConstantValue`, `InlineAsmValue` e `BlockAddressValue`
  `print_to_string()` imprimem valores.
- `Type::print_to_string()` imprime grafias de tipos.
- `Metadata` e `MetadataValue` `print_to_string()` imprimem metadados.
- Handles de metadados de debug expõem `print_to_string()` para seu texto do
  LLVM e os helpers de debug do módulo o usam para consultas estruturadas.

`Module::verify()` retorna `VerifyFailed` com a mensagem copiada do LLVM.
`Function::verify()` retorna o mesmo tipo com a mensagem copiada do verificador
de módulo quando disponível; veja [functions.md](functions.md).
