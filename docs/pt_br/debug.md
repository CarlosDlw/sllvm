# DIBuilder, escopos de debug, tipos, variáveis e localizações de debug

sllvm expõe informações de debug do LLVM por meio de `DIBuilder` e handles de
debug emprestados com dono no contexto. Toda operação falível retorna um
`Result` tipado, e nenhuma assinatura pública expõe ponteiro raw, handle C,
escalar C ou `unsafe`. A superfície completa de metadados está disponível na
4c; a emissão nativa de seções DWARF em objeto é validada na Fase 6 depois que
a API de target machine existir.

## Posse e ciclo de vida

`DIBuilder<'m, 'ctx>` possui um construtor de debug do LLVM e empresta o módulo
que edita. Os handles de debug (`DIFile`, `DICompileUnit`, `DISubprogram` e os
demais tipos abaixo) emprestam o contexto, são `Copy` e `Clone` e permanecem
válidos enquanto o contexto e o módulo donos estiverem vivos.

- `DIBuilder::new(&module)` usa `LLVMCreateDIBuilder`, que permite referências
  de debug não resolvidas até a finalização. É o padrão para metadados cíclicos
  e com referências futuras.
- `DIBuilder::new_disallow_unresolved(&module)` usa
  `LLVMCreateDIBuilderDisallowUnresolved` para chamadores que rejeitam
  referências não resolvidas na finalização.
- `finalize()` finaliza todos os metadados adiados e é idempotente: uma segunda
  chamada retorna `Ok(())`.
- `Drop` finaliza o builder quando ele não foi finalizado explicitamente e
  depois descarta o builder do LLVM exatamente uma vez.
- Métodos mutadores depois de `finalize()` retornam
  `ErrorKind::InvalidArgument` com `debug builder is already finalized`.
- `finalize_subprogram(subprogram)` finaliza um subprograma e é idempotente.
  Criar variáveis, labels, blocos léxicos ou localizações sob esse subprograma
  depois disso retorna `ErrorKind::InvalidArgument` com
  `subprogram is already finalized`. Um builder finalizado antes do subprograma
  retorna o erro do builder primeiro.
- Um builder aceita apenas um módulo. Passar um handle de outro módulo retorna
  `ErrorKind::WrongOwner` com
  `debug metadata belongs to a different LLVM module`; passar metadados de
  outro contexto retorna `ErrorKind::WrongOwner` com
  `debug metadata belongs to a different LLVM context`.
- `file()` e `file_with_checksum()` funcionam antes de existir uma unidade de
  compilação. Todo outro construtor exige uma unidade de compilação no módulo e
  retorna `ErrorKind::InvalidArgument` com
  `debug builder requires a compile unit` caso contrário.

Bytes NUL internos em qualquer argumento string retornam
`ErrorKind::NulInString`. Handles inválidos e cadeias de escopo inválidas
retornam erros tipados `InvalidArgument` antes de chamar o LLVM.

## Enumerações

- `DWARFSourceLanguage` espelha `LLVMDWARFSourceLanguage` (por exemplo `C89`,
  `C`, `C99`, `CPlusPlus`, `Rust`, `Swift` e `Zig`), preserva códigos
  desconhecidos como `Unknown(u32)` e fornece `code()` e `name()`. A construção
  de unidade de compilação rejeita `Unknown` com
  `DWARF source language code is not supported`.
- `DWARFEmissionKind` tem `None`, `Full`, `LineTablesOnly` e
  `Unknown(u32)`; a construção de unidade de compilação rejeita `Unknown` com
  `DWARF emission kind code is not supported`.
- `ChecksumKind` tem `MD5`, `SHA1`, `SHA256` e `Unknown(u32)`. A construção de
  arquivo exige exatamente 32, 40 ou 64 dígitos hexadecimais; comprimento
  errado retorna `InvalidArgument` com
  `checksum must contain N hexadecimal digits`, caractere não hexadecimal
  retorna `InvalidArgument` com
  `checksum must contain hexadecimal digits`, e tipos desconhecidos retornam
  `checksum kind code is not supported`.
