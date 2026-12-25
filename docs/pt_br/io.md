# Buffers de memória e saída atômica de arquivos

`sllvm::io` é dono de buffers de memória do LLVM e da saída atômica de bytes em
arquivos. O módulo raiz reexporta `MemoryBuffer` e `write_file_atomic`. A API é
Seal puro: nunca expõe handles raw nem exige `unsafe`.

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
