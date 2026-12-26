# Targets, triples e TargetData

O módulo `targets` cobre o registro de targets do LLVM, que é global do
processo, a busca de targets e triples, as consultas do host e layouts de dados
com posse. A API pública é Seal puro: não expõe ponteiros raw, handles C nem
blocos `unsafe`, e toda operação falível retorna `Result<T, Error>`.

O registro de targets do LLVM é estado global do processo. A sllvm não mantém
estado global mutável próprio: todo ponto de entrada público verifica a versão
do LLVM em tempo de execução e executa os inicializadores idempotentes de
backend do LLVM antes de chamar o LLVM. O registro é confinado a uma única
thread, como o resto da biblioteca. Criação de target machines, opções,
getters, configuração de módulo, toggles e atributos dependentes de target
estão documentados em [target_machine.md](target_machine.md).

## Inicializando o registro de targets

`targets::initialize()` (também reexportado como `initialize_targets()`)
verifica a versão em tempo de execução e inicializa todos os backends
embutidos na `libLLVM` linkada. Chamar mais de uma vez é seguro e não duplica
entradas no registro.

```seal
use sllvm::initialize_targets;

initialize_targets()?;
```

`targets::initialize_native()` (também reexportado como
`initialize_native_targets()`) executa as mesmas verificações e o mesmo
conjunto de inicializadores, e depois confirma que o triple padrão do host
resolve e que o target do host informa suporte a target machine e backend de
assembly. Um erro de versão retorna `ErrorKind::UnsupportedVersion`. Um triple
padrão que não resolve retorna `ErrorKind::InvalidArgument` com o diagnóstico
do LLVM. Um target do host sem suporte a target machine ou backend de assembly
retorna `ErrorKind::InvalidArgument` com uma mensagem que nomeia o triple.

```seal
use sllvm::initialize_native_targets;

initialize_native_targets()?;
```

Todo ponto de entrada público de target, triple, host, `TargetData` e
`TargetMachine` faz a verificação de versão e a inicialização completa
internamente. O chamador pode chamar `initialize_targets()` e
`initialize_native_targets()` explicitamente para falhar cedo, mas não consegue
usar um registro não inicializado.

## Targets

`Target` é um handle emprestado `Copy` sobre uma entrada do registro global do
processo do LLVM. Não possui nada, nunca precisa ser descartado e não tem
parâmetro de região: a entrada continua válida por toda a vida do processo
depois da inicialização.

| Método | Comportamento |
|--------|---------------|
| `Target::all() -> Result<Vec<Target>, Error>` | Retorna todos os targets registrados na ordem do registro. Falha de alocação retorna `ErrorKind::AllocationFailed`. |
| `Target::by_name(name) -> Result<Target, Error>` | Busca um target pelo nome do registro, como `x86-64`. |
| `Target::from_triple(triple) -> Result<Target, Error>` | Resolve o target que suporta `triple`; a busca do LLVM é a autoridade para a sintaxe do triple. |
| `Target::host() -> Result<Target, Error>` | Resolve o target do triple padrão do host do LLVM. |
| `name() -> Result<String, Error>` | Retorna uma cópia com posse do nome do registro. |
| `description() -> Result<String, Error>` | Retorna uma cópia com posse da descrição do target. |
| `has_jit() -> Result<bool, Error>` | Informa se o target fornece um JIT. |
| `has_target_machine() -> Result<bool, Error>` | Informa se o target pode criar target machines. |
| `has_asm_backend() -> Result<bool, Error>` | Informa se o target tem backend de assembly para emissão de código. |
| `is_same(other) -> bool` | Informa se os dois handles nomeiam o mesmo target do registro. |

Validação da busca:

- `Target::by_name("")` retorna `ErrorKind::InvalidArgument` com
  `target name must not be empty`.
- Um byte zero interior em nome ou triple retorna `ErrorKind::NulInString` com
  `interior zero byte at position N` antes de chamar o LLVM.