- `TypeEncoding` espelha as codificações DWARF `DW_ATE_*` (`Void`, `Address`,
  `Boolean`, `ComplexFloat`, `Float`, `Signed`, `Unsigned`, `ASCII` e assim por
  diante) com `Unknown(u32)`. Códigos desconhecidos são rejeitados por
  `basic_type()` com `type encoding code is not supported`.
- `DebugFlag` espelha os bits `DIFlag*` do LLVM e fornece `code()`, `name()` e
  `ir_name()`. `DebugFlags` é um conjunto de bits validado com `none()`,
  `from_bits(bits)`, `bits()`, `is_empty()`, `with(flag)`, `without(flag)` e
  `contains(flag)`. `from_bits` e argumentos de construtores rejeitam bits não
  suportados com `InvalidArgument` e
  `debug flags contain unsupported bits`. `SingleInheritance` e
  `VirtualInheritance` compartilham o campo de herança; `with` substitui o
  valor do campo.

## Construtores

Construtores em `DIBuilder`:

| Método | Resultado e regras |
|--------|--------------------|
| `file(filename, directory)` | Cria `DIFile`. `filename` não pode ser vazio (`file name must not be empty`); `directory` pode ser vazio. |
| `file_with_checksum(filename, directory, kind, checksum, source)` | Cria `DIFile` com checksum e fonte embutida. Valida o nome do arquivo, o tipo de checksum conhecido, o comprimento hexadecimal exato e os caracteres hexadecimais. |
| `compile_unit(language, file, producer, is_optimized, flags, runtime_version, split_name, emission_kind, dwo_id, split_debug_inlining, debug_info_for_profiling, sys_root, sdk)` | Cria `DICompileUnit`. `file` deve ser um `DIFile` compatível. |
| `module(scope, name, config_macros, include_path, api_notes_file)` | Cria `DIModule`; `scope` deve ser um escopo de debug. |
| `namespace(scope, name, export_symbols)` | Cria `DINamespace`; `scope` deve ser um escopo de debug. |
| `subprogram(scope, name, linkage_name, file, line, function_type, is_local_to_unit, is_definition, scope_line, flags, is_optimized)` | Cria `DISubprogram`; `file` deve ser um `DIFile`, `function_type` um `DISubroutineType`. |
| `lexical_block(scope, file, line, column)` | Cria `DILexicalBlock`; `scope` deve ser um escopo de debug local (`DISubprogram`, `DILexicalBlock` ou `DILexicalBlockFile`). |
| `lexical_block_file(scope, file, discriminator)` | Cria `DILexicalBlockFile` com a mesma regra de escopo local. |
| `imported_module_from_namespace(scope, namespace, file, line)` | Cria `DIImportedEntity` a partir de um `DINamespace`. |
| `imported_module_from_module(scope, module, file, line, elements)` | Cria `DIImportedEntity` a partir de um `DIModule` com entidades importadas. |
| `imported_module_from_alias(scope, imported_entity, file, line, elements)` | Cria `DIImportedEntity` com alias para outra entidade importada. |
| `imported_declaration(scope, declaration, file, line, name, elements)` | Cria uma `DIImportedEntity` de declaração; `declaration` deve ser um handle de metadados de função, tipo ou variável global. |
| `debug_location(line, column, scope, inlined_at)` | Cria `DILocation`; `scope` deve ser um escopo de debug local e `inlined_at` um `DILocation` opcional. |
| `expression(operations)` | Cria `DIExpression` a partir de operações DWARF numéricas; um slice vazio cria uma expressão vazia. |
| `constant_value_expression(value)` | Cria um `DIExpression` de valor constante. |
| `basic_type(name, size_in_bits, encoding, flags)` | Cria `DIBasicType` com `TypeEncoding` e `DebugFlags` validados. |
| `subroutine_type(file, return_type, parameter_types, flags)` | Cria `DISubroutineType`. O tipo de retorno opcional é um `DIType`; cada parâmetro é um tipo de debug. |
| `global_variable_expression(scope, name, linkage_name, file, line, ty, local_to_unit, expression, declaration, align_in_bits)` | Cria `DIGlobalVariableExpression`; a declaração opcional é um `DIGlobalVariable`. |
| `auto_variable(scope, name, file, line, ty, always_preserve, flags, align_in_bits)` | Cria um `DILocalVariable` automático em um escopo local. |
| `parameter_variable(scope, name, arg_no, file, line, ty, always_preserve, flags)` | Cria um `DILocalVariable` de parâmetro. `arg_no` deve ser pelo menos 1 (`parameter argument number must be at least 1`). |
| `label(scope, name, file, line, always_preserve)` | Cria um `DILabel` em um escopo local. |

