# Handles tipados de valor

O sllvm expõe três handles tipados e emprestados para a fatia central de IR:

- `IntValue<'m, 'ctx>` para constantes inteiras, parâmetros inteiros e
  resultados de instruções inteiras;
- `FunctionValue<'m, 'ctx>` para uma função usada como valor, como um destino
  de chamada;
- `InstructionValue<'m, 'ctx>` para instruções construídas pelo `Builder`,
  incluindo chamadas e terminadores.

Os três são handles `Copy` e `Clone` ligados à região do módulo `'m` e à região
do contexto `'ctx`. O LLVM é dono do valor subjacente; os handles nunca
descartam memória do LLVM. Descartar o módulo enquanto um handle está vivo é
erro de compilação. A API pública é Seal puro: sem ponteiros raw, handles C ou
`unsafe`.

## IntValue

Obtenha um `IntValue` de:

- `Builder::int_constant(type, value)` para uma constante inteira;
- `Parameter::as_int_value()` para um parâmetro inteiro;
- `InstructionValue::as_int_value()` para uma instrução cujo resultado é
  inteiro.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Tipo inteiro do valor no seu contexto. |
| `value.name()` | `Result<String, Error>` | Nome atual; constantes e instruções sem nome retornam string vazia. |
| `value.set_name(name)` | `Result<(), Error>` | Renomeia um parâmetro ou resultado de instrução. |
| `value.is_same(other)` | `bool` | Compara os valores LLVM subjacentes. |

`IntValue` sempre envolve um tipo inteiro. `Parameter::as_int_value()` e
`InstructionValue::as_int_value()` rejeitam valores não inteiros com
`ErrorKind::InvalidArgument` e a mensagem `value is not an integer`.

`set_name` em uma constante inteira retorna `ErrorKind::InvalidArgument` com
`integer constant cannot be named` antes de chamar o LLVM; constantes não têm
espaço para nome. Renomear um parâmetro ou resultado de instrução aceita nomes
Unicode e vazios; um byte zero interno retorna `ErrorKind::NulInString` e
mantém o nome anterior. O LLVM adiciona um sufixo numérico quando um nome
colide na mesma função.

## FunctionValue

`function.as_value()` retorna um `FunctionValue` para a mesma função LLVM.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.name()` | `Result<String, Error>` | Nome atual da função. |
| `value.set_name(name)` | `Result<(), Error>` | Renomeia a função subjacente. |
| `value.function_type()` | `Result<Type<'ctx>, Error>` | Tipo de assinatura da função no contexto dono. |
| `value.is_same(other)` | `bool` | Compara os valores de função LLVM subjacentes. |

Renomear por `FunctionValue` atualiza o nome da função para
`Module::named_function`: o nome antigo deixa de resolver e o novo encontra a
mesma `Function`. Um byte zero interno retorna `ErrorKind::NulInString` sem
alterar o nome.

## InstructionValue

Métodos do builder para chamadas e terminadores retornam `InstructionValue`.
Métodos aritméticos retornam `IntValue`, porque o tipo de resultado é sempre
inteiro.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Tipo do resultado; terminadores e chamadas void têm o tipo `void`. |
| `value.name()` | `Result<String, Error>` | Nome atual do resultado da instrução. |
| `value.set_name(name)` | `Result<(), Error>` | Renomeia o resultado de uma instrução não void. |
| `value.as_int_value()` | `Result<IntValue<'m, 'ctx>, Error>` | Visão inteira de uma instrução com resultado inteiro. |
| `value.is_same(other)` | `bool` | Compara as instruções LLVM subjacentes. |

Um nome não vazio em uma instrução de tipo void retorna
`ErrorKind::InvalidArgument` com `void instruction cannot have a name` antes de
chamar o LLVM; `ret void`, `unreachable` e chamadas void não têm nome em IR
válida. Passar string vazia limpa o nome. Um byte zero interno retorna
`ErrorKind::NulInString`.

`as_int_value()` retorna `ErrorKind::InvalidArgument` com
`value is not an integer` para chamadas void, terminadores e qualquer outro
resultado não inteiro.

## Exemplo

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Module;

let context = Context::new()?;
let module = Module::new(&context, "values-example")?;
let i32_type = context.int32_type()?;
let params = [i32_type];
let function_type = context.function_type(i32_type, &params[..], false)?;
let callee = module.add_function("callee", function_type)?;
let caller = module.add_function("caller", function_type)?;
let entry = caller.append_basic_block("entry")?;
let parameter = caller.param(0)?;
let argument = parameter.as_int_value()?;
let arguments = [argument];
let mut builder = Builder::new(&module)?;
builder.position_at_end(entry)?;
let call = builder.build_call(callee.as_value(), &arguments[..], "result")?;
assert_eq!(call.name()?.as_str(), "result");
let result = call.as_int_value()?;
builder.build_ret(result)?;
module.verify()?;
```

## Tempo de vida e segurança

Todo handle de valor mantém um ponteiro privado de dono para o módulo.
Emprestar o módulo de forma mutável enquanto um handle de valor está vivo é
erro de compilação, assim como reatribuir ou descartar o módulo antes do último
uso dos handles. Mudanças de posição do builder não encerram o tempo de vida de
valores já construídos: um `IntValue` criado em um bloco pode ser retornado ou
usado em outro bloco da mesma função.

A camada FFI valida tipos de valor antes de nomear, copia nomes para strings
Seal com dono e descarta toda mensagem do LLVM nos caminhos de erro. Veja
[architecture.md](architecture.md) para o modelo completo de posse.