- `Target::by_name` com nome desconhecido retorna `ErrorKind::InvalidArgument`
  com `unknown target name '<name>'`.
- `Target::from_triple` com triple vazio ou desconhecido retorna
  `ErrorKind::InvalidArgument` com a mensagem de diagnóstico do LLVM.

```seal
use sllvm::Target;

let host = Target::host()?;
let host_name = host.name()?;
assert(!host_name.is_empty());
assert(Target::by_name(host_name.as_str())?.is_same(host));
assert(host.has_target_machine()?);
assert(host.has_asm_backend()?);
let targets = Target::all()?;
let mut index = 0usize;
while index < targets.len() {
  let target = targets[index];
  let _ = target.description()?;
  let _ = target.has_jit()?;
  index += 1usize;
}
```

`name()` e `description()` copiam as strings do LLVM para valores `String` do
Seal com posse antes de retornar. UTF-8 inválido vindo do LLVM retorna
`ErrorKind::InvalidUtf8`.

## Triples e consultas do host

O módulo `targets` fornece quatro funções livres. Cada uma verifica a versão em
tempo de execução e inicializa todos os backends primeiro, copia o resultado do
LLVM para uma `String` com posse e libera o buffer do LLVM com
`LLVMDisposeMessage` em todos os caminhos.

| Função | Comportamento |
|--------|---------------|
| `host_triple() -> Result<String, Error>` | Retorna o triple padrão do host do LLVM. |
| `normalize_triple(triple) -> Result<String, Error>` | Normaliza um triple com o normalizador de triples do LLVM. |
| `host_cpu_name() -> Result<String, Error>` | Retorna o nome da CPU do host do LLVM. |
| `host_cpu_features() -> Result<String, Error>` | Retorna a string de features da CPU do host do LLVM. |

`normalize_triple` segue o normalizador do LLVM: um byte zero interior retorna
`ErrorKind::NulInString`, e uma entrada vazia é normalizada para `unknown`.
`host_cpu_name()` e `host_cpu_features()` retornam a string vazia quando o
LLVM a informa. UTF-8 inválido retorna `ErrorKind::InvalidUtf8`.

```seal
use sllvm::targets::host_cpu_features;
use sllvm::targets::host_cpu_name;
use sllvm::targets::host_triple;
use sllvm::targets::normalize_triple;

let triple = host_triple()?;
let normalized = normalize_triple(triple.as_str())?;
assert_eq!(normalize_triple(normalized.as_str())?.as_str(), normalized.as_str());
assert_eq!(normalize_triple("")?.as_str(), "unknown");
let cpu = host_cpu_name()?;
let features = host_cpu_features()?;
let _ = cpu;
let _ = features;
```

## TargetData

`TargetData` é um layout de dados com posse e independente de contexto. Ele
libera sua alocação do LLVM exatamente uma vez quando é descartado.

### Criação e strings

| Método | Comportamento |
|--------|---------------|
| `TargetData::from_layout(layout) -> Result<TargetData, Error>` | Cria um layout a partir de uma string de layout com a mesma validação de `Module::set_data_layout`. |
| `TargetData::from_module(&Module) -> Result<TargetData, Error>` | Cria um snapshot independente do layout atual do módulo. |
| `layout_string() -> Result<String, Error>` | Retorna uma cópia com posse da string canônica do layout. |

Validação de `from_layout`:

- Um byte zero interior retorna `ErrorKind::NulInString`.
- ASCII não imprimível, aspas e barras invertidas retornam
  `ErrorKind::InvalidArgument` com
  `data layout must contain printable ASCII characters without quotes or backslashes`.
- Um layout malformado retorna `ErrorKind::InvalidArgument` com a mensagem do
  parser do LLVM.
- Um layout vazio seleciona o layout padrão do LLVM.
- Falha de alocação retorna `ErrorKind::AllocationFailed`.