Um argumento de escopo deve ser um tipo de metadado aceito como escopo de
debug; um não-escopo retorna `InvalidArgument` com
`metadata is not a debug scope`. Construtores que exigem escopo local retornam
`InvalidArgument` com `scope metadata must be a local debug scope`. Erros de
tipo de handle errado usam `metadata is not a <KindName>`.

### Construtores de tipos de debug

Construtores de tipo exigem um builder ativo e uma unidade de compilação no
módulo (`debug builder requires a compile unit`) e validam cada argumento de
metadado quanto a tipo, contexto, dono no módulo e compatibilidade de pai antes
de chamar o LLVM. `basic_type` e `subroutine_type` mantêm o comportamento da 4b.

| Método | Resultado e regras |
|--------|--------------------|
| `unspecified_type(name)` | Cria um `DIBasicType` não especificado. |
| `pointer_type(pointee, size_in_bits, align_in_bits, address_space, name)` | Cria um `DIDerivedType` de ponteiro; `pointee` deve ser um tipo de debug. |
| `qualified_type(tag, ty)` / `const_type(ty)` / `volatile_type(ty)` / `restrict_type(ty)` / `atomic_type(ty)` | Cria `DIDerivedType` qualificado; `qualified_type` aceita apenas `DW_TAG_const_type`, `DW_TAG_volatile_type`, `DW_TAG_restrict_type` ou `DW_TAG_atomic_type` (`qualified type tag is not supported`). |
| `reference_type(ty)` / `rvalue_reference_type(ty)` | Cria `DIDerivedType` de referência. |
| `typedef_type(name, file, line, scope, ty, align_in_bits)` | Cria um `DIDerivedType` de typedef; `file` deve ser `DIFile` e `scope` um escopo de debug. |
| `member_type(scope, name, file, line, size_in_bits, align_in_bits, offset_in_bits, flags, ty)` | Cria um `DIDerivedType` de membro; `scope` deve ser classe, estrutura ou união (`member scope must be a class, structure, or union type`). |
| `bit_field_member_type(scope, name, file, line, size_in_bits, offset_in_bits, storage_offset_in_bits, flags, ty)` | Cria um membro bit-field com a mesma regra de escopo composto. |
| `member_pointer_type(pointee, class_type, size_in_bits, align_in_bits, flags)` | Cria um `DIDerivedType` de ponteiro para membro; `class_type` deve ser classe, estrutura ou união (`member pointer class must be a class, structure, or union type`). |
| `inheritance(ty, base_ty, base_offset, vptr_offset, flags)` | Cria um `DIDerivedType` de herança; `ty` deve ser classe ou estrutura (`inheritance types must be class or structure types`). |
| `struct_type(scope, name, file, line, size_in_bits, align_in_bits, flags, derived_from, members, runtime_lang, vtable_holder, unique_id)` | Cria `DICompositeType` de estrutura; cada membro deve ser membro de estrutura e ter `scope` igual à estrutura ou a um tipo composto substituível (tag divergente retorna `member type belongs to a different composite kind`). |
| `class_type(scope, name, file, line, size_in_bits, align_in_bits, offset_in_bits, flags, derived_from, members, vtable_holder, template_params, unique_id)` | Cria `DICompositeType` de classe; membros e `derived_from`/`vtable_holder` opcionais devem respeitar os tipos classe/estrutura (`derived type must be a class or structure type`). |
| `union_type(scope, name, file, line, size_in_bits, align_in_bits, flags, members, runtime_lang, unique_id)` | Cria `DICompositeType` de união; cada membro deve ter escopo de união. |
| `array_type(size_in_bits, align_in_bits, element_type, dimensions)` / `vector_type(...)` | Cria `DICompositeType` de array ou vetor a partir de `DIType` e dimensões `DISubrange`; vetor recebe a flag de debug `Vector`. |
| `enumeration_type(scope, name, file, line, size_in_bits, align_in_bits, elements, class_type)` | Cria `DICompositeType` de enumeração a partir de elementos `DIEnumerator`; `class_type` opcional deve ser tipo de debug. |
| `subrange_type(scope, name, line, file, size_in_bits, align_in_bits, flags, base_type, lower_bound, upper_bound, stride, bias)` | Cria `DISubrangeType`; limites opcionais são handles de metadados validados quando presentes. |
| `enumerator(name, value, is_unsigned)` / `enumerator_words(name, size_in_bits, words, is_unsigned)` | Cria `DIEnumerator` para valor inteiro de 64 bits com sinal ou sem sinal, ou valor sem sinal do tamanho de palavra. |
| `subrange(lower_bound, count)` | Cria `DISubrange` numérico. |
| `forward_decl(tag, name, scope, file, line, runtime_lang, size_in_bits, align_in_bits, unique_id)` | Cria `DICompositeType` de declaração futura para tag de classe, estrutura, união ou enumeração. |
| `replaceable_composite_type(tag, name, scope, file, line, runtime_lang, size_in_bits, align_in_bits, flags, unique_id)` | Cria `DICompositeType` temporário substituível para definições cíclicas ou referenciadas adiante. |
| `replace_composite_type(temporary, replacement)` | Substitui todos os usos de `temporary` por `replacement`; ambos devem ser tipos compostos e diferentes. Após o sucesso o LLVM consome `temporary`, então construções e consultas posteriores usam `replacement`. |
| `type_array(types)` | Cria `DITypeArray`; cada entrada deve ser um tipo de debug. |
| `string_type(name, size_in_bits, encoding)` | Cria um `DIBasicType` com codificação de string (`ASCII`, `UTF` ou `UCS`); o LLVM 23.1 não tem API C para `LLVMDIBuilderCreateStringType`, então a ABI C++ não é chamada. `DIStringType` continua disponível para envolver e inspecionar metadados de string com `from_metadata` e seus getters. |

