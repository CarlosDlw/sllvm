# sllvm

sllvm é uma biblioteca Seal que envolve a API C do LLVM para construir
compiladores. Um programa Seal usa sllvm para criar IR do LLVM, otimizá-la e
emitir código nativo. A biblioteca é escrita em Seal, e sua API pública é Seal
puro e seguro.

## Estado

A fundação da Fase 0, a Fase 1, a Fase 2 e os slices 3a, 3b e 3c da Fase 3 estão
implementados e verificados. O slice 4a da Fase 4 adiciona tipos de metadados,
tuplas e consultas de nós de metadados, metadados nomeados, flags de módulo e
anexos de metadados em instruções, funções, globais e valores genéricos. O
slice 4b da Fase 4 adiciona `DIBuilder`, escopos de debug, tipos, variáveis,
expressões, localizações, registros de debug e anexo de subprogramas. O slice
4c da Fase 4 adiciona a superfície completa de tipos de debug (handles
derivados, compostos, enumeração, subrange, string e array de tipos),
substituição de composto substituível, flags de debug de módulo tipadas,
remoção de informação de debug e verificação de módulo de debug de ponta a
ponta. O slice 5a da Fase 5 adiciona buffers de memória com dono, saída atômica
de arquivos, saída de IR e bitcode do módulo e verificação de funções. O slice
5b da Fase 5 adiciona parsing de IR e bitcode a partir de texto, bytes,
arquivos e buffers, clonagem de módulo, link com erros tipados de conflito,
assembly inline de módulo e `ErrorKind::LinkFailed`. O slice 6a da Fase 6
adiciona inicialização de targets com validação nativa do host, enumeração e
busca no registro, consultas de triple/CPU do host, normalização de triple,
layouts `TargetData` com dono e consultas de layout, e `ByteOrder`. O slice
6b da Fase 6 adiciona opções de target machine tipadas e enums de codegen,
criação de `TargetMachine`, getters de triple/CPU/features/layout de dados,
configuração de módulo com rollback, toggles de codegen e atributos de função
dependentes de target. O slice 6c da Fase 6 adiciona emissão nativa de objeto e
assembly em memory buffers com dono ou arquivos atômicos, `CodeGenFileType`,
portas de compatibilidade e verificação, e invalidação de handles obsoletos por
epoch após a emissão. A Fase 7 adiciona a superfície do New Pass Manager no
módulo `passes`: `PassBuilderOptions` tipadas, `PassPipelinePreset`, runners
validados de pipelines de módulo e função, tratamento de `optsize`/`minsize` do
LLVM 23 para `Os`/`Oz`, erros tipados `PassPipelineFailed` e invalidação
conservadora de handles obsoletos depois de cada execução de passes. A Fase 8
adiciona endurecimento de release: camada FFI privada auditada, checagens de
handles obsoletos em funções, parâmetros, valores de função, comdats, metadados
nomeados, block addresses, blocos e instruções, testes de estresse e borda, seis
pacotes de exemplo testados, snapshot de API versionado, tarefas de CI
reproduzíveis, checagens com Valgrind e documentação completa espelhada em
inglês e português do Brasil. A Fase 9 adiciona execução LLJIT segura no
módulo `jit`: engine `Jit` com dono, entrega verificada de IR, bitcode, módulo
e objeto, detecção de símbolos duplicados, busca de símbolos, helpers tipados
de chamada da ABI C com checagem de assinatura registrada, tipos de erro
específicos de JIT e o exemplo `jit-repl` estilo REPL. O sllvm fornece
atualmente:

- `Error` e `ErrorKind` para operações falíveis, com formatação humana e de
  desenvolvedor e integração com `std::error::Error`;
- `LlvmVersion`, `llvm_version()`, `is_supported_version()`,
  `require_supported_version()` e as constantes da linha de base
  `SUPPORTED_LLVM_MAJOR` e `SUPPORTED_LLVM_MINOR`;
- `initialize_targets()` e `initialize_native_targets()` (também disponíveis
  como `targets::initialize()` e `targets::initialize_native()`) para
  inicialização idempotente do registro de targets do LLVM e validação do
  backend do host;
- `Target` para enumeração e busca no registro por nome, triple ou host, com
  cópias de nome/descrição e disponibilidade de JIT, target machine e backend
  de assembly;
- `targets::host_triple()`, `normalize_triple()`, `host_cpu_name()` e
  `host_cpu_features()` para consultas de triple e CPU do host com strings com
  dono;
