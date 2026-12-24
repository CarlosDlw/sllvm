# Handles tipados de valor

O sllvm expõe quatro handles tipados e emprestados para a fatia central de IR:

- `IntValue<'m, 'ctx>` para constantes inteiras, parâmetros inteiros e
  resultados de instruções inteiras;
- `FloatValue<'m, 'ctx>` para constantes, parâmetros e resultados de instruções
  de ponto flutuante;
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

## FloatValue

Obtenha um `FloatValue` de:

- `Builder::float_constant(type, value)` para uma constante de ponto flutuante;
- `Parameter::as_float_value()` para um parâmetro de ponto flutuante;
- `InstructionValue::as_float_value()` para uma instrução cujo resultado é um
  valor de ponto flutuante;
- `Value::to_float_value()` para um valor universal com tipo de ponto flutuante.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Tipo de ponto flutuante no seu contexto. |
| `value.to_value()` | `Value<'m, 'ctx>` | Apaga o handle tipado para um `Value` universal. |
| `value.name()` | `Result<String, Error>` | Nome atual; constantes e instruções sem nome retornam string vazia. |
| `value.set_name(name)` | `Result<(), Error>` | Renomeia um parâmetro ou resultado de instrução. |
| `value.is_same(other)` | `bool` | Compara os valores LLVM subjacentes. |

`FloatValue` sempre envolve um tipo de ponto flutuante. `Parameter::as_float_value()`,
`InstructionValue::as_float_value()` e `Value::to_float_value()` rejeitam
valores não flutuantes com `ErrorKind::InvalidArgument` e a mensagem
`value is not a floating-point value`. Nomear uma constante flutuante retorna
`ErrorKind::InvalidArgument` com `floating-point constant cannot be named`.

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

## Value

`Value<'m, 'ctx>` é o handle emprestado universal para qualquer valor do
módulo: argumentos, blocos básicos, funções, instruções, globais, aliases,
IFuncs, endereços de bloco e constantes. `IntValue`, `FunctionValue`,
`InstructionValue`, `BlockAddressValue`, `GlobalVariable`, `GlobalAlias` e
`GlobalIFunc` fornecem `to_value()`; `Module::value_of_constant(constant)`
envolve uma constante com dono no contexto depois de verificar que ela pertence
ao contexto do módulo.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.kind()` | `Result<ValueKind, Error>` | Tipo classificado do valor LLVM. |
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Tipo no contexto dono. |
| `value.name()` / `set_name(name)` | `Result<String, Error>` / `Result<(), Error>` | Nome do valor; constantes e outros tipos sem nome retornam `value does not support naming`. |
| `value.is_constant()` | `Result<bool, Error>` | Consulta de constante do LLVM. |
| `value.print_to_string()` | `Result<String, Error>` | Texto impresso pelo LLVM. |
| `value.is_same(other)` | `bool` | Compara os valores LLVM subjacentes. |
| `value.to_int_value()` | `Result<IntValue, Error>` | Visão de inteiro ou `value is not an integer`. |
| `value.to_float_value()` | `Result<FloatValue, Error>` | Visão de ponto flutuante ou `value is not a floating-point value`. |
| `value.to_function_value()` | `Result<FunctionValue, Error>` | Visão de função ou `value is not a function`. |
| `value.to_instruction_value()` | `Result<InstructionValue, Error>` | Visão de instrução ou `value is not an instruction`. |
| `value.to_global_variable()` | `Result<GlobalVariable, Error>` | Visão de variável global ou `value is not a global variable`. |
| `value.to_global_alias()` | `Result<GlobalAlias, Error>` | Visão de alias ou `value is not a global alias`. |
| `value.to_global_ifunc()` | `Result<GlobalIFunc, Error>` | Visão de IFunc ou `value is not a global ifunc`. |
| `value.to_block_address()` | `Result<BlockAddressValue, Error>` | Visão de endereço de bloco ou `value is not a block address`. |

`value_of_constant` retorna `ErrorKind::WrongOwner` com `value belongs to a
different LLVM context` para constante estrangeira. Epochs de exclusão são
verificados antes do LLVM: valor global, bloco, instrução ou valor genérico
obsoleto retorna `ErrorKind::InvalidArgument` com `global value is no longer
valid`, `basic block is no longer valid`, `instruction is no longer valid` ou
`value is no longer valid`.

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
