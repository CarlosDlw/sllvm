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
`sllvm::error`, `sllvm::support`, `sllvm::targets`, `sllvm::target_machine`,
`sllvm::passes`, `sllvm::jit`, `sllvm::context`, `sllvm::types`,
`sllvm::modules`, `sllvm::functions`, `sllvm::blocks`, `sllvm::values`,
`sllvm::builder`, `sllvm::metadata`, `sllvm::debug`, `sllvm::enums`,
`sllvm::globals`, `sllvm::attributes` e `sllvm::io`.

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
| `ffi/target_registry.sl` | Enumeração raw de targets, busca, cópias de nome/descrição, flags de disponibilidade, triple/CPU/features do host e normalização de triple. |
| `ffi/target_data.sl` | Criação/snapshot/liberação raw de `TargetData`, cópias de string de layout, ordem de bytes, tamanhos de ponteiro, tipos intptr com contexto, tamanhos e alinhamentos de tipos, alinhamento preferido de global e consultas de offset de struct. |
| `ffi/target_machine.sl` | Criação, liberação e setters raw de opções de target machine; criação de machine com mapeamento de resultado nulo; getters de triple/CPU/features; criação de layout de dados com dono; toggles booleanos; validação de abort mode; e atributos de função dependentes de target. |
| `ffi/target_emission.sl` | Declaração e wrapper raw de `LLVMTargetMachineEmitToMemoryBuffer` com validação de tipo de arquivo, checagem de handles nulos, transferência de buffer com dono, liberação de buffer em falha e mensagens de erro copiadas ou sintetizadas. |
| `ffi/pass_builder.sl` | Criação, liberação e setters raw de opções do New Pass Manager, conversão de flags booleanas, instalação de ponteiro emprestado de AA com validação de buffer com dono, validação de faixa do limite de inliner, runners de passes de módulo e função, e cópia e liberação de mensagens de referências de erro consumidas. |
| `ffi/jit.sl` | Criação raw ORC/LLJIT pelo host ou por target machine consumida, liberação, consultas de target/layout/prefixo global/mangling, suporte de debug, preparação de IR/bitcode em contexto privado com configuração de target e verificação, transferência de módulo thread-safe, link de objeto com transferência de posse, busca de símbolo e classificação de erro de duplicata. |
| `ffi/jit_call.sl` | Wrappers tipados de chamada da ABI C para entradas `void`, `i32`, `i64` e `f64` com zero, um ou dois argumentos escalares, enviando todo cast de endereço e chamada por blocos `unsafe` privados. |
| `ffi/jit_tests.sl` | Testes unitários para handles JIT nulos, endereços chamáveis nulos, classificação de erro e falhas de criação do engine do host. |
| `ffi/memory_buffer.sl` | Wrapper interno `RawMemoryBuffer` com dono, carga por arquivo, transferência de buffer do LLVM com dono, visões de bytes e `Drop`. |
| `ffi/context.sl` | Criação e configuração de contexto, callback de diagnóstico, sink de diagnóstico com dono e captura delimitada do handler de diagnóstico. |
| `ffi/types.sl` | Construtores raw de tipos, validação de tipo, checagens de dono e impressão de tipos. |
| `ffi/type_queries.sl` | Consultas raw de categoria de tipo para larguras em bits, espaços de endereço, tipos de elemento, comprimentos de array e vetor, tipos de retorno de função e travessia de tipos contidos para checagens de recursão. |
| `ffi/special_types.sl` | Criação raw de vetores escaláveis e target extensions, validação de parâmetros e consultas. |
| `ffi/structs.sl` | Busca raw de tipos nomeados, consultas de struct e atualizações validadas de corpo de structs identificados. |
| `ffi/modules.sl` | Criação e descarte raw de módulos, acesso a metadados, verificação, impressão e validação de data layout. |
| `ffi/module_output.sl` | Escritor raw de bitcode para buffer de memória. |
| `ffi/module_input.sl` | Parsers raw de IR e bitcode com buffers não consumidos e captura delimitada de diagnóstico. |
| `ffi/module_composition.sl` | Clonagem e link raw de módulo com consumo da fonte, validação de mesmo contexto e captura delimitada de diagnóstico. |
| `ffi/module_inline_asm.sl` | Wrappers raw de leitura, escrita e anexação do assembly inline de módulo. |
| `ffi/module_block_addresses.sl` | Scanner iterativo de referências a endereço de bloco em valores, instruções, registros de debug e metadados de módulo. |
| `ffi/analysis.sl` | Verificação raw de função com obtenção de mensagem do verificador de módulo. |
| `ffi/functions.sl` | Criação, busca, nomeação, tipos de valor e acesso a parâmetros de funções raw. |
| `ffi/core_globals.sl` | Declarações C do LLVM 23.1 para valores globais, globais, aliases, IFuncs, comdats e consultas temporais/de uso. |
| `ffi/core_blocks.sl` | Declarações C do LLVM 23.1 para propriedades de função, edição de blocos, iteração de instruções e sucessores de terminador. |
| `ffi/epochs.sl` | Epochs por módulo para exclusão de valores globais, blocos e instruções, avanços conservadores de todas as categorias e pins de endereço de bloco. |
| `ffi/global_values.sl` | Wrappers raw de propriedades de valor global, checagens de uso, posse de operando de módulo e comdats. |
| `ffi/globals.sl` | Criação, busca, iteração, inicializador, exclusão e validação de alvo raw de variáveis globais, aliases e IFuncs. |
| `ffi/function_properties.sl` | Wrappers raw de convenção de chamada, nome de GC e personalidade de função. |
| `ffi/blocks.sl` | Anexar, iterar, nomear, buscar, inserir, mover, excluir, consultar instruções, sucessores e usos externos raw de blocos básicos. |
| `ffi/values.sl` | Tipo de valor, posse de contexto, checagens de constante, nomeação, suporte de tipos globais e impressão raw. |
| `ffi/constant_support.sl` | Validação compartilhada, helpers de tipo e cópia de bytes de constantes. |
| `ffi/constant_scalars.sl` | Construtores e consultas de constantes escalares, string, data array e tamanho. |
| `ffi/constant_composites.sl` | Constantes struct, array, vetor, pointer auth e endereço de bloco. |
| `ffi/constant_arithmetic.sl` | Expressões constantes de aritmética inteira. |
| `ffi/constant_casts.sl` | Expressões constantes de conversão e validação de larguras. |
| `ffi/constant_gep.sl` | Validação de GEP e expressões constantes de elemento e shuffle. |
| `ffi/inline_asm.sl` | Construção e consultas de assembly inline. |
| `ffi/metadata.sl` | Construção de strings/nós de metadados e consultas de valor de metadados. |
| `ffi/metadata_names.sl` | Validação compartilhada de nomes de metadados, nomes de metadados nomeados e chaves de flags de módulo. |
| `ffi/metadata_kinds.sl` | Ids de tipos de metadados, consultas diretas de tipo e classificação de tipo MDNode. |
| `ffi/named_metadata.sl` | Wrappers raw de busca, inserção, iteração, cópia de operandos e anexação de metadados nomeados. |
| `ffi/module_flags.sl` | Wrappers raw de cópia, busca e anexação validada de flags de módulo. |
| `ffi/metadata_attachments.sl` | Wrappers raw de anexos de metadados em instruções e objetos globais. |
| `ffi/core_debug.sl` | Declarações C do LLVM 23.1 para debug info, DIBuilder, metadados de debug e registros de debug. |
| `ffi/debug_builder.sl` | Ciclo de vida raw do DIBuilder, construtores de metadados de debug, inserção de registros e validação de flags de debug. |
| `ffi/debug_queries.sl` | Consultas raw de metadados de debug, extração de texto, acesso a operandos, anexo de localização de debug, consultas de subprograma e detecção de unidade de compilação. |
| `ffi/debug_types.sl` | Construtores raw de tipos de debug, getters, criação de array de tipos, substituição de composto, flags de debug de módulo, versão de metadados de debug e remoção. |
| `ffi/attributes.sl` | Criação, consultas e CRUD raw de atributos enum e string em funções e call sites. |
| `ffi/builder.sl` | Ciclo de vida, posições, constantes, aritmética, chamadas e terminadores básicos raw do builder. |
| `ffi/builder_integer.sl` | Wrappers raw de aritmética inteira com flags, deslocamentos e operações bit a bit. |
| `ffi/builder_float.sl` | Wrappers raw de aritmética de ponto flutuante e flags fast-math. |
| `ffi/builder_compare.sl` | Wrappers raw de comparações inteiras e flutuantes. |
| `ffi/builder_cast.sl` | Wrappers raw de casts e `freeze`. |
| `ffi/builder_terminators.sl` | Wrappers raw de `switch`, `indirectbr`, `invoke`, `resume`, `landingpad` e `callbr`. |
| `ffi/builder_memory.sl` | Wrappers raw de memória, alocação, opções de load/store, strings globais e intrínsecos de memória. |
| `ffi/builder_aggregate.sl` | Wrappers raw de GEP, agregados/vetores, PHI, select e va_arg. |
| `ffi/builder_atomic.sl` | Wrappers raw de fence, atomic RMW, cmpxchg e sync scopes. |
| `ffi/instruction_utils.sl` | Wrappers raw de inspeção de instrução, PHI incoming, tail call, exclusão e RAUW. |
| `ffi/core_ops.sl` | Helpers raw compartilhados de validação e nomeação para os builders e handles tipados da 3c. |
| `ffi/tests.sl` | Testes unitários da camada FFI privada. |
| `ffi/context_tests.sl` | Testes unitários do FFI de contexto e do sink de diagnóstico. |
| `ffi/io_tests.sl` | Testes unitários de carga de buffer de memória, visões de bytes, falhas de escrita atômica, saída de bitcode, verificação de função e captura delimitada de diagnóstico. |
| `ffi/module_io_tests.sl` | Testes unitários de parsing, clonagem, link e assembly inline raw de módulo, handles inválidos, buffers truncados e restauração do handler de diagnóstico. |
| `ffi/module_block_addresses_tests.sl` | Testes unitários da validação de handles nulos no scanner de endereço de bloco de módulo. |
| `ffi/types_tests.sl` | Testes unitários dos wrappers FFI de tipos e helpers de validação. |
| `ffi/type_queries_tests.sl` | Testes unitários dos wrappers FFI de consulta de tipos, limites de byte e erros de categoria errada. |
| `ffi/special_types_tests.sl` | Testes unitários dos wrappers FFI de vetores escaláveis e target extensions, regras de contagem de parâmetros e erros de categoria errada. |
| `ffi/structs_tests.sl` | Testes unitários de busca nomeada, consultas de struct, validação de corpo, rejeição de recursão e transições de packed. |
| `ffi/modules_tests.sl` | Testes unitários dos wrappers FFI de módulos e da cópia de strings por comprimento. |
| `ffi/functions_tests.sl` | Testes unitários dos wrappers FFI de funções e parâmetros. |
| `ffi/blocks_tests.sl` | Testes unitários dos wrappers FFI de blocos básicos. |
| `ffi/block_editing_tests.sl` | Testes unitários de edição de blocos, usos externos, iteração de instruções e sucessores de terminador. |
| `ffi/epochs_tests.sl` | Testes unitários dos epochs do módulo e do rastreamento de pins de bloco. |
| `ffi/globals_tests.sl` | Testes unitários de propriedades globais, usos, aliases, IFuncs, comdats e validação de índice. |
| `ffi/function_properties_tests.sl` | Testes unitários dos wrappers de convenção de chamada, nome de GC e personalidade. |
| `ffi/attributes_tests.sl` | Testes unitários dos wrappers raw de criação, consulta, validação e CRUD de atributos. |
| `ffi/values_tests.sl` | Testes unitários dos wrappers FFI de tipo de valor e constantes inteiras. |
| `ffi/builder_tests.sl` | Testes unitários dos wrappers FFI de builder, assinatura e bloco pai. |
| `ffi/builder_operations_tests.sl` | Testes unitários dos wrappers raw da 3c de builder, sync scope, agregados, atômicos e utilitários de instrução. |
| `ffi/debug_builder_tests.sl` | Testes unitários de handles raw do DIBuilder, validação de tipos e strings, registros de debug, consultas de debug e ciclo de vida do disposer. |
| `ffi/debug_types_tests.sl` | Testes unitários de construtores raw de tipos de debug, erros de validação, arrays de tipos, substituição e estado de debug do módulo. |
| `ffi/target_registry_tests.sl` | Testes unitários de handles nulos de target, busca com e sem mensagens, liberação de mensagem com dono, cópias de nome/descrição, nomes com NUL, conversão do enum de ordem de bytes e terminação do registro. |
| `ffi/target_data_tests.sl` | Testes unitários de handles nulos de TargetData/tipo/global, liberação de layout com dono, snapshots do layout emprestado do módulo, liberação da mensagem da string de layout, guardas de consultas raw e códigos inválidos de enum. |
| `ffi/target_machine_tests.sl` | Testes unitários de handles nulos de opções/machine/target, validação de códigos de opções e abort mode, mapeamento de resultado nulo na criação de machine, liberação de mensagens de getters, posse de layout de dados, toggles seguros contra nulo e validação de atributos dependentes de target. |
| `ffi/target_emission_tests.sl` | Testes unitários de handles nulos de emissão raw, códigos inválidos de tipo de arquivo rejeitados antes do LLVM, transferência de buffer com dono, liberação de buffer em resultado falho, síntese de mensagem ausente, liberação de mensagem do LLVM e avanços de todas as épocas. |
| `ffi/pass_builder_tests.sl` | Testes unitários de handles nulos de opções do pass builder, conversão de flags booleanas, pipelines AA vazios e com NUL, limites de inliner fora da faixa, checagens raw de handles nulos e obsoletos dos runners, mensagens de erro consumidas, fallback de mensagem ausente e avanços conservadores de épocas depois de chamadas de passes. |

