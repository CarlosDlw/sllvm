# Target machines

O módulo `target_machine` cobre opções de target machine com dono, criação e
ciclo de vida de target machines, getters, layouts de dados com dono,
configuração de módulo, toggles de codegen, atributos de função dependentes de
target e emissão nativa de objeto ou assembly. A API pública é Seal puro:
nenhum ponteiro cru, handle C ou bloco `unsafe` aparece nas assinaturas, e toda
operação que pode falhar retorna `Result<T, Error>`.

`TargetMachineOptions` e `TargetMachine` são valores com dono e `Drop`; ambos
são independentes de contextos e módulos LLVM e liberam sua alocação LLVM
exatamente uma vez. Todo caminho de criação e getter verifica a versão LLVM em
tempo de execução e inicializa todos os backends pelo mesmo caminho interno de
`targets`.

## Enums de codegen

Cinco enums tipados espelham os códigos de codegen do LLVM. Cada um implementa
`Copy`, `Clone`, `PartialEq`, `Eq`, `code()` e `name()`, e é reexportado da
fachada raiz. A igualdade é exata: uma variante `Unknown` nunca é igual a uma
variante conhecida.

| Enum | Variantes (código) |
|------|--------------------|
| `CodeGenOptimizationLevel` | `None` (0), `Less` (1), `Default` (2), `Aggressive` (3), `Unknown(u32)` |
| `CodeGenFileType` | `Assembly` (0), `Object` (1), `Unknown(u32)` |
| `RelocationMode` | `Default` (0), `Static` (1), `PIC` (2), `DynamicNoPic` (3), `ROPI` (4), `RWPI` (5), `ROPI_RWPI` (6), `Unknown(u32)` |
| `CodeModel` | `Default` (0), `JITDefault` (1), `Tiny` (2), `Small` (3), `Kernel` (4), `Medium` (5), `Large` (6), `Unknown(u32)` |
| `GlobalISelAbortMode` | `Enable` (0), `Disable` (1), `DisableWithDiag` (2), `Unknown(u32)` |

`name()` retorna o nome da variante, ou `Unknown` para códigos preservados.
Setters de opções e o setter de abort mode rejeitam todo código desconhecido
com `ErrorKind::InvalidArgument` antes de chamar o LLVM, porque os setters C do
LLVM ignoram silenciosamente ou usam o padrão para valores fora da faixa.

## TargetMachineOptions

`TargetMachineOptions::new()` cria um conjunto de opções vazio com dono. Retorna
`ErrorKind::AllocationFailed` se o LLVM retornar uma alocação nula.

| Método | Comportamento |
|--------|---------------|
| `new() -> Result<TargetMachineOptions, Error>` | Cria opções vazias com armazenamento LLVM de opções alocado. |
| `set_cpu(cpu) -> Result<(), Error>` | Define o nome da CPU; a string vazia é repassada sem alteração. |
| `set_features(features) -> Result<(), Error>` | Define a string de features separadas por vírgula; a string vazia é repassada sem alteração. |
| `set_abi(abi) -> Result<(), Error>` | Define o nome da ABI do target; a string vazia é repassada sem alteração. |
| `set_optimization_level(level) -> Result<(), Error>` | Define o nível de otimização de codegen. |
| `set_relocation_mode(mode) -> Result<(), Error>` | Define o modo de relocação. |
| `set_code_model(model) -> Result<(), Error>` | Define o code model. |

Setters de string rejeitam um byte zero interior com `ErrorKind::NulInString` e
`interior zero byte at position N` antes de chamar o LLVM. Códigos de enum
desconhecidos retornam `InvalidArgument` com:

- `codegen optimization level code is not supported`;
- `relocation mode code is not supported`;
- `code model code is not supported`.

## Criação de TargetMachine

`TargetMachine::new(target, triple, options)` cria uma target machine com dono
para um `Target` resolvido do registro. A validação ocorre nesta ordem:

1. A versão LLVM em tempo de execução é verificada e todos os backends são
   inicializados; divergências retornam `UnsupportedVersion`.
2. Um triple vazio retorna `InvalidArgument` com
   `target triple must not be empty`.
3. `Target::from_triple(triple)` resolve o triple; bytes NUL retornam
   `NulInString`, e triples desconhecidos retornam `InvalidArgument` com o
   diagnóstico do LLVM. A sintaxe de triple desconhecido é delegada ao LLVM.
