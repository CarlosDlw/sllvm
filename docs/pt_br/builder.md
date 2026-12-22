# Construtor de instruções

`Builder<'m, 'ctx>` é dono de um construtor de instruções do LLVM e empresta o
módulo que edita. Ele descarta o builder do LLVM exatamente uma vez no `Drop`.
Descartar ou emprestar o módulo de forma mutável enquanto o builder está vivo é
erro de compilação. Toda assinatura pública usa apenas tipos Seal seguros: sem
ponteiros raw, handles C ou `unsafe`.

`Builder::new(&module)` cria um builder sem posição. Defina uma posição antes
de construir qualquer instrução.

## Posições

| Método | Resultado | Significado |
|--------|-----------|-------------|
| `builder.position_at_end(block)` | `Result<(), Error>` | Insere novas instruções no fim de `block`. |
| `builder.position_before(instruction)` | `Result<(), Error>` | Insere novas instruções imediatamente antes de `instruction`. |
| `builder.clear_insertion_point()` | `Result<(), Error>` | Remove a posição de inserção. |
| `builder.insertion_block()` | `Option<BasicBlock<'m, 'ctx>>` | Bloco de inserção atual, ou `None` sem posição. |
| `builder.context()` | `*'ctx Context` | Contexto dono do builder. |

A validação de posição roda antes de chamar o LLVM:

- Construir sem posição retorna `ErrorKind::InvalidArgument` com
  `builder has no insertion position`.
- `position_at_end` em um bloco que já tem terminador, e construir um
  não terminador no fim de um bloco terminado, retornam
  `ErrorKind::InvalidArgument` com `basic block already has a terminator`.
- Passar um bloco de outro módulo para `position_at_end` retorna
  `ErrorKind::WrongOwner` com `basic block belongs to a different LLVM module`.
- Passar uma instrução de outro módulo para `position_before` retorna
  `ErrorKind::WrongOwner` com
  `instruction belongs to a different LLVM module`.

Uma posição que falha mantém a posição anterior inalterada. Para inserir antes
de um terminador existente, chame `position_before(terminador)`; construções
não terminadoras continuam válidas ali e são colocadas na ordem das chamadas
pelo LLVM. Um bloco aceita apenas um terminador.

## Constantes

`builder.int_constant(type, value)` cria uma constante inteira e retorna
`Result<IntValue<'m, 'ctx>, Error>`.

- `type` precisa ser um tipo inteiro no contexto do builder. Tipo não inteiro
  retorna `ErrorKind::InvalidArgument` com `type is not an integer type`; tipo
  de outro contexto retorna `ErrorKind::WrongOwner` com
  `type belongs to a different LLVM context`.
- `value` é um `i64`. Os bits baixos são usados para a largura de destino;
  valores negativos ativam a regra de extensão de sinal do LLVM para larguras
  acima de 64 bits.
- O handle de constante empresta o módulo. `IntValue::set_name` rejeita
  constantes com `integer constant cannot be named`.

## Aritmética inteira

| Método | Instrução LLVM |
|--------|----------------|
| `builder.build_add(lhs, rhs, name)` | `add` |
| `builder.build_sub(lhs, rhs, name)` | `sub` |
| `builder.build_mul(lhs, rhs, name)` | `mul` |
| `builder.build_sdiv(lhs, rhs, name)` | `sdiv` |
| `builder.build_udiv(lhs, rhs, name)` | `udiv` |
| `builder.build_srem(lhs, rhs, name)` | `srem` |
| `builder.build_urem(lhs, rhs, name)` | `urem` |

Cada método retorna `Result<IntValue<'m, 'ctx>, Error>`. Os dois operandos
precisam ser inteiros do módulo do builder com o mesmo tipo:

- valor de outro módulo retorna `ErrorKind::WrongOwner` com
  `value belongs to a different LLVM module`;
- operandos de tipos diferentes retornam `ErrorKind::InvalidArgument` com
  `integer operands must have the same type`;
- um byte zero interno em `name` retorna `ErrorKind::NulInString` antes de
  chamar o LLVM; nome vazio cria uma instrução sem nome.

O IR builder do LLVM pode dobrar aritmética cujos dois operandos são
constantes. O `IntValue` retornado passa a envolver a constante dobrada, então
nomeá-la retorna `integer constant cannot be named`; use um parâmetro ou
resultado de instrução quando precisar de uma instrução aritmética nomeada.

## Terminadores