- `TargetData` para layouts com dono e independentes de contexto, criados a
  partir de uma string de layout ou de um snapshot de módulo, com round trip da
  string, tamanhos, tamanho/store/ABI, alinhamentos ABI/call-frame/preferido,
  alinhamento preferido de global, offset de elemento e elemento em offset de
  struct, tamanhos de ponteiro, ordem de bytes e tipos intptr com contexto;
- `ByteOrder` com `BigEndian`, `LittleEndian` e `Unknown(u32)`;
- `TargetMachineOptions`, `TargetMachine`, `CodeGenOptimizationLevel`,
  `CodeGenFileType`, `RelocationMode`, `CodeModel` e `GlobalISelAbortMode` para
  criação de target machine, getters de triple/CPU/features e layout de dados,
  configuração de módulo, toggles de codegen, atributos de função dependentes
  de target e emissão nativa de objeto ou assembly em memory buffers com dono
  ou arquivos escritos atomicamente, com invalidação de handles obsoletos após
  a emissão;
- `PassBuilderOptions`, `PassPipelinePreset`, `run_passes` e
  `run_passes_on_function` para opções do New Pass Manager, presets de
  otimização padrão, pipelines validados de módulo e função, atributos de
  tamanho do LLVM 23, erros tipados de pipeline e invalidação de handles
  obsoletos após cada execução de passes;
- `Jit`, `JitSymbol` e `JitSignature` para execução LLJIT com dono, criação a
  partir do host ou de target machine, entrega verificada de
  `add_ir`/`add_bitcode`/`add_module`/`add_object`, rejeição de definições
  duplicadas, busca no JITDylib principal, símbolos emprestados, helpers
  tipados `call_*` com checagem de assinatura para assinaturas C escalares
  `void`, `i32`, `i64` e `f64`, consultas de target e mangling, suporte
  opcional de debug JIT para GDB e limpeza determinística no drop;
- `Context`, `ContextOptions`, `Diagnostic` e `DiagnosticSeverity` para posse
  do contexto do LLVM, controle de descarte de nomes de valores e captura
  opcional de diagnósticos;
- `Type`, `TypeKind` e os construtores de tipos no contexto para `void`,
  inteiros e bytes de qualquer largura suportada, `half`, `bfloat`, `float`,
  `double`, `x86_fp80`, `fp128`, `ppc_fp128`, `label`, `metadata`, `token`,
  `x86_amx`, ponteiros opacos com espaços de endereço, tipos de função com
  varargs, structs literais/compactos/vazios e opacos nomeados com
  `set_struct_body`, arrays, vetores de largura fixa e escaláveis e tipos de
  extensão de target, além de busca de tipos nomeados, impressão e checagens
  de posse do contexto;
- predicados de classificação e consultas detalhadas de tipos para larguras em
  bits, espaços de endereço de ponteiros, tipos de elemento, comprimentos de
  arrays e vetores, assinaturas de função, metadados e campos de struct e
  parâmetros de target extension, com erros tipados para categorias erradas;
- `Module` para posse de um módulo do LLVM, consulta do contexto, leitura ou
  escrita de identificador, nome do arquivo fonte, triple de destino e data
  layout validado, verificação da IR, impressão de texto de IR do LLVM, parsing
  de IR e bitcode a partir de texto, bytes, arquivos e buffers de memória,
  clonagem e link de módulos, leitura e edição do assembly inline de módulo,
  escrita de IR e bitcode em arquivos e produção de buffers de memória com
  bitcode;
- `Function`, `Parameter` e `BasicBlock` para declarar funções, verificar
  funções, inspecionar parâmetros, anexar, inserir, mover, excluir, nomear e
  buscar blocos básicos, verificar declaração/definição e ler propriedades de
  função (linkage, visibility, DLL storage, unnamed address, alinhamento,
  seção, convenção de chamada, nome de GC, personalidade e comdat);
- `MemoryBuffer`, `write_file_atomic` e o módulo `io` para buffers de memória do
  LLVM com dono, posse sem cópia de buffers emitidos e saída atômica de
  arquivos com falhas de I/O tipadas;
- `Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`,
  `ThreadLocalMode` e `ComdatSelectionKind` como enums tipados com preservação
  de códigos desconhecidos;
- `GlobalVariable`, `GlobalAlias`, `GlobalIFunc` e `Comdat` com criação, busca
  por nome exato, iteração, espaços de endereço, propriedades, inicializadores,
  estado thread-local e de inicialização externa, acesso a resolver e aliasee,
  exclusão validada e rejeição de handles obsoletos após exclusão;
- `Value` como handle universal de valor com dono no módulo, com tipo,
  classificação, nome, impressão, consulta de constante, conversões tipadas e
  `Module::value_of_constant`;