## Handles de debug e consultas

Todos os handles de debug expõem `context()`, `is_same(other)` e
`as_metadata()` (handles vinculados ao contexto) ou `as_scope()` (handles de
escopo). `from_metadata(metadata)` envolve metadados existentes após validar o
tipo exato. `print_to_string()` retorna o texto de metadados do LLVM.

| Handle | Consultas |
|--------|-----------|
| `DIScope` | `file()` (`DIFile` opcional), `as_metadata()`, `print_to_string()`. |
| `DIFile` | `directory()`, `filename()`, `source()`, `as_scope()`. |
| `DICompileUnit` | `file()`, `language()`, `producer()`, `is_optimized()`, `flags()`, `runtime_version()`, `split_name()`, `emission_kind()`, `dwo_id()`, `split_debug_inlining()`, `debug_info_for_profiling()`, `sys_root()`, `sdk()`, `as_scope()`. |
| `DISubprogram` | `name()`, `linkage_name()`, `scope()`, `file()`, `line()`, `scope_line()`, `function_type()`, `unit()`, `flags()`, `is_local_to_unit()`, `is_definition()`, `is_optimized()`, `as_scope()`. |
| `DILexicalBlock` | `scope()`, `file()`, `line()`, `column()`, `as_scope()`. |
| `DILexicalBlockFile` | `scope()`, `file()`, `discriminator()`, `as_scope()`. |
| `DINamespace` | `name()`, `scope()`, `export_symbols()`, `as_scope()`. |
| `DIModule` | `name()`, `scope()`, `config_macros()`, `include_path()`, `api_notes_file()`, `as_scope()`. |
| `DIImportedEntity` | `scope()`, `entity()`, `file()`, `line()`, `name()` (opcional para imports de módulo), `tag_name()`. |
| `DIType` | `kind()`, `tag()`, `name()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `file()`, `scope()`, `flags()`, `base_type()`, `as_basic_type()`, `as_subroutine_type()`, `as_derived_type()`, `as_composite_type()`, `as_string_type()`, `as_subrange_type()`, `as_scope()`. |
| `DIBasicType` | `tag()`, `name()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `file()`, `scope()`, `flags()`, `encoding()`, `as_type()`, `as_scope()`. |
| `DISubroutineType` | `tag()`, `file()`, `scope()`, `flags()`, `type_array()`, `return_type()`, `parameter_types()`, `as_type()`, `as_scope()`. |
| `DIDerivedType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `class_type()`, `is_bit_field()`, `storage_offset_in_bits()`, `as_type()`, `as_scope()`. |
| `DICompositeType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `element_type()`, `identifier()`, `runtime_lang()`, `member_count()`, `member_at(index)`, `members()`, `base_classes()`, `array_dimensions()`, `enum_values()`, `as_type()`, `as_scope()`. Índice de membro fora da faixa retorna `composite type member index N is out of bounds`. |
| `DITypeArray` | `len()`, `get(index)`, `as_metadata()`, `print_to_string()`. |
| `DIEnumerator` | `name()`, `value()`, `value_u64()`, `is_unsigned()`, `as_metadata()`, `print_to_string()`. |
| `DISubrange` | `count()`, `lower_bound()`, `upper_bound()`, `stride()`, `as_metadata()`, `print_to_string()`. |
| `DISubrangeType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `lower_bound()`, `upper_bound()`, `stride()`, `bias()`, `as_type()`, `as_scope()`. |
| `DIStringType` | `tag()`, `name()`, `file()`, `scope()`, `size_in_bits()`, `offset_in_bits()`, `align_in_bits()`, `line()`, `flags()`, `base_type()`, `encoding()`, `string_length()`, `string_length_expression()`, `string_location_expression()`, `as_type()`, `as_scope()`. |
| `DIExpression` | `elements()`, `is_empty()`, `print_to_string()`. |
| `DIGlobalVariable` | `name()`, `linkage_name()`, `scope()`, `file()`, `ty()`, `line()`, `is_local_to_unit()`, `is_definition()`, `align_in_bits()`, `flags()`. |
| `DIGlobalVariableExpression` | `variable()`, `expression()`, `print_to_string()`. |
| `DILocalVariable` | `name()`, `scope()`, `file()`, `line()`, `ty()`, `arg_index()`, `flags()`, `align_in_bits()`, `print_to_string()`. |
| `DILabel` | `name()`, `scope()`, `file()`, `line()`, `print_to_string()`. |
| `DILocation` | `line()`, `column()`, `scope()`, `inlined_at()`, `print_to_string()`. |

Consultas que leem campos estruturados analisam o texto de metadados impresso
pelo LLVM. Um campo de texto malformado ou não suportado retorna um erro
tipado `InvalidArgument`; por exemplo, `debug metadata is missing field <name>`,
`debug metadata text is malformed` ou
`debug metadata number field is malformed`. Um campo que o LLVM informa ausente
retorna `Option::None` onde a assinatura permite.

## Regras de tipos de debug

- Todo handle de tipo é uma visão emprestada com dono no contexto sobre
  `Metadata`; visões como `as_type()` retornam um `DIType` sobre o mesmo nó sem
  alocação. `from_metadata(metadata)` valida o tipo exato de metadado.
- Membros de compostos devem ser `DIDerivedType` de membro com a tag do
  contêiner correspondente: membros de estrutura e união devem ser tipos de
  membro, membros de classe também podem ser herança/ponteiro para membro, e
  uma tag divergente retorna `member type belongs to a different composite
  kind`. O escopo do membro deve ser o composto contêiner ou um composto
  substituível substituído por ele.
- Links de herança e derivados exigem tipos classe ou estrutura
  (`inheritance types must be class or structure types`, `derived type must be
  a class or structure type`); ponteiros para membro exigem classe, estrutura
  ou união como tipo de classe.
- Tipos compostos substituíveis resolvem ciclos: crie o temporário
  substituível, construa membros que o referenciam, construa o composto real
  com esses membros e chame `replace_composite_type(temporary, replacement)`. A
  substituição atualiza todas as referências no módulo. O temporário é
  consumido pelo LLVM nesse ponto e não deve ser usado em construções
  posteriores.
- `string_type` retorna `DIBasicType` com codificação de string porque o LLVM
  23.1 não expõe construtor C para `DIStringType`; getters de `DIStringType` e
  `from_metadata` cobrem inspeção e metadados de string já construídos.
- Construtores de tipo de debug também validam o estado ativo do builder, a
  presença de unidade de compilação, dono no módulo/contexto e flags (`debug
  flags contain unsupported bits`, erros de tag/`DWARF source language`) antes
  das chamadas ao LLVM.

## Estado de debug do módulo

`Module` expõe helpers tipados de estado de debug além de `verify()` e
`print_to_string()`:

- `debug_metadata_version()` retorna a flag `Debug Info Version` do módulo ou
  `0` quando ausente; `debug_metadata_version()` no escopo do módulo retorna a
  versão `LLVMDebugMetadataVersion()` do LLVM carregado. `DEBUG_METADATA_VERSION`
  é a linha de base do LLVM 23.1 (`3`).
- `debug_info_version()` / `set_debug_info_version(version)` leem e definem a
  flag de módulo `Debug Info Version` com comportamento `Warning`. A versão
  deve ser igual a `debug_metadata_version()`; divergência retorna
  `InvalidArgument` com `debug info version must match LLVM debug metadata
  version`. Definir o mesmo valor de novo é no-op; um valor existente diferente
  retorna `module debug info version is already set`.
- `dwarf_version()` / `set_dwarf_version(version)` leem e definem a flag
  `Dwarf Version` com comportamento `Override`. Versão zero retorna `DWARF
  version must be greater than zero`; um valor existente diferente retorna
  `module DWARF version is already set`; definir o mesmo valor é no-op.
- `strip_debug_info()` chama `LLVMStripModuleDebugInfo` e retorna `true` quando
  o módulo mudou, `false` quando não havia informação de debug. A remoção apaga
  metadados de debug e o metadado nomeado `llvm.dbg.cu`.

## Registros, localizações e anexo de subprograma

Métodos de inserção de registros exigem unidade de compilação, metadados do
mesmo módulo e valores, instruções ou blocos básicos atuais com dono no módulo:

- `insert_declare_before(storage, variable, expression, location, before)`
  insere um registro `#dbg_declare` antes de uma instrução.
