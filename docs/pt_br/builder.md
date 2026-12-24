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

## Flags inteiros e operações bit a bit

`IntegerArithmeticFlags` carrega os modificadores `nsw`, `nuw` e `exact`.
Construa conjuntos com `none()`, `nsw()`, `nuw()`, `exact()` ou
`from_bools(nsw, nuw, exact)`, e consulte com `has_nsw()`, `has_nuw()`,
`has_exact()` e `is_empty()`.

| Método | Aceita |
|--------|--------|
| `build_add_with_flags`, `build_sub_with_flags`, `build_mul_with_flags` | `nsw` e `nuw` |
| `build_sdiv_with_flags`, `build_udiv_with_flags` | `exact` |
| `build_shl_with_flags` | `nsw` e `nuw` |
| `build_lshr_with_flags`, `build_ashr_with_flags` | `exact` |

Cada método com flags valida posse e tipos inteiros iguais como a aritmética
simples e rejeita flags não suportadas antes de chamar o LLVM com
`ErrorKind::InvalidArgument` e `nsw flag is not valid for NAME`, `nuw flag is
not valid for NAME` ou `exact flag is not valid for NAME`.

Deslocamentos e operações bit a bit simples são `build_shl`, `build_lshr`,
`build_ashr`, `build_and`, `build_or` e `build_xor`. Todos retornam
`Result<IntValue<'m, 'ctx>, Error>` e usam a mesma validação de operandos da
aritmética inteira.

## Constantes e aritmética de ponto flutuante

`builder.float_constant(float_type, value)` cria uma constante de ponto
flutuante a partir de um `f64` e retorna `Result<FloatValue<'m, 'ctx>, Error>`.
Tipo de outro contexto retorna `ErrorKind::WrongOwner` com
`type belongs to a different LLVM context`; tipo não flutuante retorna
`ErrorKind::InvalidArgument` com `type is not a floating-point type`.
`FloatValue` fornece `value_type()`, `to_value()`, `name()`, `set_name()` e
`is_same()`. Nomear uma constante retorna `ErrorKind::InvalidArgument` com
`floating-point constant cannot be named`.

`build_fadd`, `build_fsub`, `build_fmul`, `build_fdiv`, `build_frem` e
`build_fneg` retornam `Result<FloatValue<'m, 'ctx>, Error>`. As variantes
`_with_flags` aceitam um `FastMathFlags`. Os dois operandos precisam ser valores
de ponto flutuante do módulo do builder com o mesmo tipo; valor de outro módulo
retorna `ErrorKind::WrongOwner` com `value belongs to a different LLVM module`
e tipo diferente retorna `ErrorKind::InvalidArgument` com `floating operands
must have the same type`.

`FastMathFlags` espelha `LLVMFastMathFlags`: `allow_reassoc()` (bit 0),
`no_nans()` (bit 1), `no_infs()` (bit 2), `no_signed_zeros()` (bit 3),
`allow_reciprocal()` (bit 4), `allow_contract()` (bit 5) e `approx_func()`
(bit 6). `all()` retorna todos os sete bits (`127`). `from_bits(bits)` rejeita
qualquer bit fora de `0..=127` com `ErrorKind::InvalidArgument` e
`unknown fast-math flag`. `bits()`, `contains(other)`, `union(other)` e
`is_empty()` inspecionam os valores de flag.

## Comparações

`build_icmp(predicate, lhs, rhs, name)` aceita um `IntPredicate` e retorna um
`IntValue` `i1`. `IntPredicate` fornece `Eq`, `Ne`, `Ugt`, `Uge`, `Ult`,
`Ule`, `Sgt`, `Sge`, `Slt`, `Sle` e `Unknown(u32)` com os códigos LLVM 32 a 41.
`build_fcmp(predicate, lhs, rhs, name)` aceita um `RealPredicate` e retorna um
`IntValue` `i1`. `RealPredicate` fornece `False`, `Oeq`, `Ogt`, `Oge`, `Olt`,
`Ole`, `One`, `Ord`, `Uno`, `Ueq`, `Ugt`, `Uge`, `Ult`, `Ule`, `Une`, `True` e
`Unknown(u32)` com os códigos LLVM 0 a 15. Os dois enums fornecem `code()` e
`name()`.

Posse e tipos iguais dos operandos são validados como na aritmética. Predicado
inteiro `Unknown` retorna `ErrorKind::InvalidArgument` com `unknown integer
comparison predicate`; predicado flutuante fora da faixa retorna
`ErrorKind::InvalidArgument` com `unknown floating-point comparison predicate`.

## Casts e freeze

