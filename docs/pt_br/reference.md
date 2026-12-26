# Referência de módulos

A raiz pública do pacote é `sllvm`. Ela reexporta a API principal dos módulos
públicos abaixo. A camada privada `ffi` nunca é exposta. Todo módulo usa erros
`Result` tipados e tipos Seal seguros; regras de posse, invalidação por época e
validação estão em [safety.md](safety.md) e [architecture.md](architecture.md).

## Módulos públicos

| Módulo | Principais itens públicos | Guia |
|--------|---------------------------|------|
| `sllvm` (raiz) | Reexportações da fachada: `Error`, `ErrorKind`, `LlvmVersion`, `llvm_version`, `require_supported_version`, `Context`, `Type`, `Module`, `Function`, `BasicBlock`, `Builder`, `PassBuilderOptions`, `PassPipelinePreset`, `run_passes`, `PRESET_O2`, `Jit`, `JitSignature`, `JitSymbol`, enums, metadados, debug, globais, atributos, `MemoryBuffer`, `write_file_atomic` e helpers de target. | Este arquivo e [README.md](README.md) |
| `sllvm::error` | `Error`, `ErrorKind`, formatação humana/de desenvolvedor, `std::error::Error`. | [errors.md](errors.md) |
| `sllvm::support` | `LlvmVersion`, `llvm_version()`, `is_supported_version()`, `require_supported_version()`, `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, constantes de linha de base e helpers de versão de metadados. | [compatibility.md](compatibility.md) |
| `sllvm::targets` | `initialize_targets()`, `initialize_native_targets()`, `targets::initialize()`, `targets::initialize_native()`, `Target`, enumeração/busca no registro, `host_triple()`, `normalize_triple()`, `host_cpu_name()`, `host_cpu_features()`, `TargetData`, `ByteOrder`. | [targets.md](targets.md) |
| `sllvm::target_machine` | `TargetMachineOptions`, `TargetMachine`, `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode`, configuração de módulo, toggles, atributos dependentes de target, emissão de objeto/assembly em memory buffers ou arquivos atômicos. | [target_machine.md](target_machine.md), [codegen.md](codegen.md) |
| `sllvm::passes` | `PassBuilderOptions`, `PassPipelinePreset`, `run_passes()`, `run_passes_on_function()`, comportamento de `PassPipelineFailed`, constantes de preset como `PRESET_O2`, atributos de tamanho `Os`/`Oz` do LLVM 23. | [passes.md](passes.md) |
| `sllvm::jit` | `Jit` (LLJIT com dono), `JitSymbol` (resultado de busca emprestado), `JitSignature`: criação pelo host e por `TargetMachine`, entrega verificada de IR/bitcode/`Module`/objeto `MemoryBuffer`, rejeição de duplicatas, busca no JITDylib principal, helpers tipados `call_void`/`call_i32`/`call_i64`/`call_f64` e `*_with`/`*_with_two`, consultas de target/layout/prefixo/mangling, suporte de debug, `JitFailed`/`JitLookupFailed`/`JitDuplicateSymbol`. | [jit.md](jit.md) |
| `sllvm::context` | `Context`, `ContextOptions`, `Diagnostic`, `DiagnosticSeverity`, captura de diagnósticos, controle de descarte de nomes de valores, posse de contexto. | [context.md](context.md) |
| `sllvm::types` | `Type`, `TypeKind`, construtores para inteiro/byte/ponto flutuante/label/metadata/token/x86_amx, ponteiros, tipos de função, structs literais/identificados/opacos com busca nomeada e `set_struct_body`, arrays, vetores fixos e escaláveis, tipos de extensão de target, predicados e consultas detalhadas. | [types.md](types.md), [constants.md](constants.md) |
| `sllvm::modules` | `Module`: posse, empréstimo de contexto, métodos de metadados, verificação, impressão de IR, entrada de IR/bitcode por texto/bytes/arquivos/buffers, saída de IR/bitcode para arquivos/buffers, clonagem, link, assembly inline, épocas de módulo. | [modules.md](modules.md), [io.md](io.md) |
| `sllvm::functions` | `Function`, `Parameter`: declarações/definições, verificação, acesso a parâmetros, gerenciamento de blocos básicos, nomes, propriedades, atributos dependentes de target; checagens de handle obsoleto e invariantes documentadas de pânico em acessores infalíveis. | [functions.md](functions.md) |
| `sllvm::blocks` | `BasicBlock`: busca, criação, inserção, movimentação, remoção, consultas de vizinhos e terminador, predecessores, iteração de instruções, validação. | [blocks.md](blocks.md) |
| `sllvm::values` | `Value`, `ValueKind`, views tipadas (`IntValue`, `FloatValue`, `PointerValue`, `StructValue`, `ArrayValue`, `VectorValue`, `FunctionValue`, `InstructionValue`), `ConstantValue`, `Opcode`, `GEPNoWrapFlags`, `RealConstant`, `InlineAsmValue`, `InlineAsmDialect`, `BlockAddressValue`, edição de instruções, utilitários de PHI/RAUW/remoção. | [values.md](values.md), [constants.md](constants.md) |
| `sllvm::builder` | `Builder`, `LoadOptions`, `StoreOptions`, `AtomicCmpXchgOptions`, controle de posição de inserção, constantes, aritmética e flags inteiras/ponto flutuante, comparações, casts, operações de memória e atômicas, GEP, intrínsecos de memória, agregados, vetores, chamadas diretas/indiretas, terminadores, atributos, localizações de debug. | [builder.md](builder.md) |
| `sllvm::metadata` | `Metadata`, `MetadataKind`, `MetadataValue`, `NamedMetadata`, `ModuleFlag`, `ModuleFlagBehavior`, anexos de metadados em instruções/funções/globais/valores genéricos. | [metadata.md](metadata.md) |
| `sllvm::debug` | `DIBuilder`, escopos de debug (`DIFile`, `DICompileUnit`, `DISubprogram`, blocos/arquivos léxicos, namespaces, módulos, entidades importadas), handles de tipo (`DIType`, `DIBasicType`, `DISubroutineType`, `DIDerivedType`, `DICompositeType`, `DITypeArray`, `DIEnumerator`, `DISubrange`, `DISubrangeType`, `DIStringType`), variáveis, expressões, localizações, labels, registros de debug, flags/linguagens/checksum/codificações de tipo de debug, helpers de versão de debug do módulo e remoção. | [debug.md](debug.md) |
| `sllvm::enums` | Enums de propriedade (`Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `ModuleFlagBehavior`), predicados de comparação (`IntPredicate`, `RealPredicate`), enums atômicos/tail-call (`AtomicOrdering`, `AtomicRMWBinOp`, `TailCallKind`), enums de codegen, `ByteOrder`, `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`, `DebugFlag`, `DebugFlags`, com `code()`, `name()`, igualdade e preservação em `Unknown(u32)`. | [types.md](types.md), [debug.md](debug.md) |
| `sllvm::globals` | `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, `Comdat`: criação, busca, iteração, propriedades, inicializadores, modos thread-local, remoção validada, épocas de módulo/global. | [globals.md](globals.md) |
| `sllvm::attributes` | `Attribute`, `AttributeKind`, `AttributeLocation`, `EnumAttribute`: atributos enum/string, catálogo de enums, edição validada em função, parâmetro, retorno e call site. | [attributes.md](attributes.md) |
| `sllvm::io` | `MemoryBuffer`, `write_file_atomic`: buffers de memória do LLVM com dono, views de bytes, validação de texto, transferência de posse sem cópia, saída atômica de arquivo. | [io.md](io.md) |

## Fachada raiz

`seal api --project . --json` expõe os nomes, assinaturas e posse de módulo
públicos exatos desta release; o snapshot revisado é
[`api/sllvm-api.json`](../api/sllvm-api.json). O módulo raiz reexporta os
principais tipos para que um programa importe de `sllvm` ou de um módulo público
específico, por exemplo:

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
```

