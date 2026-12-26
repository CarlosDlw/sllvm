# Emissão de código nativo

Uma `TargetMachine` emite arquivos objeto nativos e texto de assembly a partir
de um `Module` verificado. A API pública é Seal puro: a emissão retorna um
`MemoryBuffer` com dono ou grava um arquivo atomicamente, e nenhum ponteiro cru,
handle C ou bloco `unsafe` aparece nas assinaturas. Toda operação que pode
falhar retorna `Result<T, Error>`.

A função baseada em caminho `LLVMTargetMachineEmitToFile` do LLVM não é
declarada nem chamada. A emissão sempre usa primeiro
`LLVMTargetMachineEmitToMemoryBuffer`, para que o arquivo de destino só mude
depois que a emissão tiver sucesso.

## CodeGenFileType

`CodeGenFileType` espelha os códigos de `LLVMCodeGenFileType` do LLVM e é
reexportado da fachada raiz. Implementa `Copy`, `Clone`, `PartialEq`, `Eq`,
`code()` e `name()`.

| Variante | Código |
|----------|--------|
| `Assembly` | 0 (`LLVMAssemblyFile`) |
| `Object` | 1 (`LLVMObjectFile`) |
| `Unknown(u32)` | código numérico preservado |

A igualdade é exata: `Unknown(0)` nunca é igual a `Assembly`, e `Unknown(1)`
nunca é igual a `Object`. Um valor `Unknown` passado à emissão retorna
`ErrorKind::InvalidArgument` com
`codegen file type code is not supported` antes de qualquer checagem de
compatibilidade ou chamada ao LLVM. A camada FFI rejeita códigos crus
diferentes de 0 e 1 pelo mesmo motivo: o switch C do LLVM usa silenciosamente
o formato objeto para valores desconhecidos.

## Métodos de emissão

A emissão empresta o módulo de forma compartilhada, como `Module::link_from`,
porque a mutação do módulo passa pelos handles internos do LLVM. A máquina
precisa continuar viva durante a chamada.

| Método | Resultado |
|--------|-----------|
| `emit_to_memory_buffer(module, file_type)` | `Result<MemoryBuffer, Error>` |
| `emit_object_to_memory_buffer(module)` | `Result<MemoryBuffer, Error>` |
| `emit_assembly_to_memory_buffer(module)` | `Result<MemoryBuffer, Error>` |
| `emit_to_file(module, file_type, path)` | `Result<(), Error>` |
| `emit_object_to_file(module, path)` | `Result<(), Error>` |
| `emit_assembly_to_file(module, path)` | `Result<(), Error>` |

O `MemoryBuffer` retornado possui o buffer recém-alocado pelo LLVM sem segunda
cópia e o libera exatamente uma vez no drop. `bytes()` expõe uma visão
emprestada de bytes; `to_vec()` copia os bytes para um `Vec<u8>`.

Métodos de arquivo emitem em um `MemoryBuffer` e então passam os bytes para
`write_file_atomic`. O destino é substituído só depois de uma emissão bem
sucedida e fica preservado em toda falha. Arquivos temporários irmãos são
removidos e o destino anterior permanece em qualquer falha.

## Ordem de validação

Cada chamada de emissão executa estas checagens nesta ordem:

1. `file_type` é convertido para o código 0 ou 1. `Unknown` retorna
   `InvalidArgument` com `codegen file type code is not supported`.
2. O target triple do módulo precisa ser não vazio. Caso contrário, a emissão
   retorna `EmitFailed` com
   `module target triple is empty; call configure_module before emitting`.
3. O data layout do módulo precisa ser não vazio. Caso contrário, a emissão
   retorna `EmitFailed` com
   `module data layout is empty; call configure_module before emitting`.
4. O target triple normalizado do módulo precisa ser igual ao triple
   normalizado da máquina. Uma divergência retorna `EmitFailed` com
   `module target triple does not match target machine triple`.