- `IntValue`, `FloatValue`, `FunctionValue`, `PointerValue`, `StructValue`,
  `ArrayValue`, `VectorValue` e `InstructionValue` para handles tipados de
  valor com consultas de tipo, nome, identidade, visões tipadas e utilitários
  de instrução;
- `Attribute`, `AttributeKind`, `AttributeLocation` e `EnumAttribute` para
  atributos enum e string pertencentes ao contexto, o catálogo completo de
  atributos enum do LLVM 23.1 e CRUD validado em slots de função, parâmetro,
  retorno e call site;
- `ConstantValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags` e `RealConstant`
  para construtores, consultas e impressão de constantes escalares, byte,
  ponto flutuante, string, data array, struct, array, vetor, pointer auth,
  tamanho e expressões constantes;
- `InlineAsmValue` e `InlineAsmDialect` para assembly inline;
- `BlockAddressValue` para endereços de bloco com dono do módulo;
- `Metadata`, `MetadataKind`, `MetadataValue`, `NamedMetadata` e
  `ModuleFlag` para strings, tuplas, consultas de nós, tipos, metadados
  nomeados, flags de módulo e handles de metadados-como-valor;
- `ModuleFlagBehavior` para comportamentos de vinculação de flags de módulo;
- anexos de metadados (`metadata`, `set_metadata`, `erase_metadata`) em
  `Value`, `InstructionValue`, `Function` e `GlobalVariable`;
- `DIBuilder` e handles de debug (`DIFile`, `DICompileUnit`, `DISubprogram`,
  `DILexicalBlock`, `DILexicalBlockFile`, `DINamespace`, `DIModule`,
  `DIImportedEntity`, `DIType`, `DIBasicType`, `DISubroutineType`, `DIDerivedType`,
  `DICompositeType`, `DITypeArray`, `DIEnumerator`, `DISubrange`,
  `DISubrangeType`, `DIStringType`, `DIExpression`, `DIGlobalVariable`,
  `DIGlobalVariableExpression`, `DILocalVariable`, `DILabel` e `DILocation`)
  com construtores, consultas, substituição de composto substituível, registros
  de debug, localizações de debug em builders e instruções e anexo de
  subprograma em funções;
- estado de debug do módulo (`Module::debug_metadata_version`,
  `debug_info_version`, `set_debug_info_version`, `dwarf_version`,
  `set_dwarf_version` e `strip_debug_info`) além de `DEBUG_METADATA_VERSION`
  e `debug_metadata_version()` para o LLVM carregado;
- `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`,
  `DebugFlag` e `DebugFlags` para construção de metadados de debug;
- `Builder` para possuir um construtor de instruções do LLVM, definir posições
  de inserção, criar constantes inteiras e de ponto flutuante, construir
  aritmética inteira e operações bit a bit com flags `nsw`/`nuw`/`exact`,
  aritmética de ponto flutuante com flags fast-math, comparações inteiras e
  flutuantes, casts, `freeze`, operações de memória e atômicas com opções, GEP,
  intrínsecos de memória, operações de agregados e vetores, chamadas diretas e
  indiretas e todos os terminadores, incluindo `switch`, `indirectbr`,
  `invoke`, `landingpad`, `resume` e `callbr`, validando posse, tipos de
  operandos, opções e regras de terminador antes de chamar o LLVM;
- a feature padrão `llvm_23_1`, que seleciona as declarações da API C do
  LLVM 23.1.

Os módulos públicos são `sllvm`, `sllvm::error`, `sllvm::support`,
`sllvm::targets`, `sllvm::target_machine`, `sllvm::passes`, `sllvm::jit`,
`sllvm::context`, `sllvm::types`, `sllvm::modules`, `sllvm::functions`,
`sllvm::blocks`, `sllvm::values`, `sllvm::builder`, `sllvm::metadata`,
`sllvm::debug`, `sllvm::enums`, `sllvm::globals`, `sllvm::attributes` e
`sllvm::io`. A camada interna `ffi` não é exposta.
[architecture.md](architecture.md) explica a camada e o modelo de segurança
sobre os quais elas são construídas.

## Requisitos

- Seal 0.1 (`seal` e `sealc` no `PATH`)
- API C do LLVM 23.1 no host (biblioteca compartilhada `libLLVM` e headers
  `llvm-c`)

## Comandos

```console
$ seal check --project .
$ seal test --project .
$ seal build --project .
$ seal api --project . --json
$ seal doc --project . --format json
$ seal test --release --offline --color=never -j 1
$ seal task ci
$ seal task examples
$ seal task ffi_audit
```

## Estrutura do projeto