Os exemplos testados mostram tanto imports da raiz quanto imports qualificados
por módulo. O exemplo do README em `README.md` / [`README.md`](README.md) é a
mesma construção mínima de módulo mostrada em `examples/minimal-ir`.

## Convenções de falha e posse

- Métodos falíveis retornam `Result<T, Error>`. Construtores que criam recursos
  LLVM com dono (`Context`, `Module`, `DIBuilder`, `TargetMachine`, `TargetData`,
  buffers) retornam `Result` e liberam recursos parciais em falha.
- Handles emprestados são `Copy`; a posse fica com o contexto, módulo ou builder
  dono. Remover ou substituir IR invalida handles por épocas.
- `WrongOwner` reporta uso entre contextos, módulos ou funções diferentes;
  `InvalidArgument` reporta falhas de validação e handles obsoletos; mensagens
  de obsolescência estão em [errors.md](errors.md).
- Operações de módulo/target/passes que podem invalidar handles avançam a época
  relevante mesmo quando o acesso do chamador seria apenas de leitura, para que
  views antigas falhem de forma determinística em vez de chegar ao LLVM com
  ponteiros pendurados.
- A validação acontece antes das chamadas ao LLVM; diagnósticos do LLVM são
  copiados para mensagens `Error` com dono. Veja [safety.md](safety.md) para o
  contrato completo.

## Mapa de documentação

- Conceitos e camadas: [architecture.md](architecture.md)
- Garantias e auditorias: [safety.md](safety.md)
- Compatibilidade e versionamento de LLVM/toolchain: [compatibility.md](compatibility.md)
- Erros e recuperação: [errors.md](errors.md)
- Receitas dos exemplos testados: [cookbook.md](cookbook.md)
- Índice dos pacotes de exemplo: [examples.md](examples.md)
- Guias de feature: [context.md](context.md), [types.md](types.md),
  [constants.md](constants.md), [modules.md](modules.md), [io.md](io.md),
  [targets.md](targets.md), [target_machine.md](target_machine.md),
  [codegen.md](codegen.md), [passes.md](passes.md), [jit.md](jit.md),
  [functions.md](functions.md),
  [blocks.md](blocks.md), [values.md](values.md), [globals.md](globals.md),
  [attributes.md](attributes.md), [builder.md](builder.md),
  [metadata.md](metadata.md), [debug.md](debug.md)