- `insert_declare_at_end(storage, variable, expression, location, block)`
  insere um registro `#dbg_declare` no fim de um bloco. Quando o bloco tem
  terminador, o registro é inserido antes desse terminador.
- `insert_dbg_value_before(value, variable, expression, location, before)` e
  `insert_dbg_value_at_end(value, variable, expression, location, block)`
  inserem registros `#dbg_value` com as mesmas regras.
- `insert_label_before(label, location, before)` e
  `insert_label_at_end(label, location, block)` inserem registros de label.

Instruções ou blocos obsoletos e módulos estrangeiros retornam erros tipados
antes de chamar o LLVM; referências de inserção nulas são rejeitadas.

Localizações de debug se anexam a instruções e builders de instrução:

- `Builder::set_debug_location(location)` define a localização atual;
  `Builder::clear_debug_location()` limpa; e
  `Builder::current_debug_location()` retorna
  `Result<Option<DILocation>, Error>`.
- `InstructionValue::debug_location()` retorna
  `Result<Option<DILocation>, Error>`; `set_debug_location(location)` e
  `clear_debug_location()` substituem ou removem. Instruções obsoletas
  retornam `InvalidArgument` com `instruction is no longer valid`; módulos e
  contextos estrangeiros retornam `WrongOwner`.