Todo bloco `unsafe` documenta seu invariante: não nulo, dono vivo, inicializado
e argumentos corretos para a ABI.

## Fundação implementada

| Módulo | Itens públicos |
|--------|----------------|
| `root` | Reexporta `Error`, `ErrorKind`, `LlvmVersion`, `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, `is_supported_version`, `llvm_version`, `require_supported_version`, `initialize_targets`, `initialize_native_targets`, `Target`, `TargetData`, `ByteOrder`, `TargetMachine`, `TargetMachineOptions`, `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode`, `PassBuilderOptions`, `PassPipelinePreset`, `run_passes`, `run_passes_on_function`, `Context`, `ContextOptions`, `Diagnostic`, `DiagnosticSeverity`, `Type`, `TypeKind`, `Module`, `MemoryBuffer`, `write_file_atomic`, `Function`, `Parameter`, `BasicBlock`, `IntValue`, `FunctionValue`, `InstructionValue`, `PointerValue`, `StructValue`, `ArrayValue`, `VectorValue`, `Value`, `ConstantValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags`, `RealConstant`, `InlineAsmValue`, `InlineAsmDialect`, `BlockAddressValue`, `Metadata`, `MetadataKind`, `MetadataValue`, `NamedMetadata`, `ModuleFlag`, `DIBuilder`, `DIFile`, `DICompileUnit`, `DISubprogram`, `DILexicalBlock`, `DILexicalBlockFile`, `DINamespace`, `DIModule`, `DIImportedEntity`, `DIType`, `DIBasicType`, `DISubroutineType`, `DIExpression`, `DIGlobalVariable`, `DIGlobalVariableExpression`, `DILocalVariable`, `DILabel`, `DILocation`, `DIScope`, `DIDerivedType`, `DICompositeType`, `DITypeArray`, `DIEnumerator`, `DISubrange`, `DISubrangeType`, `DIStringType`, `DEBUG_METADATA_VERSION`, `debug_metadata_version`, `Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, `Comdat`, `FloatValue`, `Attribute`, `AttributeKind`, `AttributeLocation`, `EnumAttribute`, `IntPredicate`, `RealPredicate`, `AtomicOrdering`, `AtomicRMWBinOp`, `ModuleFlagBehavior`, `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`, `DebugFlag`, `DebugFlags`, `TailCallKind`, `LoadOptions`, `StoreOptions`, `AtomicCmpXchgOptions`, `FastMathFlags`, `IntegerArithmeticFlags` e `Builder`. |
| `error` | `ErrorKind` com `NulInString`, `InvalidUtf8`, `NullHandle`, `InvalidArgument`, `WrongOwner`, `VerifyFailed`, `EmitFailed`, `IoFailed`, `LinkFailed`, `PassPipelineFailed`, `UnsupportedVersion`, `LlvmMessage`, `JitFailed`, `JitLookupFailed`, `JitDuplicateSymbol` e `AllocationFailed`; `Error` com `new`, `with_message`, `kind`, `message` e `is`; `ErrorKind::name`. |
| `support` | `SUPPORTED_LLVM_MAJOR`, `SUPPORTED_LLVM_MINOR`, `LlvmVersion`, `llvm_version`, `is_supported_version` e `require_supported_version`. |
| `targets` | `initialize` e `initialize_native`; `Target` com `all`, `by_name`, `from_triple`, `host`, `name`, `description`, `has_jit`, `has_target_machine`, `has_asm_backend` e `is_same`; `host_triple`, `normalize_triple`, `host_cpu_name` e `host_cpu_features`; `TargetData` com `from_layout`, `from_module`, `layout_string`, `size_in_bits`, `store_size`, `abi_size`, `abi_alignment`, `call_frame_alignment`, `preferred_alignment`, `preferred_global_alignment`, `element_at_offset`, `offset_of_element`, `pointer_size`, `pointer_size_for_address_space`, `byte_order`, `intptr_type` e `intptr_type_for_address_space`; e `ByteOrder` de `enums`. |
| `target_machine` | `TargetMachineOptions` com `new`, `set_cpu`, `set_features`, `set_abi`, `set_optimization_level`, `set_relocation_mode` e `set_code_model`; `TargetMachine` com `new`, `target`, `triple`, `cpu`, `features`, `data_layout`, `configure_module`, `set_asm_verbosity`, `set_fast_isel`, `set_global_isel`, `set_global_isel_abort`, `set_machine_outliner`, `emit_to_memory_buffer`, `emit_object_to_memory_buffer`, `emit_assembly_to_memory_buffer`, `emit_to_file`, `emit_object_to_file` e `emit_assembly_to_file`; `CodeGenOptimizationLevel`, `CodeGenFileType`, `RelocationMode`, `CodeModel` e `GlobalISelAbortMode` de `enums`. |
| `passes` | `PassBuilderOptions` com `new`, `set_verify_each`, `set_debug_logging`, `set_aa_pipeline`, `set_loop_interleaving`, `set_loop_vectorization`, `set_slp_vectorization`, `set_loop_unrolling`, `set_forget_all_scev_in_loop_unroll`, `set_licm_mssa_opt_cap`, `set_licm_mssa_no_acc_for_promotion_cap`, `set_call_graph_profile`, `set_merge_functions` e `set_inliner_threshold`; `PassPipelinePreset` com `O0`, `O1`, `O2`, `O3`, `Os`, `Oz`, `name` e `pipeline`; `run_passes` e `run_passes_on_function`. |
| `jit` | `Jit` com `new_host`, `new`, `triple`, `data_layout`, `global_prefix`, `mangled_name`, `enable_debug_support`, `add_ir`, `add_bitcode`, `add_module`, `add_object` e `lookup`; `JitSymbol` com `name`, `signature`, `jit`, `call_void`, `call_i32`, `call_i32_with`, `call_i32_with_two`, `call_i64`, `call_i64_with`, `call_i64_with_two`, `call_f64`, `call_f64_with` e `call_f64_with_two`; `JitSignature` com `Void`, `I32`, `I32FromI32`, `I32FromI32I32`, `I64`, `I64FromI64`, `I64FromI64I64`, `F64`, `F64FromF64`, `F64FromF64F64` e `Unsupported`, mais `name`, `display_name` e `is_supported`. |
| `context` | `Context` com `new`, `with_options`, `set_discard_value_names`, `should_discard_value_names`, `sync_scope_id`, `enable_diagnostics`, `disable_diagnostics`, `diagnostics_enabled`, `diagnostic_count`, `take_diagnostics`, `clear_diagnostics` e `discarded_diagnostic_count`; `ContextOptions`; `Diagnostic` com `severity` e `message`; `DiagnosticSeverity`. |
| `types` | `Type` com `context`, `is_same`, `print_to_string`, `kind`, predicados de classificação, consultas detalhadas, `set_struct_body`, consultas de struct e consultas de target extension; `TypeKind` com `name`, `label` e saída formatada; construtores em `Context`: `void_type`, `int1_type`, `int8_type`, `int16_type`, `int32_type`, `int64_type`, `int128_type`, `int_type`, `byte_type`, `half_type`, `bfloat_type`, `float_type`, `double_type`, `x86_fp80_type`, `fp128_type`, `ppc_fp128_type`, `label_type`, `metadata_type`, `token_type`, `x86_amx_type`, `pointer_type`, `pointer_type_with_address_space`, `function_type`, `struct_type`, `opaque_struct_type`, `array_type`, `vector_type`, `scalable_vector_type` e `target_ext_type`, além da busca `named_type`. |
| `modules` | `Module` com `new`, `context`, `identifier`, `set_identifier`, `source_filename`, `set_source_filename`, `target_triple`, `set_target_triple`, `data_layout`, `set_data_layout`, `verify`, `print_to_string`, `write_ir_to_file`, `write_bitcode_to_memory_buffer`, `write_bitcode_to_file`, `parse_ir`, `parse_ir_file`, `parse_ir_buffer`, `parse_bitcode`, `parse_bitcode_file`, `parse_bitcode_buffer`, `clone`, `link_from`, `inline_asm`, `set_inline_asm` e `append_inline_asm`. |
| `io` | `MemoryBuffer` com `from_bytes`, `from_file`, `len`, `is_empty`, `bytes` e `to_vec`, incluindo posse sem cópia de buffers emitidos; `write_file_atomic`. |
| `functions` | `Function` com `name`, `set_name`, `function_type`, `verify`, `is_declaration`, `is_definition`, `is_same`, `param_count`, `param`, `to_value`, propriedades de linkage/visibility/DLL/unnamed/alinhamento/seção/convenção de chamada/GC/personalidade/comdat, `add_target_dependent_attr` e acesso a propriedades via `Value`; `Parameter` com `name`, `set_name`, `param_type`, `is_same` e `to_value`; métodos em `Module`: `add_function`, `function_count`, `function_at` e `named_function`. |
| `enums` | `Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`, `ThreadLocalMode`, `ComdatSelectionKind`, `IntPredicate`, `RealPredicate`, `AtomicOrdering`, `AtomicRMWBinOp`, `TailCallKind`, `CodeGenOptimizationLevel`, `RelocationMode`, `CodeModel`, `GlobalISelAbortMode` e `ByteOrder` com `code`, `name`, igualdade incluindo `Unknown(u32)` e `Format`. |
| `attributes` | `Attribute`, `AttributeKind`, `AttributeLocation` e `EnumAttribute`; construtores em contexto; consultas; e CRUD validado em funções, parâmetros, retornos e call sites. |
| `globals` | `GlobalVariable`, `GlobalAlias`, `GlobalIFunc` e `Comdat`; criação, busca, iteração por contagem/índice, espaços de endereço, propriedades, inicializadores, estado thread-local/inicialização externa, acesso a aliasee/resolver, exclusão validada e conversões para `Value`. |
| `blocks` | `BasicBlock` com `name`, `set_name`, `is_same`, `to_value`, `function`, `next_block`, `previous_block`, `terminator`, `instruction_count`, `first_instruction`, `last_instruction`, `instruction_at`, `predecessor_count` e `predecessor_at`; métodos em `Function`: `basic_block_count`, `append_basic_block`, `insert_basic_block_before`, `insert_basic_block_after`, `last_basic_block`, `move_basic_block_before`, `move_basic_block_after`, `delete_basic_block`, `entry_block`, `basic_block_at` e `named_basic_block`. |
| `values` | Handles `IntValue`, `FloatValue`, `FunctionValue`, `InstructionValue`, `PointerValue`, `StructValue`, `ArrayValue`, `VectorValue` e `Value` universal; utilitários de inspeção e edição de instruções (`opcode`, `parent_block`, `next_instruction`, `previous_instruction`, `is_terminator`, `erase_from_parent`, `replace_all_uses_with`, helpers de PHI incoming, `tail_call_kind`/`set_tail_call_kind`); `ConstantValue`, `InlineAsmValue`, `BlockAddressValue`, `ValueKind`, `Opcode`, `GEPNoWrapFlags`, `RealConstant` e `InlineAsmDialect`; `ConstantValue::to_value`, construtores de constantes em `Context` e `Function::block_address`; `Module::value_of_constant`. |
| `metadata` | Handles `Metadata`, `MetadataValue`, `MetadataKind`, `NamedMetadata` e `ModuleFlag`; `Context::md_string`, `md_node`, `md_tuple`, `metadata_as_value` e `metadata_kind_id`; consultas de tipo/string/nó/operando/impressão em `Metadata`; busca/inserção/iteração/operandos/anexação de metadados nomeados do módulo; flags de módulo (`add_module_flag`, `module_flag`, `module_flags`); anexos de metadados em `Value`, `InstructionValue`, `Function` e `GlobalVariable`; `ModuleFlagBehavior` em `enums` e exportações do root. |
| `debug` | Ciclo de vida do `DIBuilder` (`new`, `new_disallow_unresolved`, `finalize`, `finalize_subprogram`), escopos de debug, a superfície completa de tipos de debug (básico, sub-rotina, derivado, composto, array de tipos, enumerador, subrange, string, declaração futura, composto substituível e substituição), estado de debug do módulo (`debug_metadata_version`, `strip_debug_info`, flags tipadas de debug-info/DWARF), variáveis, expressões, localizações, labels, entidades importadas, registros de debug, anexo de subprograma em funções e consultas de metadados de debug; `DWARFSourceLanguage`, `DWARFEmissionKind`, `ChecksumKind`, `TypeEncoding`, `DebugFlag` e `DebugFlags` em `enums` e exportações do root. |
| `builder` | `Builder` com `new`, `context`, `insertion_block`, `position_at_end`, `position_before`, `clear_insertion_point`, `int_constant`, `float_constant`, aritmética inteira e flags, operações bit a bit, aritmética de ponto flutuante e flags fast-math, `build_icmp`, `build_fcmp`, todos os casts e `build_freeze`, `build_call`, `build_ret`, `build_ret_void`, `build_ret_float`, `build_br`, `build_condbr`, `build_switch`, `build_indirectbr`, `build_invoke`, `build_landingpad`, `build_resume`, `build_callbr`, `build_callbr_inline_asm`, `build_unreachable`, builders de memória (`build_alloca`, `build_array_alloca`, `build_malloc`, `build_array_malloc`, `build_free`, `build_load`, `build_load_with_options`, `build_store`, `build_store_with_options`, `build_global_string`), builders de GEP (`build_gep`, `build_in_bounds_gep`, `build_gep_with_flags`, `build_struct_gep`), builders atômicos (`build_fence`, `build_atomic_rmw`, `build_atomic_cmpxchg`), intrínsecos de memória (`build_memset`, `build_memcpy`, `build_memmove`), builders de agregados/vetores (`build_phi`, `build_select`, `build_va_arg`, `build_extract_element`, `build_insert_element`, `build_shuffle_vector`, `build_extract_value`, `build_insert_value`), builders de chamada por valor (`build_call_with_values`, `build_indirect_call`, `build_invoke_with_values`, `build_indirect_invoke`, `build_callbr_with_values`, `build_callbr_inline_asm_with_values`); `FastMathFlags`, `IntegerArithmeticFlags`, `LoadOptions`, `StoreOptions` e `AtomicCmpXchgOptions`. |

