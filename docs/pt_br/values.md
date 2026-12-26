# Handles tipados de valor

O sllvm expõe oito handles tipados e emprestados para a fatia central de IR:

- `IntValue<'m, 'ctx>` para constantes inteiras, parâmetros inteiros e
  resultados de instruções inteiras;
- `FloatValue<'m, 'ctx>` para constantes, parâmetros e resultados de instruções
  de ponto flutuante;
- `FunctionValue<'m, 'ctx>` para uma função usada como valor, como um destino
  de chamada;
- `InstructionValue<'m, 'ctx>` para instruções construídas pelo `Builder`,
  incluindo chamadas, terminadores, loads, atômicos e operações de agregados;
- `PointerValue<'m, 'ctx>` para parâmetros, constantes e resultados de
  ponteiro;
- `StructValue<'m, 'ctx>` para parâmetros, constantes e resultados de struct;
- `ArrayValue<'m, 'ctx>` para parâmetros, constantes e resultados de array;
- `VectorValue<'m, 'ctx>` para parâmetros, constantes e resultados de vetor.

Os oito são handles `Copy` e `Clone` ligados à região do módulo `'m` e à região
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
| `value.to_value()` | `Value<'m, 'ctx>` | Apaga o handle tipado para um `Value` universal. |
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
| `value.to_value()` | `Value<'m, 'ctx>` | Apaga o handle tipado para um `Value` universal. |
| `value.name()` | `Result<String, Error>` | Nome atual da função. |
| `value.set_name(name)` | `Result<(), Error>` | Renomeia a função subjacente. |
| `value.function_type()` | `Result<Type<'ctx>, Error>` | Tipo de assinatura da função no contexto dono. |
| `value.is_same(other)` | `bool` | Compara os valores de função LLVM subjacentes. |

Renomear por `FunctionValue` atualiza o nome da função para
`Module::named_function`: o nome antigo deixa de resolver e o novo encontra a
mesma `Function`. Um byte zero interno retorna `ErrorKind::NulInString` sem
alterar o nome. Um `FunctionValue` obsoleto retorna
`ErrorKind::InvalidArgument` com `function value is no longer valid` em
`name`, `set_name`, `to_value` e `function_type`; `is_same` compara os handles
subjacentes sem validação de época.

## InstructionValue

