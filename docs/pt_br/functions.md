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

## Parâmetros

`function.param_count()` retorna o número de parâmetros da assinatura.
`function.param(index)` retorna um `Parameter<'m, 'ctx>` emprestado; os
parâmetros são indexados a partir de zero.

Índice fora da faixa retorna `ErrorKind::InvalidArgument` com
`parameter index N is out of bounds` antes de chamar o LLVM.

| Método do parâmetro | Resultado | Significado |
|---------------------|-----------|-------------|
| `name()` | `Result<String, Error>` | Nome do parâmetro com dono; vazio quando sem nome. |
| `set_name(name)` | `Result<(), Error>` | Substitui o nome; `NulInString` para bytes zero internos. |
| `param_type()` | `Result<Type<'ctx>, Error>` | Tipo do parâmetro no contexto dono. |
| `is_same(other)` | `bool` | Compara o handle do LLVM subjacente. |

Os parâmetros começam sem nome (string vazia). `set_name("")` limpa o nome;
nomes Unicode válidos são preservados pelo LLVM.

## Tempo de vida e segurança

Um `Function<'m, 'ctx>` ou `Parameter<'m, 'ctx>` carrega o empréstimo do módulo
e o empréstimo do contexto. O LLVM é dono do armazenamento da função e dos
parâmetros junto com o módulo, então esses handles não têm `Drop`. As structs
públicas mantêm o handle raw e as referências de dono privados; a camada FFI
valida handles nulos, posse do contexto e bytes NUL antes de chamar o LLVM.
Testes unitários e de consumidor exercitam criação, busca, renomeação e
descarte do módulo sem vazamentos nem liberações duplas.