`ErrorKind` implementa `Copy`, `Clone`, `PartialEq`, `Eq`, `Format<Human>` e
`Format<Developer>`. `Error` implementa `Format<Human>`, `Format<Developer>` e
`std::error::Error`. `LlvmVersion` tem os campos públicos `major`, `minor` e
`patch` e implementa `Copy`, `Clone`, `PartialEq`, `Eq`, `Format<Human>` e
`Format<Developer>`. `ContextOptions` tem os campos públicos
`discard_value_names` e `capture_diagnostics` e implementa `Copy`, `Clone`,
`PartialEq` e `Eq`. `Context` implementa `Drop`. `DiagnosticSeverity`
implementa `Copy`, `Clone`, `PartialEq`, `Eq`, `Format<Human>` e
`Format<Developer>`; `Diagnostic` implementa `Format<Human>` e
`Format<Developer>`. `Type<'ctx>` é um handle emprestado `Copy` e `Clone`
ligado à região do seu contexto. `Module<'ctx>` é dono do seu módulo do LLVM,
empresta o contexto e implementa `Drop`. `Function<'m, 'ctx>`,
`Parameter<'m, 'ctx>` e `BasicBlock<'m, 'ctx>` são handles emprestados `Copy`
e `Clone` ligados às regiões do módulo e do contexto. `IntValue<'m, 'ctx>`,
`FunctionValue<'m, 'ctx>`, `InstructionValue<'m, 'ctx>`, `Value<'m, 'ctx>`,
`GlobalVariable<'m, 'ctx>`, `GlobalAlias<'m, 'ctx>`,
`GlobalIFunc<'m, 'ctx>` e `Comdat<'m, 'ctx>` são handles emprestados `Copy` e
`Clone` ligados às regiões do módulo e do contexto. `Target` é um handle
emprestado `Copy` e `Clone` sobre o registro global do processo do LLVM.
`TargetData` é dono de um layout de dados do LLVM independentemente de todo
contexto e módulo e implementa `Drop`. `TargetMachineOptions` e
`TargetMachine` são donos de suas alocações do LLVM independentemente de todo
contexto e módulo e implementam `Drop`. `MemoryBuffer` é dono de um buffer de
memória do LLVM independentemente de todo contexto e implementa `Drop`. Enums
de propriedades, enums de codegen e `ByteOrder` são valores `Copy` com
`PartialEq` e `Eq`.
`Builder<'m, 'ctx>` é dono do seu builder do LLVM, empresta o módulo e
implementa `Drop`.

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
target vira `InvalidArgument` com a mensagem copiada do LLVM quando existe. Falhas de
buffer de memória e de arquivo viram `IoFailed` com a operação, o caminho, a
mensagem do SO e o código bruto do SO quando disponível; caminhos e nomes de
buffer inválidos usam `InvalidArgument`, e bytes NUL internos usam
`NulInString`. IR ou bitcode inválido retorna `InvalidArgument` com
diagnósticos copiados do parsing; falhas de link de módulo retornam
`LinkFailed` com o diagnóstico capturado do LLVM. A emissão rejeita tipo de
arquivo desconhecido com `InvalidArgument`, módulo sem configuração ou com
triple/data layout incompatível e falhas do emissor LLVM com `EmitFailed` e
mensagem explícita (ou `target machine emission failed` quando o LLVM não
fornece mensagem); módulos inválidos retornam `VerifyFailed` antes do emissor.