Métodos do builder para chamadas e terminadores retornam `InstructionValue`.
Métodos aritméticos retornam `IntValue`, porque o tipo de resultado é sempre
inteiro.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.to_value()` | `Value<'m, 'ctx>` | Apaga o handle tipado para um `Value` universal. |
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Tipo do resultado; terminadores e chamadas void têm o tipo `void`. |
| `value.name()` | `Result<String, Error>` | Nome atual do resultado da instrução. |
| `value.set_name(name)` | `Result<(), Error>` | Renomeia o resultado de uma instrução não void. |
| `value.as_int_value()` | `Result<IntValue<'m, 'ctx>, Error>` | Visão inteira de uma instrução com resultado inteiro. |
| `value.as_pointer_value()` | `Result<PointerValue<'m, 'ctx>, Error>` | Visão de ponteiro de uma instrução com resultado de ponteiro. |
| `value.as_struct_value()` | `Result<StructValue<'m, 'ctx>, Error>` | Visão de struct de uma instrução com resultado de struct. |
| `value.as_array_value()` | `Result<ArrayValue<'m, 'ctx>, Error>` | Visão de array de uma instrução com resultado de array. |
| `value.as_vector_value()` | `Result<VectorValue<'m, 'ctx>, Error>` | Visão de vetor de uma instrução com resultado de vetor. |
| `value.replace_all_uses_with(replacement)` | `Result<(), Error>` | Substitui todo uso desta instrução por `replacement`. |
| `value.is_same(other)` | `bool` | Compara as instruções LLVM subjacentes. |

Um nome não vazio em uma instrução de tipo void retorna
`ErrorKind::InvalidArgument` com `void instruction cannot have a name` antes de
chamar o LLVM; `ret void`, `unreachable` e chamadas void não têm nome em IR
válida. Passar string vazia limpa o nome. Um byte zero interno retorna
`ErrorKind::NulInString`.

`as_int_value()` retorna `ErrorKind::InvalidArgument` com
`value is not an integer` para chamadas void, terminadores e qualquer outro
resultado não inteiro. As outras visões tipadas retornam `value is not a
pointer`, `value is not a struct`, `value is not an array` ou `value is not a
vector` para tipos de resultado incompatíveis, e todas as visões tipadas
rejeitam instruções obsoletas com `instruction is no longer valid`.

## Utilitários de instrução

`InstructionValue` expõe utilitários de inspeção e edição de instruções. Todo
método verifica primeiro se a instrução ainda está atual; um handle obsoleto
retorna `ErrorKind::InvalidArgument` com `instruction is no longer valid`.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.opcode()` | `Result<Opcode, Error>` | Opcode classificado; códigos desconhecidos permanecem `Opcode::Unknown(u32)`. |
| `value.parent_block()` | `Result<BasicBlock<'m, 'ctx>, Error>` | Bloco que contém a instrução. |
| `value.next_instruction()` | `Result<Option<InstructionValue<'m, 'ctx>>, Error>` | Próxima instrução no mesmo bloco, ou `None`. |
| `value.previous_instruction()` | `Result<Option<InstructionValue<'m, 'ctx>>, Error>` | Instrução anterior no mesmo bloco, ou `None`. |
| `value.is_terminator()` | `Result<bool, Error>` | Se a instrução é um terminador. |
| `value.erase_from_parent()` | `Result<(), Error>` | Apaga uma instrução sem usos e incrementa a epoch de instruções do módulo. |
| `value.replace_all_uses_with(replacement)` | `Result<(), Error>` | RAUW de uma instrução. |
| `value.add_phi_incoming(value, block)` | `Result<(), Error>` | Adiciona uma entrada incoming a uma instrução PHI. |
| `value.phi_incoming_count()` | `Result<usize, Error>` | Número de entradas incoming do PHI. |
| `value.phi_incoming_value(index)` | `Result<Value<'m, 'ctx>, Error>` | Valor incoming em um índice baseado em zero. |
| `value.phi_incoming_block(index)` | `Result<BasicBlock<'m, 'ctx>, Error>` | Bloco predecessor incoming em um índice baseado em zero. |
| `value.tail_call_kind()` | `Result<TailCallKind, Error>` | Tipo de tail call de uma instrução de chamada. |
| `value.set_tail_call_kind(kind)` | `Result<(), Error>` | Define o tipo de tail call de uma instrução de chamada. |

`erase_from_parent` rejeita uma instrução que ainda possui usuários com
`instruction is still used` antes de chamar o LLVM. Em caso de sucesso, todos os
handles de instrução criados antes da exclusão ficam obsoletos.
`replace_all_uses_with` exige que o substituto pertença ao mesmo módulo e tenha
o mesmo tipo; os erros são `replacement value belongs to a different LLVM
module` e `replacement value type does not match original value type`.

Os helpers de PHI rejeitam instruções que não são PHI com `instruction is not a
phi node`, blocos estrangeiros ou obsoletos com `basic block belongs to a
different LLVM module` ou `basic block is no longer valid`, blocos em outra
função com `phi incoming block must be in the same function`, blocos duplicados
com `phi already has an incoming entry for this block`, tipos incompatíveis com
`phi incoming value type does not match phi type` e índices fora da faixa com
`phi incoming index {} is out of bounds`.

`TailCallKind` espelha os códigos do LLVM: `None` (0), `Tail` (1), `MustTail`
(2), `NoTail` (3) e `Unknown(u32)`, com `code()` e `name()`. Os métodos de tail
call rejeitam instruções que não são chamadas com `instruction is not a call` e
códigos desconhecidos antes de chamar o LLVM.

## PointerValue

Obtenha um `PointerValue` de `Builder::build_alloca`, `build_array_alloca`,
`build_malloc`, `build_array_malloc`, `build_struct_gep`,
`Parameter::as_pointer_value`, `InstructionValue::as_pointer_value` ou
`Value::to_pointer_value`.

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `value.to_value()` | `Value<'m, 'ctx>` | Apaga o handle tipado para um `Value` universal. |
| `value.value_type()` | `Result<Type<'ctx>, Error>` | Tipo de ponteiro no seu contexto. |
| `value.address_space()` | `Result<u32, Error>` | Espaço de endereço do tipo de ponteiro. |
| `value.name()` | `Result<String, Error>` | Nome atual; constantes e valores sem nome retornam string vazia. |
| `value.set_name(name)` | `Result<(), Error>` | Renomeia um parâmetro ou resultado de instrução; constantes retornam `value does not support naming`. |
| `value.is_same(other)` | `bool` | Compara os valores LLVM subjacentes. |