- `Function::subprogram()` retorna `Result<Option<DISubprogram>, Error>` e
  `Function::set_subprogram(subprogram)` anexa um. Ambos validam o módulo e o
  contexto antes de chamar o LLVM.

Valores de linha e coluna mapeiam diretamente para números de linha e coluna
de `DILocation` do LLVM. Localizações aninhadas usam `inlined_at`; uma
localização inlined-at ausente é retornada como `Option::None`.

## Exemplo

```seal
use sllvm::ChecksumKind;
use sllvm::Context;
use sllvm::DEBUG_METADATA_VERSION;
use sllvm::DIBuilder;
use sllvm::DIDerivedType;
use sllvm::DebugFlag;
use sllvm::DebugFlags;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Module;
use sllvm::TypeEncoding;

func debug_example(context: *Context) -> Result<(), Error> {
  let mut module = Module::new(context, "debug-example")?;
  module.set_debug_info_version(DEBUG_METADATA_VERSION)?;
  module.set_dwarf_version(5u32)?;
  let mut di = DIBuilder::new(&module)?;
  let file = di.file_with_checksum(
    "main.c",
    "/src",
    ChecksumKind::MD5,
    "d41d8cd98f00b204e9800998ecf8427e",
    "int main(void) { return 0; }",
  )?;
  let unit = di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "-g -O0",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    false,
    false,
    "",
    "",
  )?;
  let namespace = di.namespace(unit.as_scope(), "app", false)?;
  let i32_type = di.basic_type(
    "int",
    32u64,
    TypeEncoding::Signed,
    DebugFlags::none(),
  )?;
  let temporary = di.replaceable_composite_type(
    19u32,
    "Pair",
    namespace.as_scope(),
    file,
    1u32,
    0u32,
    64u64,
    32u32,
    DebugFlags::none().with(DebugFlag::FwdDecl),
    "app.pair",
  )?;
  let x = di.member_type(
    temporary.as_scope(),
    "x",
    file,
    2u32,
    32u64,
    32u32,
    0u64,
    DebugFlags::none(),
    i32_type.as_type(),
  )?;
  let members: [DIDerivedType; 1] = [x];
  let pair = di.struct_type(
    namespace.as_scope(),
    "Pair",
    file,
    1u32,
    64u64,
    32u32,
    DebugFlags::none(),
    Option::None,
    &members[..],
    0u32,
    Option::None,
    "app.pair",
  )?;
  di.replace_composite_type(temporary, pair)?;
  let no_ops: [u64; 0] = [];
  let expression = di.expression(&no_ops[..])?;
  let _global = di.global_variable_expression(
    namespace.as_scope(),
    "counter",
    "counter",
    file,
    10u32,
    i32_type.as_type(),
    true,
    expression,
    Option::None,
    32u32,
  )?;
  assert_eq!(pair.member_count()?, 1usize);
  assert_eq!(pair.tag()?, 19u32);
  assert_eq!(module.debug_info_version()?.unwrap(), DEBUG_METADATA_VERSION);
  assert_eq!(module.dwarf_version()?.unwrap(), 5u32);
  di.finalize()?;
  Ok(())
}
```