Erros do chamador nunca viram comportamento indefinido, asserções do LLVM ou
fallbacks silenciosos. Os métodos públicos desta fundação retornam erros para
entrada inválida e não entram em pânico em falhas recuperáveis pelo chamador.
A validação de target machine reporta triples vazios, desconhecidos ou
incompatíveis, falta de suporte a target machine, códigos de codegen
desconhecidos, nomes de atributo vazios e handles de função obsoletos como
`InvalidArgument` com mensagens explícitas; bytes NUL usam `NulInString`.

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
  que os libera com `LLVMDisposeMemoryBuffer` no drop. O `MemoryBuffer`
  público é dono de um buffer raw, retorna uma visão emprestada de bytes ou um
  `Vec<u8>` copiado e libera exatamente uma vez;
- a saída atômica de arquivo grava um arquivo irmão `path.sllvm-tmp.N` com
  criação exclusiva, sincroniza, fecha, renomeia sobre o destino e o remove em
  falha preservando o destino anterior. O bitcode sempre é gerado em buffer de
  memória e copiado antes da saída atômica; o escritor de bitcode por caminho
  do LLVM não é usado;
- a captura delimitada de diagnóstico salva o handler e o payload do contexto,
  instala um sink interno e restaura ambos no fim ou no drop sem perturbar os
  diagnósticos em buffer. Parsing de IR/bitcode e link de módulo usam essa
  captura, então diagnósticos do chamador nunca recebem mensagens do parser ou
  do linker;
- o parsing de módulo usa buffers de memória não consumidos e libera mensagens
  de parsing em todos os caminhos. O link consome o módulo fonte em todos os
  resultados porque o LLVM o destrói; o destino avança todos os epochs de
  handles;
- a exclusão de bloco varre constantes, instruções, registros de debug e
  metadados vivos do módulo em busca de referências a endereço de bloco; falhas
  de alocação do scanner falham fechadas com `AllocationFailed` em vez de
  excluir um bloco possivelmente referenciado;
- falhas de alocação nas conversões Seal são mapeadas para `AllocationFailed`;
- strings C vazias e buffers de memória vazios são válidos; bytes NUL internos
  são rejeitados antes de chegar ao LLVM.

## Contexto e diagnósticos

`Context` é dono de um `LLVMContextRef` e o libera exatamente uma vez com
`LLVMContextDispose` no `Drop`. O wrapper público guarda o handle raw e um sink
de diagnóstico com dono em campos privados; nenhum tipo FFI aparece em campo,
assinatura ou alias público.

- `Context::new()` usa `ContextOptions` padrão.
- `Context::with_options(options)` aplica `discard_value_names` e
  `capture_diagnostics` na criação. Se o sink foi alocado mas a criação do
  contexto falha, o sink é descartado antes de retornar o erro.
- `set_discard_value_names` e `should_discard_value_names` definem e consultam
  a flag por contexto. A configuração é isolada entre contextos.
- `enable_diagnostics` instala um callback C cujo payload `void *` aponta para
  o `DiagnosticSink` com dono no heap. `disable_diagnostics` limpa o handler e
  restaura o handler padrão do LLVM; diagnósticos em buffer permanecem até
  serem retirados ou limpos.
- O callback copia cada descrição com o disposer do LLVM e a acrescenta ao
  sink. Ele nunca entra em pânico através da fronteira C: falhas de alocação
  incrementam o contador de descartados, e UTF-8 inválido é registrado de forma
  explícita como o texto do erro de conversão.
- `take_diagnostics` retorna um `Vec<Diagnostic>` na ordem de captura ou
  `AllocationFailed` quando o vetor de resultado não pode ser alocado, mantendo
  o buffer intacto. `clear_diagnostics` descarta as entradas em buffer.
