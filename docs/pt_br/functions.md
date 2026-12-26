# Funções e parâmetros

`Function<'m, 'ctx>` e `Parameter<'m, 'ctx>` são handles emprestados `Copy`
para funções do LLVM e seus parâmetros. O LLVM é dono dos objetos subjacentes;
os handles apenas emprestam o `Module<'m, 'ctx>` dono. Nenhum handle expõe
ponteiro raw, handle C ou operação `unsafe`.

Descartar o módulo enquanto um handle de função ou parâmetro está vivo é erro
de compilação. Todos os métodos de handle usam empréstimo compartilhado do
módulo, então vários handles podem coexistir; alterar metadados do módulo por
um método `*mut Module` exige empréstimo exclusivo e conflita com handles
vivos.

## Declarando funções

`module.add_function(name, function_type)` cria uma declaração:

```seal
let context = Context::new()?;
let module = Module::new(&context, "functions-module")?;
let i32_type = context.int32_type()?;
let pointer_type = context.pointer_type()?;
let params = [i32_type, pointer_type];
let function_type = context.function_type(i32_type, &params[..], false)?;
let function = module.add_function("move", function_type)?;
assert_eq!(function.name()?.as_str(), "move");
assert!(function.is_declaration());
```

`function_type` deve ser um tipo de função no contexto do módulo:

- Um tipo que não é função retorna `ErrorKind::InvalidArgument` com
  `type is not a function type`.
- Um tipo de outro contexto retorna `ErrorKind::WrongOwner` com
  `type belongs to a different LLVM context`.
- Um byte zero interno em `name` retorna `ErrorKind::NulInString` com a posição
  do byte antes de chamar o LLVM.
- Nome vazio cria uma função sem nome. Funções sem nome são acessíveis por
  `function_at`, mas `named_function("")` retorna `None`.
- Nomes duplicados recebem do LLVM um sufixo numérico único; por exemplo, uma
  segunda declaração `"dup"` recebe `"dup.1"`. O nome armazenado está sempre
  disponível em `function.name()`.

## Consultando funções

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `module.function_count()` | `usize` | Número de declarações e definições na ordem do módulo. |
| `module.function_at(index)` | `Option<Function<'m, 'ctx>>` | Função em `index`, ou `None` fora da faixa. |
| `module.named_function(name)` | `Result<Option<Function<'m, 'ctx>>, Error>` | Busca por nome exato; `NulInString` para byte zero interno. |

`function.is_declaration()` informa se a função não tem blocos básicos;
`function.is_definition()` é o inverso. `function.is_same(other)` compara o
handle do LLVM subjacente, então uma função obtida por índice, por nome ou
guardada da criação compara igual.

Os acessores infalíveis `is_declaration`, `is_definition`, `param_count`,
`basic_block_count`, `entry_block`, `last_basic_block` e `basic_block_at`
verificam a época da função e entram em pânico com `function is no longer
valid` se o handle estiver obsoleto. Use acessores falíveis como
`function.name()` quando um handle obsoleto for possível.

## Nomes e assinaturas

`function.name()` retorna um `Result<String, Error>` com dono e é vazio para
função sem nome. `function.set_name(name)` substitui o nome, aceita
Unicode e string vazia, rejeita bytes zero internos com `NulInString` sem
alterar o nome anterior e deixa o LLVM resolver colisões com um sufixo
numérico único.

`function.function_type()` retorna a assinatura como `Type<'ctx>` no contexto
dono. O tipo pode ser impresso ou passado para outras APIs de contexto/tipos:

```seal
let signature = function.function_type()?;
assert_eq!(signature.print_to_string()?.as_str(), "i32 (i32, ptr)");
```

## Verificação

`function.verify()` valida uma função com `LLVMVerifyFunction` e retorna
`Result<(), Error>`:

```seal
function.verify()?;
```

Uma função válida retorna `Ok(())`. Uma função inválida retorna
`ErrorKind::VerifyFailed`; quando o verificador de módulos do LLVM produz uma
mensagem para o módulo dono, o texto é copiado para o erro. Como
`LLVMVerifyFunction` não tem saída de mensagem e suprime diagnósticos com
`LLVMReturnStatusAction`, o sllvm obtém a mensagem por `LLVMVerifyModule`
somente depois que o status da função falha. Nenhuma das chamadas invoca o
handler de diagnóstico do contexto, então handler, payload e diagnósticos
bufferizados do contexto permanecem inalterados. A verificação não modifica a
função nem consome handles.

## Parâmetros

`function.param_count()` retorna o número de parâmetros da assinatura.
`function.param(index)` retorna um `Parameter<'m, 'ctx>` emprestado; os
parâmetros são indexados a partir de zero. Um handle de função obsoleto
retorna `ErrorKind::InvalidArgument` com `function is no longer valid`.

Índice fora da faixa retorna `ErrorKind::InvalidArgument` com
`parameter index N is out of bounds` antes de chamar o LLVM. Acessores de
parâmetro validam a época do parâmetro e retornam `ErrorKind::InvalidArgument`
com `parameter is no longer valid` para parâmetro obsoleto; uso entre módulos
retorna `ErrorKind::WrongOwner` com
`parameter belongs to a different LLVM module`.