4. Se o target resolvido não for o mesmo target de registro que `target`, o
   resultado é `InvalidArgument` com
   `target does not support triple '<triple>'`.
5. Se o target não reportar suporte a target machine, o resultado é
   `InvalidArgument` com
   `target for triple '<triple>' has no target machine support`.
6. O LLVM cria a machine com as opções tipadas. Um resultado nulo retorna
   `InvalidArgument` com
   `failed to create target machine for triple '<triple>'`.

A API `LLVMTargetMachineOptions` do LLVM 23.1 (`LLVMCreateTargetMachineOptions`,
seus setters, `LLVMCreateTargetMachineWithOptions` e
`LLVMDisposeTargetMachineOptions`) é usada; a função de conveniência legada
`LLVMCreateTargetMachine` não é usada.

## Getters e layouts de dados

| Método | Retorno | Comportamento |
|--------|---------|---------------|
| `target()` | `Result<Target, Error>` | Retorna o target de registro usado pela machine. |
| `triple()` | `Result<String, Error>` | Retorna uma cópia com dono do triple normalizado. |
| `cpu()` | `Result<String, Error>` | Retorna uma cópia com dono do nome da CPU; vazia quando o LLVM reporta vazio. |
| `features()` | `Result<String, Error>` | Retorna uma cópia com dono da string de features; vazia quando o LLVM reporta vazio. |
| `data_layout()` | `Result<TargetData, Error>` | Retorna um `TargetData` com dono derivado da machine. |

`data_layout()` assume a posse da nova alocação de `DataLayout` de
`LLVMCreateTargetDataLayout` e a libera exatamente uma vez quando o
`TargetData` retornado é descartado. O layout é independente da machine e pode
ser comparado com snapshots de `TargetData::from_layout` e
`TargetData::from_module` por `layout_string()`.

## Configuração de módulo

`configure_module(&mut module)` grava o triple e o layout de dados canônico da
machine em um módulo:

1. Salva o triple anterior do módulo.
2. Define o triple da machine.
3. Define a string de layout de dados da machine.

Se definir o layout falhar, o triple anterior é restaurado e o erro de layout é
retornado. Em caso de sucesso o módulo tem o triple e o layout da machine e
pode ser verificado ou emitido com eles. O módulo precisa ser mutável porque
os dois setters o modificam.

```seal
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Module;
use sllvm::RelocationMode;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::targets::host_triple;

let host = Target::host()?;
let triple = host_triple()?;
let mut options = TargetMachineOptions::new()?;
options.set_optimization_level(CodeGenOptimizationLevel::Default)?;
options.set_relocation_mode(RelocationMode::PIC)?;
options.set_cpu("")?;
options.set_features("")?;
options.set_abi("")?;
let machine = TargetMachine::new(host, triple.as_str(), &options)?;
let machine_triple = machine.triple()?;
let layout = machine.data_layout()?;
let layout_text = layout.layout_string()?;
let context = Context::new()?;
let mut module = Module::new(&context, "configured")?;
machine.configure_module(&mut module)?;
assert_eq!(module.target_triple()?.as_str(), machine_triple.as_str());
assert_eq!(module.data_layout()?.as_str(), layout_text.as_str());
module.verify()?;
```

## Toggles de codegen

Toggles booleanos não falham e não retornam valor:

| Método | Efeito |
|--------|--------|
| `set_asm_verbosity(verbose: bool)` | Ativa ou desativa verbosidade de assembly. |
| `set_fast_isel(enable: bool)` | Ativa ou desativa fast instruction selection. |
| `set_global_isel(enable: bool)` | Ativa ou desativa global instruction selection. |
| `set_machine_outliner(enable: bool)` | Ativa ou desativa o machine outliner. |

`set_global_isel_abort(mode: GlobalISelAbortMode) -> Result<(), Error>` define o
modo de abort do global instruction selection. Uma variante `Unknown` retorna
`InvalidArgument` com `global ISel abort mode code is not supported` antes de
chamar o LLVM.

`LLVMAddAnalysisPasses` não é envolvido intencionalmente. Ele exige um
`LLVMPassManagerRef` legado, e o sllvm exclui o gerenciador de passes legado. A
Fase 7 integra a target machine diretamente ao novo gerenciador de passes por
`LLVMRunPasses` e `LLVMRunPassesOnFunction` do módulo `passes`; veja
[passes.md](passes.md) para `PassBuilderOptions`, presets, runners de pipeline
e regras de handles obsoletos.