`Parameter::as_pointer_value()`, `InstructionValue::as_pointer_value()` e
`Value::to_pointer_value()` rejeitam valores que não são ponteiro com
`ErrorKind::InvalidArgument` e `value is not a pointer`.

## StructValue, ArrayValue e VectorValue

Obtenha esses handles de `Parameter::as_struct_value()`,
`Parameter::as_array_value()`, `Parameter::as_vector_value()`,
`InstructionValue::as_struct_value()`, `InstructionValue::as_array_value()`,
`InstructionValue::as_vector_value()`, das conversões correspondentes
`Value::to_*_value()`, ou de constantes embrulhadas com
`ConstantValue::to_value(&module)` e convertidas por `Value::to_struct_value`,
`to_array_value` ou `to_vector_value`.

Os três fornecem `to_value()`, `value_type()`, `name()`, `set_name(name)` e
`is_same(other)` com as mesmas regras de nomeação e handles obsoletos de
`PointerValue`. `StructValue` envolve valores struct sem método de consulta
adicional; `ArrayValue::element_count()` retorna o comprimento do array como
`Result<u64, Error>`, e `VectorValue::element_count()` retorna a quantidade de
elementos do vetor como `Result<u32, Error>`. Visões incompatíveis retornam
`ErrorKind::InvalidArgument` com `value is not a struct`, `value is not an
array` ou `value is not a vector`.

## Value

`Value<'m, 'ctx>` é o handle emprestado universal para qualquer valor do
módulo: argumentos, blocos básicos, funções, instruções, globais, aliases,
IFuncs, endereços de bloco e constantes. `IntValue`, `FloatValue`,
`FunctionValue`, `InstructionValue`, `PointerValue`, `StructValue`,
`ArrayValue`, `VectorValue`, `BlockAddressValue`, `GlobalVariable`,
`GlobalAlias` e `GlobalIFunc` fornecem `to_value()`;
`ConstantValue::to_value(&module)` envolve uma constante com dono no contexto
como um valor ligado ao módulo, e `Module::value_of_constant(constant)` faz o
mesmo com verificação explícita de posse do módulo.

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
| `value.to_pointer_value()` | `Result<PointerValue, Error>` | Visão de ponteiro ou `value is not a pointer`. |
| `value.to_struct_value()` | `Result<StructValue, Error>` | Visão de struct ou `value is not a struct`. |
| `value.to_array_value()` | `Result<ArrayValue, Error>` | Visão de array ou `value is not an array`. |
| `value.to_vector_value()` | `Result<VectorValue, Error>` | Visão de vetor ou `value is not a vector`. |
| `value.replace_all_uses_with(replacement)` | `Result<(), Error>` | Substitui todo uso deste valor por `replacement`; ambos os valores precisam compartilhar módulo e tipo. |
| `value.to_global_variable()` | `Result<GlobalVariable, Error>` | Visão de variável global ou `value is not a global variable`. |
| `value.to_global_alias()` | `Result<GlobalAlias, Error>` | Visão de alias ou `value is not a global alias`. |
| `value.to_global_ifunc()` | `Result<GlobalIFunc, Error>` | Visão de IFunc ou `value is not a global ifunc`. |
| `value.to_block_address()` | `Result<BlockAddressValue, Error>` | Visão de endereço de bloco ou `value is not a block address`. |

`value_of_constant` retorna `ErrorKind::WrongOwner` com `value belongs to a
different LLVM context` para constante estrangeira. Epochs de exclusão são
verificados antes do LLVM: valor global, bloco, instrução ou valor genérico
obsoleto retorna `ErrorKind::InvalidArgument` com `global value is no longer
valid`, `basic block is no longer valid`, `instruction is no longer valid` ou
`value is no longer valid`. Conversões tipadas de `Parameter` obsoleto
retornam `parameter is no longer valid`, conversões de valor de função
retornam `function value is no longer valid`, e um `BlockAddressValue`
obsoleto retorna `value is no longer valid`.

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
