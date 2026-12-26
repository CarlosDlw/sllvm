# Enums, globais, aliases, IFuncs e comdats

Valores globais e propriedades usam enums tipados e handles emprestados `Copy`
com dono no módulo. As APIs públicas não contêm ponteiros raw, handles C nem
`unsafe`.

## Enums de propriedades

`Linkage`, `Visibility`, `DLLStorageClass`, `UnnamedAddr`, `CallingConv`,
`ThreadLocalMode` e `ComdatSelectionKind` espelham os códigos dos enums C do
LLVM 23.1. Cada enum tem `code()` e `name()`, implementa `Copy`, `Clone`,
`PartialEq`, `Eq` e `Format<Human>`, e preserva códigos numéricos
desconhecidos em `Unknown(u32)`. A igualdade distingue `Unknown(0)` de uma
variante nomeada com código zero.

Setters rejeitam códigos `Unknown` antes de chamar o LLVM com
`ErrorKind::InvalidArgument` e uma destas mensagens:

- `linkage code is not supported`
- `visibility code is not supported`
- `dll storage class code is not supported`
- `unnamed address code is not supported`
- `calling convention code is not supported`
- `thread local mode code is not supported`
- `comdat selection kind code is not supported`

`CallingConv` cobre todos os códigos definidos pelo LLVM 23.1, de `C` (0) até
as convenções específicas de alvo, incluindo `CxxFastTls` (17),
`AmdGpuVs` (91) e os códigos de AArch64, AMDGPU, ARM, AVR, MSP430, NVPTX, PPC,
RISCV, SPIR-V, SystemZ, WebAssembly, XCore e M68k.

## Propriedades de função

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `linkage()` / `set_linkage(value)` | `Result<Linkage, Error>` / `Result<(), Error>` | Linkage da função. |
| `visibility()` / `set_visibility(value)` | `Result<Visibility, Error>` / `Result<(), Error>` | Visibilidade do símbolo. |
| `dll_storage_class()` / `set_dll_storage_class(value)` | `Result<DLLStorageClass, Error>` / `Result<(), Error>` | Classe de armazenamento DLL. |
| `unnamed_address()` / `set_unnamed_address(value)` | `Result<UnnamedAddr, Error>` / `Result<(), Error>` | Modo de endereço sem nome. |
| `alignment()` / `set_alignment(bytes)` | `Result<u32, Error>` / `Result<(), Error>` | Alinhamento em bytes; zero limpa e valores não zero precisam ser potência de dois. |
| `section()` / `set_section(name)` | `Result<String, Error>` / `Result<(), Error>` | Nome da seção; vazio limpa. |
| `calling_convention()` / `set_calling_convention(value)` | `Result<CallingConv, Error>` / `Result<(), Error>` | Convenção de chamada. |
| `gc_name()` / `set_gc_name(name)` | `Result<String, Error>` / `Result<(), Error>` | Nome da estratégia de GC; vazio limpa. |
| `personality()` / `set_personality(function)` / `clear_personality()` | `Result<Option<FunctionValue>, Error>` / `Result<(), Error>` | Personalidade de exceção; limpar restaura `None`. |
| `comdat()` / `set_comdat(comdat)` / `clear_comdat()` | `Result<Option<Comdat>, Error>` / `Result<(), Error>` | Comdat anexado. |
| `to_value()` | `Result<Value, Error>` | Visão genérica de valor. |

Uma declaração não pode receber personalidade; retorna
`ErrorKind::InvalidArgument` com `function declaration cannot have a
personality`. Uma função de personalidade de outro módulo retorna
`ErrorKind::WrongOwner` com `personality function belongs to a different LLVM
module`. Um comdat de outro módulo retorna `ErrorKind::WrongOwner` com
`comdat belongs to a different LLVM module`. Bytes NUL em nomes ou seções
retornam `ErrorKind::NulInString` sem alterar o estado.

## Variáveis globais

`module.add_global(name, value_type)` cria uma declaração no espaço de
endereço zero; `add_global_in_address_space(name, value_type, address_space)`
seleciona um espaço de endereço. `named_global(name)`, `global_count()` e
`global_at(index)` buscam e iteram globais. `Module::value_of_constant` e o
`to_value()` de cada handle produzem handles genéricos `Value`.