## Emissão nativa de objeto e assembly

`TargetMachine` emite módulos verificados em memory buffers com dono ou
arquivos atômicos com `emit_to_memory_buffer`, `emit_object_to_memory_buffer`,
`emit_assembly_to_memory_buffer`, `emit_to_file`, `emit_object_to_file` e
`emit_assembly_to_file`. A emissão empresta o módulo de forma compartilhada
porque a mutação passa pelos handles internos do LLVM; as checagens de
compatibilidade exigem um módulo configurado com triple normalizado e data
layout canônico iguais aos da máquina, a verificação roda antes do LLVM, e toda
chamada ao emissor do LLVM avança as épocas de todos os handles do módulo.
`LLVMTargetMachineEmitToFile` nunca é declarada nem usada. Veja
[codegen.md](codegen.md) para a ordem completa de validação, mensagens de erro,
invalidação de handles, comportamento cross-target e de seções de debug, e
exemplos.

## Atributos de função dependentes de target

`Function::add_target_dependent_attr(name, value)` adiciona um atributo
dependente de target a uma função viva usando
`LLVMAddTargetDependentFunctionAttr` do LLVM. Nomes comuns incluem `target-cpu`,
`target-features`, `target-abi` e `tune-cpu`. Um valor vazio é permitido e cria
um atributo booleano.

A validação ocorre antes de chamar o LLVM:

- um handle de função desatualizado retorna `InvalidArgument` com
  `function is no longer valid`;
- um nome vazio retorna `InvalidArgument` com
  `target-dependent attribute name must not be empty`;
- um byte zero interior no nome ou no valor retorna `NulInString` com
  `interior zero byte at position N`.

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Module;
use sllvm::Type;

let context = Context::new()?;
let module = Module::new(&context, "attrs")?;
let void_type = context.void_type()?;
let params: [Type; 0] = [];
let function_type = context.function_type(void_type, &params[..], false)?;
let function = module.add_function("entry", function_type)?;
let entry = function.append_basic_block("entry.block")?;
let mut builder = Builder::new(&module)?;
builder.position_at_end(entry)?;
let _ = builder.build_ret_void()?;
drop(builder);
function.add_target_dependent_attr("target-cpu", "x86-64")?;
function.add_target_dependent_attr("target-features", "-sse2")?;
function.add_target_dependent_attr("target-abi", "")?;
let ir = module.print_to_string()?;
assert(ir.as_str().contains("\"target-cpu\"=\"x86-64\""));
module.verify()?;
```

## Erros e segurança

Todas as operações retornam erros tipados:

- `UnsupportedVersion` quando a versão major ou minor do LLVM carregado difere
  de 23.1;
- `NulInString` para bytes zero interiores em triples, strings de opções, nomes
  de atributos e valores de atributos;
- `InvalidUtf8` quando o LLVM retorna uma string que não é UTF-8 válida;
- `InvalidArgument` para triples vazios, triples desconhecidos, incompatibilidade
  entre target e triple, targets sem suporte a target machine, alocação nula de
  machine, códigos desconhecidos de opções ou abort mode, handles de função
  desatualizados e nomes vazios de atributos;
- `AllocationFailed` quando uma alocação de opções ou layout de dados falha;
- `EmitFailed` para emissão de módulo não configurado, divergência de triple
  ou data layout, e falhas de emissão do LLVM;
- `VerifyFailed` quando um módulo emitido falha na verificação antes do LLVM;
- `IoFailed` quando a saída atômica de arquivo de emissão falha;
- `NullHandle` quando um handle cru interno é nulo.

Invariantes de segurança:

- `TargetMachineOptions` é dono de suas opções e as libera uma vez com
  `LLVMDisposeTargetMachineOptions`.
- `TargetMachine` é dona de sua machine e a libera uma vez com
  `LLVMDisposeTargetMachine`.
- `target()`, `triple()`, `cpu()`, `features()` e `data_layout()` validam o
  handle da machine antes de chamar o LLVM.
- Toda string com dono do LLVM é copiada e sua mensagem é liberada em todo
  caminho.
- Wrappers de toggle são seguros contra nulo; handles crus e `unsafe` ficam
  dentro da camada FFI privada, onde cada bloco `unsafe` documenta sua
  invariante.
- Nenhuma assinatura pública expõe ponteiro cru, escalar C, handle LLVM opaco
  ou `unsafe`.