| Método do parâmetro | Resultado | Significado |
|---------------------|-----------|-------------|
| `name()` | `Result<String, Error>` | Nome do parâmetro com dono; vazio quando sem nome. |
| `set_name(name)` | `Result<(), Error>` | Substitui o nome; `NulInString` para bytes zero internos. |
| `param_type()` | `Result<Type<'ctx>, Error>` | Tipo do parâmetro no contexto dono. |
| `is_same(other)` | `bool` | Compara o handle do LLVM subjacente. |

Os parâmetros começam sem nome (string vazia). `set_name("")` limpa o nome;
nomes Unicode válidos são preservados pelo LLVM.

## Propriedades de função

Cada função expõe propriedades tipadas de valor global e propriedades
específicas de função. Setters de enum rejeitam códigos desconhecidos antes de
chamar o LLVM.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `linkage()` / `set_linkage(value)` | `Result<Linkage, Error>` / `Result<(), Error>` | Linkage da função. |
| `visibility()` / `set_visibility(value)` | `Result<Visibility, Error>` / `Result<(), Error>` | Visibilidade do símbolo. |
| `dll_storage_class()` / `set_dll_storage_class(value)` | `Result<DLLStorageClass, Error>` / `Result<(), Error>` | Classe de armazenamento DLL. |
| `unnamed_address()` / `set_unnamed_address(value)` | `Result<UnnamedAddr, Error>` / `Result<(), Error>` | Modo de endereço sem nome. |
| `alignment()` / `set_alignment(bytes)` | `Result<u32, Error>` / `Result<(), Error>` | Alinhamento em bytes; zero limpa, não zero precisa ser potência de dois. |
| `section()` / `set_section(name)` | `Result<String, Error>` / `Result<(), Error>` | Nome da seção; vazio limpa. |
| `calling_convention()` / `set_calling_convention(value)` | `Result<CallingConv, Error>` / `Result<(), Error>` | Convenção de chamada. |
| `gc_name()` / `set_gc_name(name)` | `Result<String, Error>` / `Result<(), Error>` | Nome da estratégia de GC; vazio limpa. |
| `personality()` / `set_personality(function)` / `clear_personality()` | `Result<Option<FunctionValue>, Error>` / `Result<(), Error>` | Função de personalidade. |
| `comdat()` / `set_comdat(comdat)` / `clear_comdat()` | `Result<Option<Comdat>, Error>` / `Result<(), Error>` | Comdat anexado. |
| `add_target_dependent_attr(name, value)` | `Result<(), Error>` | Adiciona um atributo de função dependente de target. |
| `to_value()` | `Result<Value, Error>` | Visão genérica de valor. |

Uma declaração não pode receber personalidade: `set_personality` retorna
`ErrorKind::InvalidArgument` com `function declaration cannot have a
personality`. Uma função de personalidade de outro módulo retorna
`ErrorKind::WrongOwner` com `personality function belongs to a different LLVM
module`; um comdat de outro módulo retorna `ErrorKind::WrongOwner` com
`comdat belongs to a different LLVM module`. Alinhamentos inválidos retornam
`ErrorKind::InvalidArgument` com `alignment must be a power of two or zero`;
bytes NUL em nomes ou seções retornam `ErrorKind::NulInString`.
`Parameter::to_value()` retorna o handle genérico de argumento. Handles
obsoletos de função, parâmetro, valor de função ou comdat retornam
`ErrorKind::InvalidArgument` com `function is no longer valid`,
`parameter is no longer valid`, `function value is no longer valid` ou
`comdat is no longer valid` antes de chamar o LLVM.

`add_target_dependent_attr(name, value)` envolve
`LLVMAddTargetDependentFunctionAttr` para atributos como `target-cpu`,
`target-features`, `target-abi` e `tune-cpu`. Um valor vazio é permitido e cria
um atributo booleano. A chamada valida o epoch de valores globais do módulo do
handle de função e retorna `InvalidArgument` com `function is no longer valid`
para um handle obsoleto, `InvalidArgument` com
`target-dependent attribute name must not be empty` para nome vazio, e
`NulInString` com `interior zero byte at position N` para byte zero interno no
nome ou valor. Veja [target_machine.md](target_machine.md) para o contexto
completo de target machine.

## Tempo de vida e segurança

Um `Function<'m, 'ctx>` ou `Parameter<'m, 'ctx>` carrega o empréstimo do módulo
e o empréstimo do contexto. O LLVM é dono do armazenamento da função e dos
parâmetros junto com o módulo, então esses handles não têm `Drop`. As structs
públicas mantêm o handle raw e as referências de dono privados; a camada FFI
valida handles nulos, posse do contexto e bytes NUL antes de chamar o LLVM.
Testes unitários e de consumidor exercitam criação, busca, renomeação e
descarte do módulo sem vazamentos nem liberações duplas.