5. A string canônica de data layout do módulo (interpretada por
   `TargetData::from_layout`) precisa ser igual à string canônica de layout da
   máquina. Uma divergência retorna `EmitFailed` com
   `module data layout does not match target machine data layout`.
6. `module.verify()` roda em seguida. Um módulo inválido retorna `VerifyFailed`
   com o diagnóstico do LLVM, sem chamar o emissor.
7. O LLVM emite em um memory buffer. Uma falha retorna `EmitFailed` com a
   mensagem copiada do LLVM, ou `target machine emission failed` quando o LLVM
   não fornece nenhuma. Qualquer buffer de saída e mensagem de erro retornados
   são liberados.

As checagens de compatibilidade e a verificação rodam antes de o LLVM poder
atingir asserções de codegen ou modificar parcialmente o módulo.

## Invalidação de handles

Depois de qualquer chamada ao emissor do LLVM, em sucesso ou falha, toda época
de global, bloco e instrução do módulo avança de forma conservadora. O
pipeline de codegen do LLVM pode mutar a IR e substitui incondicionalmente o
data layout do módulo pelo layout da máquina, então handles capturados antes da
emissão ficam obsoletos.

Handles obsoletos retornam `InvalidArgument` com:

- `function is no longer valid` para handles de função;
- `basic block is no longer valid` para handles de bloco;
- `value is no longer valid` para handles de valor baseados em instrução.

Busque novamente os handles depois da emissão, ou emita a partir de uma cópia
de `Module::clone()` e mantenha o módulo original e seus handles válidos. Uma
emissão rejeitada antes da chamada ao LLVM (tipo de arquivo desconhecido, porta
de compatibilidade ou falha de verificação) não avança as épocas.

## Exemplo

```seal
use sllvm::CodeGenFileType;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::targets::host_triple;

func emit_answer() -> Result<(), Error> {
  let context = Context::new()?;
  let mut module = Module::new(&context, "answer")?;
  // Construa e verifique o módulo aqui (veja o guia do builder).
  let target = Target::host()?;
  let triple = host_triple()?;
  let mut options = TargetMachineOptions::new()?;
  options.set_optimization_level(CodeGenOptimizationLevel::Default)?;
  let machine = TargetMachine::new(target, triple.as_str(), &options)?;
  machine.configure_module(&mut module)?;
  let object = machine.emit_object_to_memory_buffer(&module)?;
  let assembly = machine.emit_assembly_to_memory_buffer(&module)?;
  assert(!object.is_empty());
  assert(!assembly.is_empty());
  machine.emit_object_to_file(&module, "answer.o")?;
  machine.emit_assembly_to_file(&module, "answer.s")?;
  machine.emit_to_file(&module, CodeGenFileType::Object, "answer-copy.o")
}
```

## Emissão cross-target e seções de debug

Uma target machine criada para um triple não nativo com suporte a target
machine e backend de assembly emite objetos para aquele alvo. Por exemplo, uma
máquina AArch64 emite um objeto relocável ELF64 com campo machine 183, enquanto
um objeto host x86_64 tem campo machine 62. A emissão de objeto e de assembly
usa a mesma porta de compatibilidade, então `configure_module` precisa rodar
para a máquina cross.

Módulos construídos com `DIBuilder` e com locais de debug anexados emitem
seções DWARF padrão. Um objeto host emitido de um módulo de debug completo
contém `.debug_info`, `.debug_abbrev` e `.debug_line`, além das seções de
código e símbolos.

## Notas de toolchain

A saída de assembly do LLVM 23 pode conter diretivas `.prefalign` para
alinhamento preferido. Use um assembler que as suporte, como o assembler
integrado do clang. O GNU as 2.47 rejeita `.prefalign`; linkar o objeto emitido
com o `cc` do sistema continua funcionando. O sllvm nunca invoca um linker nem
executa programas emitidos; testes de consumidor e aplicações escolhem seu
próprio driver de linkagem via `std::process`.