| Caminho | Conteúdo |
|---------|----------|
| `seal.toml` | Manifesto do pacote, features, exposição da API pública, membros do workspace e definições de tarefas de CI. |
| `examples/` | Sete pacotes de exemplo independentes (`minimal-ir`, `kaleidoscope`, `debug-info`, `target-layout`, `pass-pipeline`, `error-handling`, `jit-repl`), testados por `tests/examples_acceptance.sl`. |
| `tools/ffi_audit.py` | Auditoria FFI contra headers do LLVM 23.1 e símbolos do libLLVM. |
| `api/sllvm-api.json` | Snapshot revisado da API pública. |
| `src/lib.sl` | Raiz do pacote e fachada pública. |
| `src/error.sl` | `Error`, `ErrorKind`, formatação e integração com o erro padrão. |
| `src/support.sl` | Versão do LLVM em tempo de execução, constantes da linha de base e checagens de compatibilidade. |
| `src/targets.sl` | Inicialização do registro de targets e validação nativa do host; `src/targets/registry.sl` adiciona enumeração, busca e consultas de `Target`; `src/targets/triple.sl` adiciona triple do host, normalização e helpers de CPU do host; `src/targets/data_layout.sl` adiciona `TargetData` com dono e consultas de layout. |
| `src/target_machine.sl` | Documentação do módulo; `src/target_machine/options.sl` adiciona `TargetMachineOptions` com dono e setters; `src/target_machine/machine.sl` adiciona criação de `TargetMachine`, getters, layout de dados, configuração de módulo, toggles e `Drop`; `src/target_machine/emission.sl` adiciona portas de compatibilidade e verificação e emissão de objeto/assembly em memory buffers e arquivos atômicos. |
| `src/passes.sl` | Documentação do módulo; `src/passes/preset.sl` adiciona `PassPipelinePreset`; `src/passes/options.sl` adiciona `PassBuilderOptions` com dono e setters validados; `src/passes/run.sl` adiciona validação de pipelines, tratamento de atributos de tamanho do LLVM 23, runners de módulo e função, verificação após execução e invalidação de handles. |
| `src/jit.sl` | Documentação do módulo; `src/jit/engine.sl` adiciona `Jit` com dono, criação a partir do host e de target machine, getters de target/layout/prefixo/mangling, suporte de debug e `Drop`; `src/jit/modules.sl` adiciona `add_ir`, `add_bitcode`, `add_module`, `add_object`, coleta de definições e rejeição de duplicatas; `src/jit/symbol.sl` adiciona `Jit::lookup`, `JitSymbol` emprestado e helpers `call_*` tipados; `src/jit/signature.sl` adiciona `JitSignature` e classificação de funções. |
| `src/context.sl` | Posse de `Context`, opções e captura de diagnósticos. |
| `src/types.sl` | Handles emprestados `Type`; `src/types/scalars.sl`, `src/types/special.sl` e `src/types/compound.sl` contêm os construtores em `Context`; `src/types/structs.sl` contém busca nomeada, consultas de struct e atualização de corpo; `src/types/target_ext.sl` contém construção e consultas de target extension; `src/types/kind.sl` contém `TypeKind`; `src/types/queries.sl` contém classificação e consultas de estrutura. |
| `src/modules.sl` | `Module` com dono, empréstimo de contexto, métodos de metadados, verificação e impressão; `src/modules/io.sl` adiciona saída de IR/bitcode, `src/modules/input.sl` adiciona parsing de IR/bitcode, `src/modules/composition.sl` adiciona clonagem e link, e `src/modules/inline_asm.sl` adiciona assembly inline de módulo. |
| `src/io.sl` | `MemoryBuffer` com dono e escritor atômico de arquivos; `src/io/buffer.sl` adiciona operações de buffer, transferência de buffer do LLVM com dono e validação de texto; `src/io/atomic.sl` adiciona `write_file_atomic`. |
| `src/functions.sl` | Handles emprestados `Function` e `Parameter`, criação de funções, verificação, buscas, acesso a parâmetros; `src/functions/properties.sl` adiciona propriedades de função e `add_target_dependent_attr`. |
| `src/enums.sl` | Enums de propriedades (`Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `ModuleFlagBehavior`), predicados de comparação (`IntPredicate`, `RealPredicate`), enums atômicos/tail-call (`AtomicOrdering`, `AtomicRMWBinOp`, `TailCallKind`), `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode` e `ByteOrder` com helpers de código/nome e preservação de códigos desconhecidos. |
| `src/attributes.sl` | `Attribute`, `AttributeKind`, `AttributeLocation` e CRUD de atributos; `src/attributes/catalog.sl` contém `EnumAttribute`; `src/attributes/attribute.sl` contém criação e consultas; `src/attributes/editing.sl` contém edição validada de função, parâmetro e call site. |
| `src/globals.sl` | `GlobalVariable`, `GlobalAlias`, `GlobalIFunc` e `Comdat`; `src/globals/` contém criação, busca, propriedades, inicializadores, exclusão e conversões. |
| `src/blocks.sl` | Handles emprestados `BasicBlock` e consultas; `src/blocks/editing.sl` adiciona inserção, movimentação e exclusão validada; `src/blocks/queries.sl` adiciona vizinhos, terminadores, predecessores e iteração de instruções. |
| `src/values.sl` | Handles tipados emprestados `IntValue`, `FloatValue` e `FunctionValue`; `src/values/value.sl` adiciona o `Value` universal; `src/values/instruction.sl` adiciona `InstructionValue`; `src/values/pointer.sl`, `aggregate_values.sl`, `typed_support.sl` e `instruction_editing.sl` adicionam handles de ponteiro/agregados, conversões, checks de obsolescência e utilitários de instrução; `src/values/kind.sl`, `opcode.sl`, `constant_types.sl`, `constant.sl`, `constants.sl`, `constant_expressions.sl`, `inline_asm.sl` e `block_address.sl` adicionam constantes, expressões, assembly inline e endereços de bloco. |
| `src/metadata.sl` | Handles `Metadata` e `MetadataValue`, strings, nós e checagens de posse; `src/metadata/` adiciona `MetadataKind`, consultas de metadados, `NamedMetadata`, flags de módulo e anexos de metadados. |
| `src/debug.sl` | Handles de debug e `DIBuilder`; `src/debug/text.sl` analisa o texto de metadados do LLVM; `src/debug/scopes.sl`, `types.sl`, `derived.sl`, `composite.sl`, `type_array.sl`, `enumerator.sl`, `subrange.sl`, `subrange_type.sl`, `string_type.sl`, `type_builder.sl`, `module_debug.sl`, `variables.sl`, `locations.sl`, `attachments.sl` e `builder.sl` adicionam escopos, a superfície completa de tipos de debug, estado de debug do módulo, variáveis, expressões, localizações, registros de debug e anexo de subprogramas. |
| `src/builder.sl` | Posições com validação de epoch, ciclo de vida do `Builder` com dono; `src/builder/instructions.sl` adiciona constantes, chamadas e terminadores básicos; `src/builder/arithmetic.sl` e `integer_flags.sl` adicionam aritmética inteira e flags; `bitwise.sl`, `floating.sl`, `comparisons.sl`, `casts.sl`, `casts_pointer.sl` e `terminators.sl` adicionam bit a bit, ponto flutuante, comparações, casts e terminadores estendidos; `memory.sl`, `memory_options.sl`, `gep.sl`, `atomic.sl`, `intrinsics.sl`, `aggregate.sl`, `calls.sl` e `operand_checks.sl` adicionam builders de memória, GEP, atômicos, intrínsecos, agregados/vetores e chamadas por valor; `flags.sl` adiciona tipos de flag. |
| `src/ffi/` | Declarações FFI privadas, tipos de handle, conversões, buffers com dono, wrappers de contexto/tipos/módulos/funções/globais/enums/blocos/valores/builder/target machine/emissão/pass builder/JIT, epochs e testes unitários do FFI. |
| `tests/foundation.sl` | Testes de integração de consumidor para link, versão, erros e inicialização de targets. |
| `tests/targets.sl` | Testes de integração de consumidor para inicialização de targets, enumeração e busca no registro, resolução do host, flags de disponibilidade, normalização de triple, consultas de CPU do host e erros tipados de busca. |
| `tests/target_data.sl` | Testes de integração de consumidor para criação de `TargetData` com dono, round trips de layout, consultas escalares e de agregados, offsets de struct, espaços de endereço e tipos intptr, ordem de bytes, snapshots de módulo, erros de validação e criação/drop repetidos. |
| `tests/target_machine.sl` | Testes de integração de consumidor para enums de codegen, opções e validação de target machine, machines de host e cross-target, round trips de getters e layout de dados, `configure_module`, toggles, abort modes e atributos dependentes de target. |
| `tests/native_emission.sl` | Testes de integração de consumidor para `CodeGenFileType`, emissão host de objeto/assembly em O0 e O2, saída atômica de arquivos e preservação do destino, erros de compatibilidade, verificação, caminho e tipo de arquivo, saídas IR/bitcode/objeto/assembly juntas, determinismo e handles obsoletos após emissão. |
| `tests/native_link.sl` | Testes de integração de consumidor que linkam e executam o objeto emitido e o assembly emitido pelo driver do compilador host, verificando status de saída 42 e falhando claramente sem driver. |
| `tests/cross_target_emission.sl` | Testes de integração de consumidor que selecionam um target não host instalado com suporte a target machine e backend de assembly (AArch64 preferido), emitem um objeto e verificam campo machine ELF diferente do objeto host. |
| `tests/debug_object_emission.sl` | Testes de integração de consumidor que emitem um objeto host de um módulo de debug completo do `DIBuilder` e analisam a tabela de nomes de seções ELF para `.debug_info`, `.debug_abbrev` e `.debug_line`. |
| `tests/passes.sl` | Testes de integração de consumidor para validação de presets e opções, folding e DCE de pipelines, vetorização de loops, atributos `Os`/`Oz` do LLVM 23, erros de pipeline inválido preservando o módulo e barrando handles obsoletos, pipelines de função e vida útil do pipeline AA em execuções repetidas. |
| `tests/pass_pipeline_e2e.sl` | Teste de ponta a ponta de consumidor que otimiza um módulo de loop com cada preset, emite um objeto, linka e executa pelo driver do compilador host e verifica o código de saída 55. |
| `tests/jit.sl` | Testes de integração de consumidor para entrega de módulo construído em Seal, todas as assinaturas JIT tipadas, divergências de assinatura, símbolos duplicados e não resolvidos, IR e bitcode inválidos, link de objeto a partir de IR, suporte de debug e limpeza repetida do ciclo de vida. |
| `tests/hardening.sl` | Testes de endurecimento de release: loops de estresse de ciclo de vida de donos, módulos vazios e verificação repetida, larguras enormes e comprimentos zero, nomes Unicode longos, retargeting e buffers malformados, e famílias de handles obsoletos com erros tipados. |
| `tests/examples_acceptance.sl` | Testes de aceitação que executam cada pacote de exemplo independente em modo release via `seal run -p <package>` e verificam status de saída e marcadores de stdout. |
| `tests/context.sl` | Testes de integração de consumidor para criação de contexto, opções, controles de diagnóstico e segurança no drop. |
| `tests/types.sl` | Testes de integração de consumidor para construtores de tipos, impressão, identidade e erros de validação. |
| `tests/type_queries.sl` | Testes de integração de consumidor para tipos escalares e especiais estendidos, `TypeKind`, predicados, consultas detalhadas e erros de categoria errada. |
| `tests/scalable_vectors.sl` | Testes de integração de consumidor para grafias, consultas, composição, limites e contexto de vetores escaláveis. |
| `tests/structs.sl` | Testes de integração de consumidor para structs literais e identificados, busca nomeada, consultas, corpos, recursão e transições de packed. |
| `tests/target_ext.sl` | Testes de integração de consumidor para parâmetros de target extension, regras de contagem de nomes reconhecidos, consultas e erros de validação. |
| `tests/modules.sl` | Testes de integração de consumidor para posse de módulo, metadados, validação e segurança no drop. |
| `tests/io.sl` | Testes de integração de consumidor para `MemoryBuffer`, visões de bytes, validação e escrita atômica de arquivos. |
| `tests/module_output.sl` | Testes de integração de consumidor para saída de IR/bitcode do módulo, preservação atômica e verificação de funções. |
| `tests/module_input.sl` | Testes de integração de consumidor para parsing de IR e bitcode a partir de texto, bytes, arquivos e buffers, erros de parsing tipados e independência de contexto. |
| `tests/module_composition.sl` | Testes de integração de consumidor para clonagem de módulo, link, diagnósticos de símbolo duplicado, invalidação de epochs, assembly inline, isolamento de diagnósticos do chamador e segurança de exclusão de bloco com endereço de bloco após parsing e clonagem. |
| `tests/functions.sl` | Testes de integração de consumidor para declarações de funções, nomes, buscas, parâmetros e erros. |
| `tests/blocks.sl` | Testes de integração de consumidor para blocos básicos, falhas de verificação e impressão de IR do módulo. |
| `tests/values.sl` | Testes de integração de consumidor para handles tipados de valor, nomes, tipos, visões inteiras e erros de validação. |
| `tests/builder.sl` | Testes de integração de consumidor para posições, constantes, aritmética, branches, laços, chamadas, terminadores e ciclos de vida do builder. |
| `tests/builder_errors.sl` | Testes de integração de consumidor para validação do builder, regras de terminador, incompatibilidades de tipo e uso entre módulos/contextos. |
| `tests/constants.sl` | Testes de integração de consumidor para constantes escalares, byte, reais, strings, dados, structs, arrays, vetores, pointer auth, tamanho e alinhamento, consultas e erros. |
| `tests/constant_expressions.sl` | Testes de integração de consumidor para aritmética inteira, conversões, validação de GEP, expressões vetoriais, flags e erros. |
| `tests/inline_asm.sl` | Testes de integração de consumidor para construção de assembly inline, dialeto, flags e erros. |
| `tests/block_address.sl` | Testes de integração de consumidor para endereços de bloco com dono do módulo, consultas e erros de pertencimento. |
| `tests/metadata.sl` | Testes de integração de consumidor para strings, nós, tipos, tuplas, valores de metadados e posse de contexto. |
| `tests/metadata_named.sl` | Testes de integração de consumidor para busca, inserção, anexação de operandos, iteração e validação de metadados nomeados. |
| `tests/metadata_flags.sl` | Testes de integração de consumidor para comportamentos de flags de módulo, operações de adicionar/consultar/listar, duplicatas e validação. |
| `tests/metadata_attachments.sl` | Testes de integração de consumidor para anexos de metadados em instruções, funções, globais e valores genéricos. |
| `tests/debug_builder.sl` | Testes de integração de consumidor para `DIBuilder`, escopos, tipos básicos e de sub-rotina, variáveis, expressões, localizações, registros de debug, anexo de subprogramas, validação e ciclo de vida. |
| `tests/debug_types.sl` | Testes de integração de consumidor para handles de debug derivados, compostos, enumeração, subrange, string e array de tipos, compostos substituíveis, getters, validação de pai/tipo e erros entre contextos. |
| `tests/debug_module.sl` | Testes de integração de consumidor para flags de debug de módulo e remoção de debug, além de um módulo de debug completo e verificado com struct, variável global, subprograma, locais, acesso a membro e checagens de IR. |
| `tests/enums.sl` | Testes de integração de consumidor para códigos, nomes, igualdade e rejeição de códigos desconhecidos dos enums de propriedades. |
| `tests/function_properties.sl` | Testes de integração de consumidor para propriedades de função, grafia na IR, alinhamento, personalidade e erros de validação. |
| `tests/globals.sl` | Testes de integração de consumidor para globais, aliases, IFuncs, comdats, inicializadores, regras de exclusão, handles obsoletos e impressão de IR. |
| `tests/block_editing.sl` | Testes de integração de consumidor para inserção, movimentação, regras de exclusão, handles obsoletos, terminadores, predecessores e iteração de instruções. |
| `tests/generic_value.sl` | Testes de integração de consumidor para consultas, conversões e checagens de global obsoleto do `Value` universal. |
| `tests/attributes.sl` | Testes de integração de consumidor para o catálogo de atributos enum, criação e consultas de atributos e CRUD validado em função, parâmetro e call site. |
| `tests/builder_flags_comparisons.sl` | Testes de integração de consumidor para flags inteiras, operações bit a bit, aritmética de ponto flutuante, flags fast-math e comparações. |
| `tests/builder_casts.sl` | Testes de integração de consumidor para casts inteiros, flutuantes, de ponteiro e espaço de endereço, `freeze` e erros de validação. |
| `tests/builder_terminators.sl` | Testes de integração de consumidor para terminadores `switch`, `indirectbr`, `invoke`, `landingpad`, `resume` e `callbr` e erros de validação. |
| `tests/builder_memory.sl` | Testes de integração de consumidor para alloca, malloc/free, loads/stores com opções, strings globais, intrínsecos de memória, sync scopes e erros de validação. |
| `tests/builder_gep_atomics.sl` | Testes de integração de consumidor para builders/flags de GEP, struct GEP, fences, atomic RMW, opções de cmpxchg e erros de validação. |
| `tests/builder_aggregates.sl` | Testes de integração de consumidor para PHI/select/va_arg, operações de vetor e agregados, handles tipados e obsolescência. |
| `tests/builder_calls.sl` | Testes de integração de consumidor para chamadas diretas/indiretas por valor, invokes, callbr e erros de validação. |
| `tests/builder_instruction_utils.sl` | Testes de integração de consumidor para opcodes, pais, navegação entre irmãs, terminadores, tail-call kinds, RAUW, exclusão e obsolescência. |
| `docs/en/` | Documentação do usuário em inglês. |
| `docs/pt_br/` | Documentação do usuário em português do Brasil. |

[architecture.md](architecture.md) descreve as camadas, o modelo de erros, a
posse de memória, o portão de versão e a fundação atual. [context.md](context.md)
documenta a criação de contexto, opções e captura de diagnósticos.
[types.md](types.md) documenta os handles de tipo emprestados, construtores,
`TypeKind`, classificação e consultas.
[modules.md](modules.md) documenta a posse de módulos, metadados, validação de
data layout, verificação, impressão, saída de IR/bitcode, parsing, clonagem,
link e assembly inline. [io.md](io.md) documenta buffers de memória, métodos de
entrada e composição de módulos, escrita atômica de arquivos e a superfície
completa de saída de texto. [targets.md](targets.md) documenta inicialização de
targets, consultas de registro e host, `TargetData` com dono, consultas de
layout e `ByteOrder`. [target_machine.md](target_machine.md) documenta opções
de target machine, criação, getters, layouts de dados, configuração de módulo,
toggles e atributos de função dependentes de target. [codegen.md](codegen.md)
documenta emissão nativa de objeto e assembly, `CodeGenFileType`, portas de
validação, saída atômica de arquivos, invalidação de handles, comportamento
cross-target e de seções de debug, e notas de toolchain. [passes.md](passes.md)
documenta `PassBuilderOptions`, `PassPipelinePreset`, runners de pipeline de
módulo e função, tratamento de `Os`/`Oz` do LLVM 23, validação de pipelines,
handles obsoletos, mensagens de erro e um exemplo de ponta a ponta de
otimizar, emitir, linkar e executar.
[jit.md](jit.md) documenta o ciclo de vida do LLJIT com dono, entrega verificada
de IR/bitcode/módulo/objeto, erros de duplicata e busca, helpers tipados de
assinatura C, restrições de símbolos de objeto, regras de segurança e o exemplo
REPL.
[functions.md](functions.md) documenta
declarações de funções, parâmetros, propriedades e nomes. [blocks.md](blocks.md)
documenta blocos básicos, edição, consultas, epochs de exclusão e transições
entre declaração e definição. [values.md](values.md) documenta handles tipados
de valor, o `Value` universal e regras de nomeação. [globals.md](globals.md) documenta enums de propriedades, globais, aliases,
IFuncs, comdats e regras de handles obsoletos. [attributes.md](attributes.md)
documenta atributos, o catálogo enum e edição validada de função, parâmetro,
retorno e call site. [builder.md](builder.md) documenta posições do builder,
constantes, aritmética inteira e flutuante, flags, operações bit a bit,
comparações, casts, operações de memória, GEP, atômicos, intrínsecos de memória, agregados e vetores, chamadas genéricas, terminadores, utilitários de instrução e erros de validação.
[constants.md](constants.md) documenta constantes, expressões constantes,
assembly inline, endereços de bloco, valores de metadados e suas regras de
validação. [metadata.md](metadata.md) documenta tipos de metadados, metadados
nomeados, flags de módulo e anexos de metadados. [debug.md](debug.md) documenta
`DIBuilder`, escopos de debug, a superfície completa de tipos de debug, estado
de debug do módulo, variáveis, expressões, localizações de debug, registros de
debug e anexo de subprogramas. A camada FFI privada nunca faz parte da API
pública. [safety.md](safety.md) documenta posse, handles obsoletos, fronteiras
de validação e auditorias; [compatibility.md](compatibility.md) documenta
compatibilidade de LLVM/toolchain, versionamento, o snapshot de API e tarefas
de CI; [errors.md](errors.md) é a referência de tipos de erro e recuperação;
[cookbook.md](cookbook.md) traz receitas ligadas aos exemplos testados;
[examples.md](examples.md) indexa os pacotes de exemplo; e
[reference.md](reference.md) mapeia os módulos públicos e seus guias.

## Política de documentação

Toda feature concluída é documentada em `docs/en/` e `docs/pt_br/` na mesma
mudança. As duas pastas mantêm a mesma estrutura e os mesmos fatos. A
documentação descreve comportamento implementado. O trabalho planejado fica no
plano de implementação local, não aqui.

## Contrato de design

- A API pública usa apenas Seal seguro: structs, enums, traits, referências,
  slices, `String`, `Vec`, `Option`, `Result` e tipos da biblioteca padrão.
- A API pública nunca expõe ponteiros raw (`*raw`), handles C opacos ou tipos
  escalares C, e nunca exige que o chamador escreva `unsafe`.
- Posse e tempo de vida são garantidos por regiões do Seal. Objetos do LLVM
  com dono liberam seus recursos com `Drop`.
- Operações falíveis do LLVM retornam erros tipados em `Result` que preservam
  os diagnósticos do LLVM.
- Todas as declarações `extern "c"`, conversões de ponteiros raw e blocos
  `unsafe` ficam dentro da camada FFI interna privada.
- A biblioteca é confinada a uma única thread e não mantém estado global
  mutável.

Veja [architecture.md](architecture.md) para detalhes.