- `Drop` remove o callback antes de liberar o contexto e antes de liberar a
  alocação do sink.

O ponteiro do sink permanece estável porque é uma alocação separada no heap;
um valor de contexto pode se mover sem invalidar o payload de um callback
instalado. Os diagnósticos são opcionais, então um contexto padrão mantém o
handler normal do LLVM. O helper interno `DiagnosticCapture` salva o handler e
o payload atuais, instala um sink temporário e restaura ambos em `finish` ou
`Drop`; é usado pelo parsing e link de módulos e por testes internos.

## Buffers de memória e saída de arquivos

`MemoryBuffer` é independente de todo contexto do LLVM. `from_bytes` copia a
entrada para um buffer do LLVM, `from_file` lê um arquivo completo, `bytes`
empresta uma visão durante o empréstimo do buffer, `to_vec` copia todos os
bytes e `len`/`is_empty` informam o tamanho. Nomes e caminhos vazios retornam
`InvalidArgument`; bytes NUL internos retornam `NulInString`; falhas de abertura
de arquivo retornam `IoFailed`; falhas de alocação retornam
`AllocationFailed`.

`io::write_file_atomic(path, bytes)` grava um arquivo temporário irmão com
criação exclusiva em uma busca limitada de `path.sllvm-tmp.0` até
`path.sllvm-tmp.1023`, grava todos os bytes, chama `sync_all`, fecha e renomeia
sobre `path`. Qualquer falha remove o temporário e retorna `IoFailed` com
detalhes de limpeza quando a remoção também falha. Diretórios pais nunca são
criados. A saída de IR do módulo imprime e grava atomicamente; a saída de
bitcode usa `LLVMWriteBitcodeToMemoryBuffer` e então copia para o escritor
atômico. Esses métodos de saída nunca verificam o módulo implicitamente.

A entrada de módulos usa `LLVMParseIRInContext2` e
`LLVMParseBitcodeInContext2` sem consumir o buffer. Texto IR rejeita bytes NUL
internos; bytes de bitcode arbitrários são aceitos. Módulos parseados
emprestam o contexto fornecido, usam o nome do buffer de memória como
identificador inicial, preservam `source_filename` e capturam diagnósticos de
parsing sem tocar nos diagnósticos do chamador. A clonagem usa
`LLVMCloneModule` com estado de epochs novo. O link usa `LLVMLinkModules2`,
valida contextos iguais, consome a fonte por valor, retorna `LinkFailed` com
diagnósticos capturados e avança todos os epochs do destino; links com falha
não são transacionais. O assembly inline de módulo usa
`LLVMGetModuleInlineAsm`/`LLVMSetModuleInlineAsm2`/`LLVMAppendModuleInlineAsm`,
rejeita bytes NUL internos, limpa com set vazio e trata append vazio como
no-op.

## Tipos

`Type<'ctx>` é um handle emprestado `Copy` cuja região o liga ao `Context`
dono; o LLVM é dono e deduplica o tipo durante a vida do contexto. `context()`
retorna o dono, `is_same(other)` compara a identidade do tipo no LLVM,
`print_to_string()` retorna a grafia do LLVM em uma `String` com dono e
`kind()` retorna `TypeKind`. `TypeKind` espelha `LLVMTypeKind`, implementa
`Copy`, `Clone`, `PartialEq` e `Eq`, e preserva valores desconhecidos em
`Unknown(u32)`.

Os construtores ficam em `Context` e retornam `Result<Type<'ctx>, Error>`:
`void_type`, `int1_type`, `int8_type`, `int16_type`, `int32_type`,
`int64_type`, `int128_type`, `int_type`, `byte_type`, `half_type`,
`bfloat_type`, `float_type`, `double_type`, `x86_fp80_type`, `fp128_type`,
`ppc_fp128_type`, `label_type`, `metadata_type`, `token_type`,
`x86_amx_type`, `pointer_type`, `pointer_type_with_address_space`,
`function_type`, `struct_type`, `opaque_struct_type`, `array_type`,
`vector_type`, `scalable_vector_type` e `target_ext_type`;
`Context::named_type(name)` busca um tipo nomeado registrado. A implementação
é dividida em `types/scalars.sl`, `types/special.sl`, `types/compound.sl`,
`types/structs.sl`, `types/target_ext.sl`, `types/kind.sl` e
`types/queries.sl`.

Predicados de classificação consultam o kind ou a sizedness do LLVM sem modo
de falha. Consultas detalhadas validam a categoria primeiro: largura de
inteiro e byte, espaço de endereço de ponteiro, tipo de elemento de array e
vetor, comprimento de array e vetor, tipo de retorno, contagem de parâmetros,
tipos de parâmetros e flag vararg de função, nome de struct, contagem de
campos, tipos de campo, tipo de campo por índice e flags packed/opaque/literal,
e nome de target extension, parâmetros de tipo e parâmetros inteiros.
Categorias erradas retornam `ErrorKind::InvalidArgument` com a mensagem
documentada `type is not ... type` antes de chamar o LLVM.

A validação pública roda antes das chamadas ao LLVM: larguras de inteiro e
byte devem estar em `1..=8388608`; tipos de retorno e parâmetro de função,
campos de struct, elementos de array e elementos de vetor são checados contra
as regras de categoria e sizedness do LLVM; contagens de vetor devem ser não
zero; nomes de struct opaca rejeitam bytes NUL internos. Corpos de struct
identificado rejeitam struct literal, campos inválidos ou estrangeiros,
recursão direta ou indireta por tipos contidos e transição packed para não
packed antes de chamar `LLVMStructSetBody`. A construção de target extension
impõe as contagens exatas de parâmetros do LLVM para `aarch64.svcount`,
`riscv.vector.tuple`, `amdgcn.named.barrier` e `amdgpu.stridemark` antes de
chamar `LLVMTargetExtTypeInContext`. Tipos passados de outro contexto retornam
`ErrorKind::WrongOwner` com `type belongs to a different LLVM context`.
Entrada inválida retorna `ErrorKind::InvalidArgument` ou
`ErrorKind::NulInString` com a mensagem documentada em vez de chegar a uma
asserção do LLVM.

## Módulos

`Module<'ctx>` é dono de um `LLVMModuleRef` e o libera exatamente uma vez com
`LLVMDisposeModule` no `Drop`. O wrapper público guarda a referência ao
contexto e o handle raw privado; nenhum tipo FFI aparece em campo, assinatura
ou alias público. `Module::new(&context, name)` cria um módulo cujo
identificador e cujo nome de arquivo fonte começam como `name` (comportamento
do construtor do LLVM).

- `context()` retorna o contexto dono.
- `identifier`/`set_identifier`, `source_filename`/`set_source_filename`,
  `target_triple`/`set_target_triple` e `data_layout`/`set_data_layout` leem e
  escrevem os metadados do módulo. Getters retornam cópias `String` com dono;
  setters exigem módulo mutável e rejeitam bytes NUL internos.
- Os getters de identificador e nome de arquivo fonte usam o parâmetro de
  comprimento do LLVM e copiam a faixa exata de bytes; UTF-8 inválido vira
  `InvalidUtf8`.
- `set_data_layout` valida pelo parser de IR do LLVM em um contexto temporário
  isolado antes de chamar `LLVMSetDataLayout`, porque o setter C aborta o
  processo com layouts malformados. Aspas, barras invertidas e ASCII não
  imprimível são rejeitados antes do parsing. Falhas de parsing retornam
  `InvalidArgument` com o erro copiado do LLVM e mantêm o layout anterior.
- O contexto temporário, o módulo temporário, o buffer de memória e a mensagem
  de erro são liberados em sucesso e em todos os caminhos de erro.
- `verify()` executa `LLVMVerifyModule` com `LLVMReturnStatusAction` e retorna
  `Ok(())` ou `VerifyFailed` com a mensagem copiada do LLVM. Não modifica o
  módulo. `print_to_string()` copia a string com dono devolvida por
  `LLVMPrintModuleToString` e libera a alocação do LLVM em todos os caminhos.
- `write_ir_to_file` imprime a IR e a grava atomicamente;
  `write_bitcode_to_memory_buffer` retorna um buffer independente com dono; e
  `write_bitcode_to_file` copia o bitcode para `io::write_file_atomic`. Nenhum
  desses métodos verifica o módulo implicitamente.
- `parse_ir`, `parse_ir_file` e `parse_ir_buffer` fazem parsing de texto IR;
  `parse_bitcode`, `parse_bitcode_file` e `parse_bitcode_buffer` fazem parsing
  de bitcode. Buffers são emprestados só durante a chamada e nunca consumidos;
  entrada inválida retorna `InvalidArgument` com diagnósticos copiados e erros
  de arquivo retornam `IoFailed`. Diagnósticos do chamador ficam inalterados
  pela captura delimitada.