Um exemplo mínimo de unidade de compilação usa o mesmo ciclo de vida:

```seal
use sllvm::DIBuilder;
use sllvm::DWARFEmissionKind;
use sllvm::DWARFSourceLanguage;
use sllvm::Module;

func compile_unit_example(module: *Module) -> Result<(), Error> {
  let mut di = DIBuilder::new(module)?;
  let file = di.file("main.c", "/src")?;
  let unit = di.compile_unit(
    DWARFSourceLanguage::C,
    file,
    "sllvm",
    false,
    "-g -O0",
    0u32,
    "",
    DWARFEmissionKind::Full,
    0u32,
    false,
    false,
    "",
    "",
  )?;
  assert_eq!(unit.language()?.name(), "C");
  assert_eq!(file.filename()?, "main.c");
  di.finalize()?;
  Ok(())
}
```

A verificação do módulo com tabelas de linha, variáveis e subprogramas anexados
passa, e a IR impressa do módulo contém os nós de metadados esperados
`!DICompileUnit`, `!DISubprogram`, `!DILocalVariable`, `!DIExpression` e
`!DILocation`. Um módulo de debug completo de ponta a ponta também constrói uma
estrutura com tipos de membro, uma expressão de variável global de debug, um
subprograma com variáveis de parâmetro e locais e um acesso a membro por
`build_struct_gep`, verifica o módulo e confere os nós impressos
`!DICompositeType`, `!DIDerivedType`, `!DIGlobalVariableExpression`,
`!DISubprogram`, `!DILocalVariable`, `!DILocation` e `llvm.module.flags`, além
da versão de metadados de debug e das flags de versão DWARF.

A emissão nativa de seções de debug em um arquivo objeto é tratada pela API de
target machine da Fase 6; a fatia 4c valida metadados completos, validação
tipificada e verificação do módulo antes dessa entrega.