| Método | Válido quando | Resultado |
|--------|---------------|-----------|
| `builder.build_ret(value)` | A função atual retorna um tipo compatível com `value` | `InstructionValue<'m, 'ctx>` |
| `builder.build_ret_void()` | A função atual retorna `void` | `InstructionValue<'m, 'ctx>` |
| `builder.build_br(destination)` | O destino está na função atual | `InstructionValue<'m, 'ctx>` |
| `builder.build_condbr(condition, then_block, else_block)` | `condition` é `i1`; os dois destinos estão na função atual | `InstructionValue<'m, 'ctx>` |
| `builder.build_unreachable()` | O bloco atual não tem terminador | `InstructionValue<'m, 'ctx>` |

Terminadores retornam handles `InstructionValue` de tipo void; nome não vazio é
rejeitado com `void instruction cannot have a name`. Erros de validação:

- `build_ret` em função void: `ErrorKind::InvalidArgument` com
  `function return type is void; use build_ret_void`;
- `build_ret_void` em função não void: `ErrorKind::InvalidArgument` com
  `function return type is not void`;
- valor de retorno incompatível: `ErrorKind::InvalidArgument` com
  `return value type does not match function return type`;
- valor ou condição de outro módulo: `ErrorKind::WrongOwner` com
  `value belongs to a different LLVM module`;
- condição não `i1`: `ErrorKind::InvalidArgument` com
  `condition must be an i1 integer value`;
- destino de branch em outra função: `ErrorKind::InvalidArgument` com
  `branch destination must be in the same function`.

## Chamadas

`builder.build_call(function, arguments, name)` constrói uma chamada direta e
retorna `Result<InstructionValue<'m, 'ctx>, Error>`. `arguments` é um slice
Seal de handles `IntValue`, como `&args[..]`.

- O destino precisa pertencer ao módulo do builder; senão a chamada retorna
  `ErrorKind::WrongOwner` com
  `function value belongs to a different LLVM module`.
- Cada argumento precisa pertencer ao módulo do builder; senão a chamada retorna
  `ErrorKind::WrongOwner` com `value belongs to a different LLVM module`.
- A quantidade de argumentos precisa ser pelo menos o número de parâmetros
  fixos, e exatamente igual em funções sem varargs. Senão a chamada retorna
  `ErrorKind::InvalidArgument` com
  `call argument count does not match function signature`.
- Cada argumento fixo precisa casar com o tipo do parâmetro. Senão a chamada
  retorna `ErrorKind::InvalidArgument` com
  `call argument N type does not match function parameter type`.
- Um destino que retorna void exige `name` vazio. Nome não vazio retorna
  `ErrorKind::InvalidArgument` com `void call cannot have a name`; o verificador
  do LLVM proíbe instruções void nomeadas. Nome vazio é válido e produz uma
  chamada sem nome.
- Um byte zero interno em `name` retorna `ErrorKind::NulInString` antes de
  chamar o LLVM.

Use `call.as_int_value()` para consumir o resultado inteiro de uma chamada. Uma
chamada void rejeita `as_int_value()` com `value is not an integer`.

## Exemplo

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;

func build_choose_module(context: *Context) -> Result<Module, Error> {
  let module = Module::new(context, "choose")?;
  let i32_type = context.int32_type()?;
  let i1_type = context.int1_type()?;
  let params = [i1_type, i32_type, i32_type];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("choose", function_type)?;
  let condition_parameter = function.param(0)?;
  let condition = condition_parameter.as_int_value()?;
  let left_parameter = function.param(1)?;
  let left = left_parameter.as_int_value()?;
  let right_parameter = function.param(2)?;
  let right = right_parameter.as_int_value()?;
  let entry = function.append_basic_block("entry")?;
  let then_block = function.append_basic_block("then")?;
  let else_block = function.append_basic_block("else")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let one = builder.int_constant(i32_type, 1)?;
  let adjusted = builder.build_add(left, one, "adjusted")?;
  builder.build_condbr(condition, then_block, else_block)?;
  builder.position_at_end(then_block)?;
  builder.build_ret(adjusted)?;
  builder.position_at_end(else_block)?;
  builder.build_ret(right)?;
  module.verify()?;
  Result::Ok(module)
}
```

## Tempo de vida e segurança

`Builder<'m, 'ctx>` empresta o módulo pela região do builder. Um handle de
valor ou instrução retornado pelo builder está ligado à região do módulo, não
ao empréstimo do builder, então continua utilizável depois de mudanças de
posição: um valor calculado no bloco de entrada pode ser retornado de um bloco
sucessor.

A camada FFI valida handles do builder, converte nomes pelo helper C
compartilhado que rejeita NUL e verifica todo handle retornado antes de
envolve-lo. O LLVM é dono dos valores e instruções do módulo; o `Builder` é dono
apenas do objeto builder do LLVM e o libera uma vez no drop. Veja
[values.md](values.md) para os handles tipados, [functions.md](functions.md)
para assinaturas de funções e [architecture.md](architecture.md) para o modelo
de camadas.