`from_module` copia a string atual do layout do módulo e cria um novo layout
com posse, então mudanças posteriores no layout do módulo e o descarte do
módulo não afetam o snapshot. Um módulo sem layout definido produz o layout
padrão do LLVM.

```seal
use sllvm::Context;
use sllvm::Module;
use sllvm::TargetData;

let context = Context::new()?;
let mut module = Module::new(&context, "layout")?;
module.set_data_layout("e-p:64:64-i64:64-n8:16:32:64-S128")?;
let snapshot = TargetData::from_module(&module)?;
let text = snapshot.layout_string()?;
let standalone = TargetData::from_layout(text.as_str())?;
let _ = standalone;
```

### Consultas de tamanho e alinhamento

Todas as consultas de tipo aceitam um `Type<'ctx>` emprestado de qualquer
contexto, porque o layout é independente de contextos e módulos. Somente tipos
de tamanho fixo: `void`, função, label, metadata, token, x86_amx, structs
opacas ou sem tamanho e vetores escaláveis retornam `ErrorKind::InvalidArgument`
com `type is not a fixed-size type` antes de chamar o LLVM.

| Método | Retorna |
|--------|---------|
| `size_in_bits(ty)` | Tamanho total em bits como `u64`. |
| `store_size(ty)` | Tamanho de armazenamento em bytes como `u64`, sem padding final. |
| `abi_size(ty)` | Tamanho ABI em bytes como `u64`, com padding final necessário para arrays. |
| `abi_alignment(ty)` | Alinhamento ABI em bytes como `u32`. |
| `call_frame_alignment(ty)` | Alinhamento de call frame em bytes como `u32`. |
| `preferred_alignment(ty)` | Alinhamento preferido em bytes como `u32`. |
| `preferred_global_alignment(global)` | Alinhamento preferido em bytes de um `GlobalVariable` vivo como `u32`. |

`preferred_global_alignment` verifica se o handle de variável global ainda está
atual: um handle obsoleto retorna `ErrorKind::InvalidArgument` com
`global value is no longer valid`. Um global cujo tipo de valor não é de tamanho
fixo retorna `ErrorKind::InvalidArgument` com `type is not a fixed-size type`.

### Consultas de layout de struct

As duas consultas exigem um tipo struct. Um tipo que não é struct retorna
`ErrorKind::InvalidArgument` com `type is not a struct type`; um struct opaco
ou sem tamanho retorna `ErrorKind::InvalidArgument` com
`type is not a fixed-size type`.

| Método | Retorna |
|--------|---------|
| `element_at_offset(struct_ty, offset)` | O índice do elemento do struct que contém `offset` como `u32`. |
| `offset_of_element(struct_ty, index)` | O deslocamento em bytes do elemento `index` como `u64`. |

`element_at_offset` rejeita um offset maior ou igual ao tamanho ABI do struct
com `ErrorKind::InvalidArgument` e `offset is outside the struct size`.
`offset_of_element` rejeita um índice maior ou igual à contagem de elementos
com `ErrorKind::InvalidArgument` e `struct element index is out of range`.
Structs vazios rejeitam todo offset e índice com os mesmos erros de limite.

### Ponteiros, ordem de bytes e tipos intptr

| Método | Retorna |
|--------|---------|
| `pointer_size()` | Tamanho padrão de ponteiro em bytes como `u32`. |
| `pointer_size_for_address_space(address_space)` | Tamanho de ponteiro em bytes para `address_space` como `u32`. |
| `byte_order()` | `ByteOrder` do layout. |
| `intptr_type(&Context)` | `Type<'ctx>` com posse do contexto, com a largura padrão de ponteiro. |
| `intptr_type_for_address_space(&Context, address_space)` | `Type<'ctx>` com posse do contexto, com a largura de ponteiro de `address_space`. |

Os construtores intptr usam as funções do LLVM com contexto, não obsoletas, e
retornam tipos emprestados do contexto fornecido, então seguem a região desse
contexto. Não constroem estado novo no contexto e deixam o contexto utilizável.