- `clone()` cria um módulo independente no mesmo contexto com estado de epochs
  novo. `link_from(source)` consome a fonte por valor, rejeita contextos
  estrangeiros com `WrongOwner`, retorna `LinkFailed` com diagnósticos
  capturados em conflitos e avança todos os epochs do destino antes de
  retornar; links com falha não são transacionais e os chamadores devem
  recarregar handles e verificar.
- `inline_asm`, `set_inline_asm` e `append_inline_asm` acessam o assembly
  inline de nível de módulo. Bytes NUL internos retornam `NulInString`; set
  vazio limpa e append vazio não faz nada. O LLVM pode normalizar texto não
  vazio com quebras de linha.

A referência ao contexto em `Module<'ctx>` impede descartar ou emprestar o
contexto mutavelmente enquanto um módulo está vivo. Depois que o módulo é
descartado, o contexto volta a ser utilizável.

## Funções, parâmetros e blocos básicos

`Function<'m, 'ctx>` e `Parameter<'m, 'ctx>` são do LLVM dentro do módulo e são
handles emprestados, não liberadores. `BasicBlock<'m, 'ctx>` é do LLVM dentro da
sua função. São `Copy` e `Clone`, ligados à região do módulo, e não têm `Drop`.
Descartar o módulo enquanto um deles está vivo é erro de compilação. Todos os
métodos de handle que mutam estado usam empréstimo compartilhado do
módulo/função, então handles coexistem; os setters de metadados do módulo
continuam `*mut Module` e conflitam com handles vivos por design.

- `module.add_function(name, function_type)` valida posse do contexto
  (`WrongOwner`), categoria de tipo de função (`InvalidArgument`,
  `type is not a function type`) e bytes NUL (`NulInString`) antes de chamar o
  LLVM. Nome vazio cria função sem nome que `named_function` não encontra;
  sufixos numéricos tornam nomes duplicados únicos.
- `function_count`, `function_at` e `named_function` expõem ordem do módulo e
  busca por nome exato. `function_at` retorna `Option`; `named_function` retorna
  `Result<Option<...>>` para reportar nomes com NUL.
- `Function::function_type` e `Parameter::param_type` retornam `Type<'ctx>` no
  mesmo contexto. `Function::verify` chama `LLVMVerifyFunction` com
  `LLVMReturnStatusAction`; em falha obtém a mensagem copiada de
  `LLVMVerifyModule` sem invocar o handler de diagnóstico do contexto. As duas
  chamadas deixam função, módulo, handler, payload e diagnósticos em buffer
  inalterados. `Function::param` checa limites e retorna `InvalidArgument` com
  `parameter index N is out of bounds` antes de chamar o LLVM.
- `Function::append_basic_block` cria blocos; o primeiro bloco transforma uma
  declaração em definição e vira `entry_block()`. `basic_block_count`,
  `entry_block`, `last_basic_block`, `basic_block_at` e `named_basic_block`
  cobrem travessia e busca por nome exato. Nomes aceitam Unicode e string
  vazia; bytes NUL internos são rejeitados sem mudar o estado.
- `insert_basic_block_before`, `insert_basic_block_after`,
  `move_basic_block_before` e `move_basic_block_after` validam pertencimento à
  função e ao módulo antes do LLVM. Consultas de `BasicBlock` expõem `function`,
  vizinhos, terminador, contagem/primeira/última/por índice de instruções e
  contagem/índice de predecessores caminhando pelos sucessores vivos dos
  terminadores.
- `delete_basic_block` é atômico: rejeita blocos com usos externos de bloco ou
  de instrução (`basic block is still used`) e blocos referenciados por qualquer
  constante de endereço de bloco (`basic block has a block address`) antes de o
  LLVM liberar. A verificação de endereço de bloco consulta o estado de pins do
  módulo e varre valores, instruções, registros de debug e metadados vivos,
  então constantes importadas por parsing, clonagem ou link são cobertas.
  Excluir o único bloco deixa uma declaração.
- `Function`, `Parameter` e `BasicBlock` comparam identidade com `is_same`;
  nomes são lidos como cópias `String` com dono pelo helper FFI de comprimento
  exato. Propriedades de função cobrem linkage, visibility, DLL storage,
  unnamed address, alinhamento, seção, convenção de chamada, nome de GC,
  personalidade e comdat com enums tipados e valores validados.
- Nenhuma assinatura pública expõe ponteiro raw, handle C ou `unsafe`.

As structs `Function` e `Parameter` mantêm privados o handle raw, o módulo dono
e a referência ao contexto; `BasicBlock` mantém privados o handle raw e o módulo
dono. As camadas privadas `ffi/functions.sl`, `ffi/function_properties.sl` e
`ffi/blocks.sl` validam handles nulos, contexto dono, tipos de valor,
terminadores e bytes NUL e não liberam nada porque o LLVM é dono dessas
entidades.

## Enums, globais e epochs de exclusão

`Module` é dono de variáveis globais, aliases, IFuncs, comdats e do estado
privado de epochs/pins. `GlobalVariable`, `GlobalAlias` e `GlobalIFunc` são
handles emprestados `Copy`; `Comdat` é um handle emprestado compartilhado por
funções e variáveis globais. A criação valida categorias de tipo de valor,
posse de contexto, ponteiro/alvo e espaço de endereço de alias, função/retorno
ponteiro de resolver de IFunc e nomes com NUL. Busca e iteração no módulo
fornecem `named_*`, `*_count` e `*_at` para cada categoria, e `Module::comdat`
busca ou insere por nome.

Variáveis globais expõem propriedades, flags de constante/thread-local/
incialização externa, get/set/clear de inicializador, anexar/consultar/limpar
comdat e exclusão validada. `set_initializer` valida contexto, módulo,
constância e tipo exato antes do LLVM. Aliases expõem get/set de alvo e
propriedades comuns; o LLVM 23.1 não tem API de exclusão de alias, então nenhuma
é exposta. IFuncs expõem get/set de resolver e exclusão validada. A exclusão
rejeita globais e IFuncs usados com `global variable is still used` ou
`global ifunc is still used` porque o LLVM abortaria ao excluir usado.

O estado privado `ffi/epochs.sl` mantém contadores monotônicos `global_epoch`,
`block_epoch` e `instruction_epoch` e uma lista de pins de endereço de bloco.
Cada handle público captura o epoch de sua categoria ou o pin de bloco na
criação; as operações checam o epoch antes de desreferenciar o LLVM. Excluir um
global ou IFunc avança o epoch global e invalida todos os handles de valor
global de forma conservadora; excluir um bloco avança os epochs de bloco e de
instrução e invalida handles de bloco, instrução e posição do builder.
Constantes de endereço de bloco criadas por `Function::block_address` fixam o
bloco porque o LLVM não as registra na lista de usos do bloco; a exclusão também
varre valores, instruções, registros de debug e metadados do módulo para
constantes de endereço de bloco importadas por parsing, clonagem ou link.
`Module` libera o estado e a lista de pins uma vez no `Drop`.

O handle universal `Value<'m, 'ctx>` envolve qualquer valor do módulo e grava
seu escopo de epoch (`NONE`, `GLOBAL`, `BLOCK` ou `INSTRUCTION`). Expõe tipo,
classificação, nome/set_name, consulta de constante, impressão, identidade e
conversões para `IntValue`, `FunctionValue`, `InstructionValue`, handles
globais ou `BlockAddressValue`; `Module::value_of_constant` checa posse de
contexto. Valores obsoletos retornam `value is no longer valid` (ou a mensagem
mais específica de global, bloco ou instrução em handles tipados) antes do LLVM.

## Builder e valores tipados

`Builder<'m, 'ctx>` é dono do seu builder do LLVM e o descarta uma vez no drop.
Seu empréstimo do módulo mantém o módulo vivo e bloqueia mudanças mutáveis de
metadados do módulo enquanto o builder está vivo. Métodos de construção
emprestam o builder de forma compartilhada com uma região de receptor
independente, então handles retornados ficam ligados à região do módulo, não ao
empréstimo do builder; mudanças de posição não encerram valores já construídos.
Métodos de posição usam empréstimo mutável do builder.

- Posições validam identidade de módulo, epochs de bloco/instrução e estado de
  terminador antes do LLVM: `position_at_end` rejeita blocos terminados ou
  obsoletos, `position_before` insere antes de uma instrução atual e pedidos que
  falham preservam a posição anterior. `insertion_block()` retorna erro de
  posição obsoleta (`builder insertion position is no longer valid`) em vez de
  devolver um bloco pendente; `clear_insertion_point()` limpa a posição com
  segurança.
- `int_constant` valida tipo inteiro e posse do contexto. Aritmética inteira
  valida que os dois operandos pertencem ao módulo do builder e têm o mesmo
  tipo. Todo argumento de nome rejeita bytes NUL internos antes da conversão C.