| Método | Origem para destino |
|--------|---------------------|
| `build_trunc(value, destination_type, name)` | Inteiro para inteiro mais estreito |
| `build_zext(value, destination_type, name)` | Inteiro para inteiro mais largo |
| `build_sext(value, destination_type, name)` | Inteiro para inteiro mais largo |
| `build_fptrunc(value, destination_type, name)` | Ponto flutuante para ponto flutuante mais estreito |
| `build_fpext(value, destination_type, name)` | Ponto flutuante para ponto flutuante mais largo |
| `build_fptoui(value, destination_type, name)` | Ponto flutuante para inteiro |
| `build_fptosi(value, destination_type, name)` | Ponto flutuante para inteiro |
| `build_uitofp(value, destination_type, name)` | Inteiro para ponto flutuante |
| `build_sitofp(value, destination_type, name)` | Inteiro para ponto flutuante |
| `build_ptrtoint(value, destination_type, name)` | `Value` ponteiro para inteiro |
| `build_inttoptr(value, destination_type, name)` | Inteiro para `Value` ponteiro |
| `build_bitcast(value, destination_type, name)` | `Value` ponteiro ou escalar/vetor fixo de mesma largura |
| `build_addrspacecast(value, destination_type, name)` | Ponteiro para ponteiro com espaço de endereço diferente |
| `build_freeze(value, name)` | Qualquer `Value` de primeira classe |

Casts inteiros e flutuantes retornam o handle tipado correspondente;
operações de ponteiro e `freeze` retornam `Value<'m, 'ctx>`. Tipos de destino
pertencem ao contexto do builder e valores ao seu módulo. Erros de validação
incluem:

- categoria errada de destino: `trunc destination must be an integer type`,
  `zext destination must be an integer type`, `sext destination must be an
  integer type`, `fptrunc destination must be a floating-point type`, `fpext
  destination must be a floating-point type`, `fptoui destination must be an
  integer type`, `fptosi destination must be an integer type`, `uitofp
  destination must be a floating-point type`, `sitofp destination must be a
  floating-point type`, `ptrtoint destination must be an integer type` ou
  `inttoptr destination must be a pointer type`;
- largura errada de destino: `trunc requires source width greater than
  destination width`, `zext requires destination width greater than source
  width`, `sext requires destination width greater than source width`,
  `fptrunc requires source width greater than destination width` ou `fpext
  requires destination width greater than source width`;
- forma errada de ponteiro na origem ou destino: `ptrtoint source must be a
  pointer value`, `addrspacecast source must be a pointer value`, `addrspacecast
  destination must be a pointer type`, `bitcast cannot change address space;
  use build_addrspacecast`, `bitcast cannot convert between pointer and
  non-pointer types` ou `addrspacecast requires different source and
  destination address spaces`;
- tipo ou largura não suportados em bitcast: `bitcast requires scalar or
  fixed-vector types`, `bitcast requires source and destination types of the
  same bit width` ou `bitcast pointer width is not known without a data layout`;
- `freeze` em valor não primeira classe: `freeze requires a first-class value`.

## Terminadores estendidos

`build_switch(condition, default_destination, case_values, case_blocks)` exige
lista de casos não vazia com valores e blocos de mesmo tamanho; cada valor de
caso deve ser constante inteira do tipo da condição e distinto, e cada destino
deve estar na função atual. Erros incluem `switch requires at least one case`,
`switch case values and destinations must have the same length`, `switch case
value must be an integer constant`, `switch case value type must match
condition type`, `switch case values must be distinct` e `too many switch
cases`.

`build_indirectbr(address, destinations)` recebe um `Value` ponteiro e lista de
destinos não vazia e distinta. Erros incluem `indirectbr address must be a
pointer value`, `indirectbr requires at least one destination`, `indirectbr
destinations must be distinct` e `too many indirect branch destinations`.

`build_invoke(function, arguments, then_block, catch_block, name)` valida os
argumentos como `build_call`; os dois destinos precisam ser blocos diferentes
da função atual (senão `invoke then and catch destinations must be different`).
A verificação do LLVM exige que o destino de unwind comece com `landingpad` ou
outra instrução excepcional.

`build_landingpad(result_type, cleanup, clauses, name)` retorna um `Value`.
A função atual precisa ter personalidade (`landingpad requires a function
personality`); `result_type` deve ser um tipo struct no contexto do builder
(`landingpad result type must be a struct type`); cada cláusula deve ser uma
constante ponteiro ou array do contexto (`landingpad clause must be a pointer
or array constant`); e lista de cláusulas vazia exige cleanup (`landingpad
requires cleanup or at least one clause`). Excesso de cláusulas retorna `too
many landingpad clauses`.

`build_resume(exception)` exige valor de exceção não void e personalidade na
função; erros são `resume requires a function personality` e `resume requires
a non-void value`.

`build_callbr(function, arguments, default_destination, indirect_destinations,
name)` exige chamado interno LLVM (prefixo `llvm.`) e retorna `callbr callee
must be inline assembly or an LLVM intrinsic` caso contrário. A lista de
destinos indiretos deve ser não vazia, distinta do destino padrão e entre si
(`callbr requires at least one indirect destination`, `too many callbr
indirect destinations`, `callbr destinations must be distinct`). Para assembly
inline use `build_callbr_inline_asm(callee, arguments, default_destination,
indirect_destinations, name)`; o assembly inline deve pertencer ao contexto do
builder e ter restrição de label (`!`), senão `callbr inline assembly requires
a label constraint`. As duas formas validam argumentos de chamada como
`build_call` e destinos como `build_br`.

`build_ret_float(value)` constrói um `ret` de ponto flutuante e valida a função
atual com os mesmos erros de `build_ret`: tipos incompatíveis retornam `return
value type does not match function return type` e função void retorna
`function return type is void; use build_ret_void`.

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