`byte_order()` mapeia os dois códigos de ordem de bytes do LLVM para
`ByteOrder`:

- `ByteOrder::BigEndian` tem código `0`.
- `ByteOrder::LittleEndian` tem código `1`.
- `ByteOrder::Unknown(u32)` preserva qualquer outro código.

`ByteOrder` implementa `Copy`, `Clone`, `PartialEq`, `Eq`, `code()` e `name()`,
e é reexportado pela fachada raiz. `name()` retorna `BigEndian`,
`LittleEndian` ou `Unknown`. Um código do LLVM diferente de 0 ou 1 vindo da
consulta raw retorna `ErrorKind::InvalidArgument` com
`byte order code is not supported`.

```seal
use sllvm::ByteOrder;
use sllvm::Context;
use sllvm::TargetData;

let context = Context::new()?;
let data = TargetData::from_layout(
  "e-p:64:64-p270:32:32-i64:64-n8:16:32:64-S128",
)?;
let i32_type = context.int32_type()?;
assert_eq!(data.size_in_bits(i32_type)?, 32u64);
assert_eq!(data.abi_size(i32_type)?, 4u64);
assert_eq!(data.pointer_size()?, 8u32);
assert_eq!(data.pointer_size_for_address_space(270u32)?, 4u32);
let as270 = data.intptr_type_for_address_space(&context, 270u32)?;
assert(as270.is_same(i32_type));
assert(data.byte_order()? == ByteOrder::LittleEndian);
```

## Exemplo completo

```seal
use sllvm::Context;
use sllvm::Error;
use sllvm::Target;
use sllvm::TargetData;
use sllvm::initialize_native_targets;

func host_layout() -> Result<TargetData, Error> {
  initialize_native_targets()?;
  let host = Target::host()?;
  let name = host.name()?;
  let _ = name;
  let context = Context::new()?;
  let data = TargetData::from_layout("")?;
  let i64_type = context.int64_type()?;
  assert(data.size_in_bits(i64_type)? == 64u64);
  assert(data.abi_alignment(i64_type)? == 8u32);
  let pointer = data.intptr_type(&context)?;
  assert(pointer.is_same(i64_type));
  Result::Ok(data)
}
```

## Erros

Todas as operações de target do 6a retornam erros tipados:

- `UnsupportedVersion` quando a versão maior ou menor do LLVM carregado difere
  de 23.1;
- `NulInString` para bytes zero interiores em nomes, triples ou strings de
  layout;
- `InvalidUtf8` quando o LLVM retorna uma string que não é UTF-8 válido;
- `InvalidArgument` para nomes de target vazios ou desconhecidos, triples
  desconhecidos, layouts malformados, categorias erradas de tipo, tipos sem
  tamanho fixo, índices ou offsets de struct fora do limite e códigos de ordem
  de bytes não suportados;
- `AllocationFailed` quando um vetor, uma string do Seal ou uma alocação de
  layout do LLVM falha;
- `NullHandle` quando um handle raw interno é nulo.

## Modelo de segurança

- `Target` é `Copy` e nunca libera a entrada do registro.
- `TargetData` é um wrapper com posse e `Drop`; nunca empresta módulo nem
  contexto e suas consultas não mantêm referências vivas.
- As operações de layout de `TargetData` partem de uma string de layout com
  posse ou de um snapshot de módulo; ambas são cópias independentes.
- Toda string de layout e mensagem alocada pelo LLVM é copiada e liberada em
  todos os caminhos de sucesso e de erro.
- Toda consulta valida categorias de tipo, tamanho fixo, participação em struct
  e limites antes de chamar o LLVM, porque o LLVM pode afirmar ou terminar em
  consultas de layout inválidas.
- Nenhuma assinatura pública expõe ponteiro raw, handle C ou `unsafe`.