- Chamadas validam posse de módulo para destino e argumentos, quantidade
  fixa/vararg e tipos dos parâmetros fixos, e a regra de nome vazio para
  destinos que retornam void. Terminadores validam compatibilidade de tipo de
  retorno, condições `i1`, destinos atuais de branch na mesma função e rejeitam
  handles de bloco obsoletos antes do LLVM.
- `IntValue`, `FunctionValue` e `InstructionValue` são handles emprestados
  `Copy` ligados ao módulo. `set_name` rejeita constantes inteiras e nomes não
  vazios em instruções void antes de chamar o LLVM; `raw_set_value_name` ainda
  verifica o tipo de valor LLVM para todo chamador. `PointerValue`, `StructValue`,
  `ArrayValue` e `VectorValue` adicionam visões tipadas de ponteiro e agregados
  em `Parameter`, `InstructionValue` e `Value`, com as mesmas verificações de
  obsolescência por epoch de instrução.
- Builders de memória, GEP, atômicos, intrínsecos de memória, agregados/vetores
  e chamadas baseadas em valores validam tipos, posse, orderings de opções,
  alinhamentos, pareamento de sync scope, formas de índices GEP, índices de
  struct, entradas PHI e destinos de fluxo de controle antes do LLVM.
  `Context::sync_scope_id` mapeia nomes de escopo de sistema, thread única e
  específicos de alvo para ids locais ao contexto. `InstructionValue` expõe
  inspeção, edição de PHI, tipos de tail call, RAUW e exclusão protegida com
  invalidação por epoch.

As camadas privadas `ffi/builder.sl`, `ffi/values.sl` e `ffi/functions.sl`
validam handles, contextos e tipos de valor antes do LLVM e não liberam nada
exceto o builder com dono. Veja [builder.md](builder.md) e [values.md](values.md).

## Constantes e metadados

Constantes são handles `Copy` com dono do contexto via `ConstantValue`;
assembly inline tem dono do contexto via `InlineAsmValue`; endereços de bloco
têm dono do módulo via `BlockAddressValue`; strings, nós e metadados-como-valor
usam `Metadata` e `MetadataValue`. `MetadataKind` classifica metadados,
`NamedMetadata` é um handle emprestado com dono no módulo e `ModuleFlag`
reporta entradas copiadas de flags de módulo. Flags de módulo, metadados
nomeados e anexos em instruções/funções/globais/valores são validados antes do
LLVM. Os wrappers FFI validam posse de contexto, catálogo de tipos, gramática
de literais, formas vetoriais, regras de conversão, travessia de índices GEP,
tipos de metadados, exigência de MDNode e posse de metadados antes de chamar o LLVM. Builders de debug, escopos, tipos de debug, estado de
debug do módulo, variáveis, localizações, registros e anexo de subprogramas
são validados quanto a tipo, escopo, contexto e posse do módulo antes de chamar
o LLVM. Veja [constants.md](constants.md), [metadata.md](metadata.md)
e [debug.md](debug.md).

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

`targets::initialize_native()` (reexportado como `initialize_native_targets()`)
executa as mesmas verificações e o mesmo conjunto de inicializadores, resolve
o triple padrão do host do LLVM e confirma que o target do host informa suporte
a target machine e backend de assembly. Versão incompatível retorna
`UnsupportedVersion`; triple do host que não resolve ou backend ausente
retorna `InvalidArgument` com mensagem.

Todo ponto de entrada público de target, triple, host, `TargetData` e
`TargetMachine` chama a verificação de versão e a inicialização completa
internamente. `Target` enumera e busca entradas do registro por nome, triple ou
host e copia strings de nome/descrição antes de retornar; `Target::all` mapeia
falha de alocação para `AllocationFailed`. `host_triple`, `normalize_triple`
(que normaliza a string vazia para `unknown`), `host_cpu_name` e
`host_cpu_features` retornam strings com dono copiadas de mensagens do LLVM,
liberadas em todos os caminhos. `TargetData` valida strings de layout com o
mesmo parser de `Module::set_data_layout`, faz snapshot de módulos com
`LLVMCopyStringRepOfTargetData` mais `LLVMCreateTargetData` e libera seu layout
exatamente uma vez. Suas consultas validam tipos de tamanho fixo, categorias
de struct, limites de índice/offset e vivacidade de variável global antes do
LLVM. `ByteOrder` espelha `LLVMByteOrdering` com `BigEndian`, `LittleEndian` e
`Unknown(u32)`.

`TargetMachineOptions` é dono das opções de target machine do LLVM e expõe
setters tipados para CPU, features, ABI, nível de otimização, modo de
relocação e code model; códigos de enum desconhecidos e bytes NUL interiores
são rejeitados antes do LLVM. `TargetMachine::new` valida um triple não vazio e
livre de NUL, resolve o triple pelo registro, exige o mesmo target de registro
e suporte a target machine, e usa `LLVMCreateTargetMachineWithOptions` com erro
tipado para resultado nulo. `TargetMachine` expõe `target`, `triple`, `cpu`,
`features` e um `data_layout` com dono; `configure_module` grava o triple e o
layout canônico e restaura o triple anterior se a gravação do layout falhar.
Toggles booleanos de codegen são seguros contra nulo e infalíveis; o setter de
abort mode de global ISel rejeita códigos desconhecidos.
`Function::add_target_dependent_attr` valida o epoch da função, nome não vazio
e nome/valor livres de NUL antes de chamar o LLVM. `LLVMAddAnalysisPasses` é
omitido intencionalmente porque exige o gerenciador de passes legado excluído;
a Fase 7 usa `LLVMRunPasses`.

A emissão valida `CodeGenFileType`, exige um módulo configurado com o triple
normalizado e o data layout canônico da máquina, verifica o módulo e emite
somente por `LLVMTargetMachineEmitToMemoryBuffer`. O sucesso toma posse do
buffer retornado pelo LLVM sem cópia; a falha libera qualquer buffer retornado e
copia ou sintetiza mensagens `EmitFailed`. Métodos de arquivo gravam os bytes
emitidos por `write_file_atomic`, preservando o destino em toda falha. Depois de
qualquer chamada ao emissor do LLVM, todas as épocas de handle do módulo
avançam de forma conservadora porque o codegen pode mutar a IR e substituir o
layout do módulo; handles obsoletos são rejeitados com erros tipados.
`LLVMTargetMachineEmitToFile` não é declarada.

`PassBuilderOptions` é dono da alocação de opções do LLVM e do buffer copiado
do pipeline AA, porque o LLVM retém esse ponteiro sem copiá-lo. Setters validam
o handle, texto AA não vazio e livre de NUL, e o limite de inliner de 32 bits
com sinal antes de chamar o LLVM. `PassPipelinePreset` expõe as strings exatas
dos presets padrão do New Pass Manager. `run_passes` valida texto de pipeline
não vazio, rejeita pipelines combinados que contenham os tokens `default<Os>`
ou `default<Oz>` removidos no LLVM 23 antes do LLVM, verifica o módulo antes de
chamar o LLVM, anexa `optsize` ou `minsize` para os presets de tamanho exatos,
executa `LLVMRunPasses`, consome e libera qualquer referência de erro em
`PassPipelineFailed`, avança todas as épocas de handles do módulo de forma
conservadora em sucesso e falha, e reverifica o módulo quando
`set_verify_each(true)` está ativo. `run_passes_on_function` rejeita presets de
módulo e executa pipelines de função por `LLVMRunPassesOnFunction` com as
mesmas regras de validação, épocas e verificação posterior.

Veja [targets.md](targets.md) para a superfície completa do 6a,
[target_machine.md](target_machine.md) para a superfície do 6b,
[codegen.md](codegen.md) para a superfície completa de emissão do 6c e
[passes.md](passes.md) para a superfície completa de pipelines de passes da
Fase 7.

## Modelo de segurança

- Assinaturas, campos e aliases de tipo públicos não contêm ponteiros raw,
  tipos escalares C, handles opacos do LLVM nem `unsafe`.
- O snapshot da API pública expõe `root`, `error`, `support`, `targets`,
  `target_machine`, `passes`, `context`, `types`, `modules`, `functions`,
  `blocks`, `values`, `builder`, `metadata`, `enums`, `globals`, `attributes`
  e `io`; `ffi` aparece nos metadados como não exposto e não tem itens
  públicos.
- `LlvmVersion` é um tipo de valor `Copy`; `Error` é dono da cópia da mensagem.
- Mensagens e buffers de memória com dono do LLVM são possuídos e liberados por
  wrappers privados, nunca pelos chamadores.
- `Context` é dono do handle do LLVM e do sink de diagnóstico. Descartá-lo limpa
  o callback de diagnóstico, libera o contexto uma vez e libera o sink.
- Handles nulos são rejeitados antes da desreferência, bytes NUL são rejeitados
  antes da conversão para C e UTF-8 inválido vira um erro tipado.