Tipos de variável global rejeitam `void`, tipos de função, labels, metadata,
tokens e `x86_amx` com `type is not a valid global variable type`; tipos de
outro contexto retornam `ErrorKind::WrongOwner`.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `linkage`, `visibility`, `dll_storage_class`, `unnamed_address` | enum tipado / setter | Propriedades compartilhadas de valor global. |
| `alignment` / `set_alignment(bytes)` | `u32` / setter | Alinhamento; zero limpa, não zero precisa ser potência de dois. |
| `section` / `set_section(name)` | `String` / setter | Nome da seção; vazio limpa. |
| `name` / `set_name(name)` | `String` / setter | Nome do símbolo; NUL rejeitado. |
| `value_type()` | `Result<Type, Error>` | Tipo do valor no contexto dono. |
| `address_space()` | `Result<u32, Error>` | Espaço de endereço do global. |
| `is_declaration()` | `Result<bool, Error>` | Verdadeiro quando não há inicializador. |
| `is_constant` / `set_constant(value)` | `bool` / setter | Flag de constante. |
| `is_thread_local` / `thread_local_mode` / `set_thread_local_mode(mode)` | `bool` / enum / setter | Estado e modo thread-local. |
| `is_externally_initialized` / `set_externally_initialized(value)` | `bool` / setter | Flag de inicialização externa. |
| `initializer` / `set_initializer(value)` / `clear_initializer` | `Option<Value>` / setters | Acesso ao inicializador. |
| `comdat` / `set_comdat(comdat)` / `clear_comdat` | `Option<Comdat>` / setters | Comdat anexado. |
| `delete()` | `Result<(), Error>` | Exclui variável global sem usos. |
| `is_same(other)` / `to_value()` | `bool` / `Value` | Identidade e visão genérica de valor. |

`set_initializer` exige uma constante no contexto do módulo e o tipo correto da
variável global; constantes erradas retornam `initializer must be a constant` e
tipos errados retornam `initializer type does not match global variable type`.
Um global de outro módulo retorna `initializer belongs to a different LLVM
module`. Excluir um global com qualquer uso retorna `ErrorKind::InvalidArgument`
com `global variable is still used`; o delete do LLVM abortaria o processo.

## Aliases globais

`module.add_alias(name, value_type, aliasee)` e
`add_alias_in_address_space(name, value_type, address_space, aliasee)` criam
aliases. `named_alias`, `alias_count` e `alias_at` buscam e iteram. Tipos de
alias permitem tipos de função e rejeitam `void`, labels, metadata, tokens e
`x86_amx` com `type is not a valid global alias type`. O aliasee precisa ser um
ponteiro constante no espaço de endereço do alias e pertencer a este módulo
quando tem dono no módulo.

`GlobalAlias` expõe linkage, visibility, DLL storage class, unnamed address,
`name`/`set_name`, `value_type`, `address_space`, `is_declaration`,
`aliasee`/`set_aliasee`, `is_same` e `to_value`. `aliasee()` retorna
`Option<Value>`. `set_aliasee` valida as mesmas regras de alvo. O LLVM 23.1 não
tem API de exclusão de alias, então nenhum método de exclusão é exposto.

## IFuncs globais e comdats

`module.add_ifunc(name, value_type, resolver)` e
`add_ifunc_in_address_space(name, value_type, address_space, resolver)` criam
IFuncs. `named_ifunc`, `ifunc_count` e `ifunc_at` cuidam de busca e iteração. O
resolver precisa ser uma função deste módulo que retorna um ponteiro no espaço
de endereço do IFunc. `GlobalIFunc` expõe linkage, visibility, DLL storage
class, unnamed address, `name`/`set_name`, `value_type`, `address_space`,
`is_declaration`, `resolver`/`set_resolver`, `is_same` e `to_value`. `delete()`
rejeita um IFunc usado com `global ifunc is still used`; `set_resolver` rejeita
um resolver de outro módulo com `resolver belongs to a different LLVM module`.

`module.comdat(name)` busca ou cria um comdat; chamadas repetidas retornam o
mesmo handle. `Comdat` expõe `selection_kind()`/`set_selection_kind(kind)` e
`is_same(other)`. Funções e variáveis globais anexam, consultam e limpam
comdats pelos seus métodos `comdat`.

## Handles obsoletos e epochs de exclusão

Excluir uma variável global ou um IFunc avança o epoch de valores globais do
módulo. Todo `GlobalVariable`, `GlobalAlias`, `GlobalIFunc`, `Value` global e
handle genérico de valor global anterior à exclusão fica obsoleto e retorna
`ErrorKind::InvalidArgument` com `global value is no longer valid` antes de
desreferenciar memória do LLVM. Métodos de busca novos retornam handles
válidos. Handles de função não são excluídos por essas operações.

Todo `Comdat` também registra a época do módulo. Um comdat obsoleto retorna
`ErrorKind::InvalidArgument` com `comdat is no longer valid` em
`selection_kind`, `set_selection_kind` ou quando passado a setters de comdat de
função ou global; um comdat de outro módulo retorna `ErrorKind::WrongOwner`
com `comdat belongs to a different LLVM module`. `is_same` compara os handles
subjacentes e não faz validação de época.
Handles de função, variável global, parâmetro e valor de função passados a
setters validam primeiro suas próprias épocas e retornam a mensagem
`... is no longer valid` de sua família.

## Exemplo

```seal
use sllvm::Context;
use sllvm::Linkage;
use sllvm::Module;
use sllvm::ValueKind;

let context = Context::new()?;
let module = Module::new(&context, "globals-example")?;
let i32_type = context.int32_type()?;
let global = module.add_global("counter", i32_type)?;
let value = context.const_int(i32_type, 0u64, false)?;
let generic = module.value_of_constant(value)?;
global.set_initializer(generic)?;
global.set_linkage(Linkage::Internal)?;
assert_eq!(global.initializer()?.unwrap().kind()?, ValueKind::ConstantInt);
module.verify()?;
```