- `Type<'ctx>` é um handle emprestado `Copy` ligado à região do contexto;
  todo construtor verifica a posse do contexto antes de chamar o LLVM.
  Atualizações de corpo de struct identificado validam kind, posse,
  validade dos campos, recursão e transições de packed antes do LLVM; a
  construção de target extension valida as regras de contagem de parâmetros
  reconhecidas antes do LLVM.
- `Module<'ctx>` é um wrapper com dono e `Drop`; o empréstimo de contexto
  impede uso depois que o contexto é descartado, e a camada FFI valida data
  layouts antes de chamar o setter C fatal do LLVM.
- `Function<'m, 'ctx>`, `Parameter<'m, 'ctx>` e `BasicBlock<'m, 'ctx>` são
  handles emprestados ligados à região do módulo; o módulo é dono do
  armazenamento no LLVM e a camada FFI rejeita handles nulos, tipos de contexto
  estrangeiro e nomes com NUL antes de chamar o LLVM.
- `IntValue<'m, 'ctx>`, `FunctionValue<'m, 'ctx>`, `InstructionValue<'m, 'ctx>`,
  `Value<'m, 'ctx>`, handles globais, `BasicBlock` e posições do `Builder`
  validam epochs de exclusão antes de desreferenciar o LLVM; handles e posições
  obsoletos retornam erros `InvalidArgument` tipados. Categorias de tipo global,
  alvos de alias, resolvers de IFunc, precondições de exclusão e pins de
  endereço de bloco são checados antes de o LLVM chegar a uma asserção.
- `Target` é um handle emprestado `Copy` sobre o registro global do processo do
  LLVM e nunca libera a entrada. `TargetData` é dono do seu layout, valida
  strings de layout, categorias de struct, tipos de tamanho fixo e limites de
  índice/offset antes do LLVM, e libera sua alocação exatamente uma vez.
  `host_triple`, `normalize_triple`, `host_cpu_name`, `host_cpu_features`,
  nomes e descrições de target e strings de layout copiam texto do LLVM e o
  liberam em todos os caminhos; UTF-8 inválido e bytes NUL interiores retornam
  erros tipados.
- `TargetMachineOptions` e `TargetMachine` são donos de suas alocações do LLVM
  e as liberam exatamente uma vez. Setters de opções, criação de machine,
  getters, `configure_module` e abort mode validam handles, strings, códigos de
  enum, compatibilidade entre target e triple e suporte a target machine antes
  do LLVM; `configure_module` restaura o triple anterior do módulo se a
  gravação do layout falhar, e toggles ignoram handles nulos defensivamente.
- `Function::add_target_dependent_attr` valida o epoch de valores globais do
  módulo, nomes de atributo não vazios e bytes NUL interiores antes de chamar
  o LLVM.
- `PassBuilderOptions` é dono de sua alocação do LLVM e do buffer copiado do
  pipeline AA, substituindo-o somente depois da validação; setters de opções
  validam handles, texto livre de NUL e a faixa do limite de inliner antes do
  LLVM. Ambos os runners validam texto de pipeline, handles de função e IR do
  módulo antes do LLVM, consomem toda referência de erro retornada pelo LLVM e
  avançam todas as épocas de handles do módulo depois de cada chamada de passes
  do LLVM, em sucesso e em falha; handles obsoletos retornam erros tipados.
- `Builder<'m, 'ctx>` é dono e libera seu builder do LLVM; seu empréstimo do
  módulo impede descartar ou emprestar mutavelmente o módulo enquanto ele está
  vivo. Toda operação do builder valida posições, posse, tipos de operandos e
  branches, flags, casts, regras de terminador e precondições de nomeação antes
  de chamar o LLVM. `Attribute<'ctx>` é um handle emprestado `Copy` ligado ao
  seu contexto; o CRUD de atributos valida posse de contexto, aplicabilidade ao
  local, limites de parâmetro e argumento e opcodes de call site antes de
  chamar o LLVM.
- Wrappers futuros do LLVM preservarão estas regras: wrappers com dono usam
  `Drop`, handles emprestados são `Copy` e regiões do Seal impedem uso depois
  que o dono é liberado.

## Endurecimento de release (Fase 8)

A passagem de endurecimento da Fase 8 estende a validação de épocas além de
handles de módulo, bloco e instrução para `Function`, `Parameter`,
`FunctionValue`, `Comdat`, `NamedMetadata` e `BlockAddressValue`. Todo método
falível dessas famílias valida o handle antes do LLVM e retorna
`ErrorKind::InvalidArgument` com mensagem `... is no longer valid` específica
da família; uso por outro dono retorna `ErrorKind::WrongOwner`. Os acessores
infalíveis estáveis de `Function` (`is_declaration`, `is_definition`,
`param_count`, `basic_block_count`, `entry_block`, `last_basic_block`,
`basic_block_at`) mantêm suas assinaturas e compartilham uma invariante de
pânico documentada (`function is no longer valid`).

A camada FFI privada é auditada por `tools/ffi_audit.py` (também
`seal task ffi_audit`) contra os headers do LLVM 23.1 instalados e os símbolos
do libLLVM. A auditoria reporta 705 declarações com zero declarações ausentes,
zero divergências de tipo/aridade, zero duplicatas, zero símbolos não
resolvidos e zero declarações não usadas; dois helpers usados apenas por testes
são exercidos por testes unitários. O snapshot da API pública
[`api/sllvm-api.json`](../api/sllvm-api.json) é gerado por
`seal api --project . --json` e não contém ponteiros raw, `unsafe` nem itens
públicos da camada FFI privada; o módulo `ffi` aparece como não exposto.

`tests/hardening.sl` cobre loops de estresse de ciclo de vida de donos, módulos
vazios e verificação repetida, larguras enormes e comprimentos zero, nomes
Unicode longos, retargeting e buffers malformados, e famílias de handles
obsoletos com erros tipados. `tests/jit.sl` cobre construção segura do LLJIT, entrega de módulo Seal, todas
as assinaturas tipadas, símbolos duplicados e não resolvidos, divergências de
assinatura, entrada inválida, round trips de bitcode, link de objeto, suporte
de debug e limpeza repetida do ciclo de vida; seus testes unitários FFI
privados cobrem handles nulos e classificação de erro.
`tests/examples_acceptance.sl` compila e executa os sete pacotes independentes
em `examples/` em modo release via `seal run -p <package>` e verifica status de
saída e marcadores de stdout. O Valgrind Memcheck reporta zero erros e zero
vazamentos definitivos/indiretos para todos os testes de hardening, JIT,
unitários JIT e de aceitação de exemplos. As tarefas de CI
em `seal.toml` (`ci`, `examples`, `ffi_audit`) tornam o gate de release
reproduzível; o comportamento detalhado está em [safety.md](safety.md),
[errors.md](errors.md), [compatibility.md](compatibility.md) e
[examples.md](examples.md).

## Execução JIT (Fase 9)

`sllvm::jit` envolve o engine ORC/LLJIT in-process do LLVM como API segura com
dono. `Jit::new_host()` detecta o target do host e cria uma instância LLJIT;
`Jit::new(machine)` consome uma `TargetMachine` existente pela transferência de
handle raw privada. O engine expõe seu triple de target, data layout, prefixo
global de símbolos, nomes com mangling e suporte opcional de debug JIT para
GDB.

Toda operação de adição é validada e preparada antes da transferência:

- `add_ir`, `add_bitcode` e `add_module` preparam um módulo em um contexto novo
  com dono do engine, o configuram com o triple e o data layout do JIT, o
  verificam e o transferem como módulo thread-safe. `add_module` verifica o
  módulo do chamador antes e copia sua IR, então o contexto do módulo fonte
  consumido permanece válido e independente.
- `add_object` consome um `MemoryBuffer` e linka o objeto pela camada de
  objetos do LLVM; o LLVM assume a posse do buffer em todo resultado.
- Definições de símbolos conhecidas são coletadas antes de cada chamada de
  adição e duplicatas são rejeitadas com `JitDuplicateSymbol` deixando o engine
  inalterado; diagnósticos de link de objeto do LLVM são classificados como
  duplicata quando aplicável.

`lookup` valida nomes não vazios e sem NUL, resolve pelo JITDylib principal e
retorna um `JitSymbol` emprestado do engine. O símbolo carrega a `JitSignature`
registrada; helpers tipados checam essa assinatura e a convenção de chamada
antes de chamar o wrapper FFI tipado. A API pública nunca expõe endereços raw,
ponteiros raw de função nem `unsafe`. Dropar `Jit` libera a instância LLJIT uma
vez, liberando todo código JIT, módulos, contextos e módulos pendentes não
materializados. Erros tipados usam `JitFailed`, `JitLookupFailed` e
`JitDuplicateSymbol`, além de `InvalidArgument` para validação e divergências de
assinatura. Veja [jit.md](jit.md) para o guia completo.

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
