# Otimização e pipelines de passes

O módulo `passes` envolve o New Pass Manager do LLVM. Ele possui opções
tipadas de pass builder, expõe presets de otimização padrão, executa pipelines
de módulo e de função, valida o texto do pipeline antes de chamar o LLVM e
converte diagnósticos de pipeline do LLVM em `ErrorKind::PassPipelineFailed`.
O gerenciador de passes legado removido não é envolvido.

## Opções do pass builder

`PassBuilderOptions` é dono de uma alocação de opções do LLVM e a libera
exatamente uma vez ao cair. Crie-a com `PassBuilderOptions::new()`. Todo setter
retorna `Result<(), Error>` e valida sua entrada antes de chamar o LLVM.

| Setter | Efeito |
|--------|--------|
| `set_verify_each(bool)` | Adiciona o VerifierPass do LLVM e ativa a verificação do módulo depois da execução no sllvm. |
| `set_debug_logging(bool)` | Ativa ou desativa o log de depuração do pass builder do LLVM. |
| `set_aa_pipeline(*str)` | Instala um pipeline de alias analysis customizado. A string é copiada para um buffer com dono guardado em `PassBuilderOptions`, porque o LLVM mantém o ponteiro sem copiá-lo. Texto vazio retorna `InvalidArgument` com `AA pipeline must not be empty`; um NUL interior retorna `NulInString` com o deslocamento do byte. O pipeline anterior permanece instalado em falha de validação. |
| `set_loop_interleaving(bool)` | Ativa ou desativa interleaving de loops. |
| `set_loop_vectorization(bool)` | Ativa ou desativa vetorização de loops. |
| `set_slp_vectorization(bool)` | Ativa ou desativa vetorização superword-level parallelism. |
| `set_loop_unrolling(bool)` | Ativa ou desativa desenrolamento de loops. |
| `set_forget_all_scev_in_loop_unroll(bool)` | Ativa ou desativa o esquecimento de todo o estado SCEV durante o desenrolamento de loops. |
| `set_licm_mssa_opt_cap(u32)` | Define o limite de otimização MSSA do LICM. |
| `set_licm_mssa_no_acc_for_promotion_cap(u32)` | Define o limite de não-acumulação para promoção MSSA do LICM. |
| `set_call_graph_profile(bool)` | Ativa ou desativa o processamento de perfil de call graph. |
| `set_merge_functions(bool)` | Ativa ou desativa a fusão de funções. |
| `set_inliner_threshold(i64)` | Define o limite do inliner; valores fora de `-2147483648..=2147483647` retornam `InvalidArgument` com `inliner threshold must fit in a 32-bit signed integer`. |

O buffer do pipeline de alias analysis permanece vivo durante toda a vida das
opções, então um objeto de opções pode ser reutilizado em execuções repetidas.
Chamar `set_aa_pipeline` novamente substitui o buffer somente depois que a nova
string é validada e instalada.

## Presets de pipeline

`PassPipelinePreset` é um enum `Copy` com `name()` e `pipeline()`:

| Preset | `name()` | `pipeline()` | Comportamento |
|--------|----------|--------------|---------------|
| `O0` | `O0` | `default<O0>` | Sem pipeline de otimização. |
| `O1` | `O1` | `default<O1>` | Otimização moderada. |
| `O2` | `O2` | `default<O2>` | Otimização padrão. |
| `O3` | `O3` | `default<O3>` | Otimização agressiva. |
| `Os` | `Os` | `default<Os>` | Aplica `optsize` a cada função definida e executa `default<O2>`. |
| `Oz` | `Oz` | `default<Oz>` | Aplica `minsize` a cada função definida e executa `default<O2>`. |

O LLVM 23 removeu `default<Os>` e `default<Oz>` como tokens autônomos de
pipeline; passá-los diretamente ao LLVM encerra o processo com erro fatal. O
runner de módulo reconhece as strings exatas `default<Os>` e `default<Oz>` e as
executa pelo caminho de migração documentado do LLVM 23: anexa `optsize` ou
`minsize` a cada função definida que ainda não carrega esse atributo e executa
`default<O2>`. Declarações não são alteradas. Um pipeline combinado que ainda
contém um desses tokens removidos, como `default<Os>,verify`, retorna
`ErrorKind::PassPipelineFailed` antes de chamar o LLVM.

As strings de preset são pipelines de módulo. `run_passes_on_function` rejeita
pipelines `default<...>` com `PassPipelineFailed` e
`module pipeline presets cannot run on a single function; use run_passes`; use
nomes de passes de função como `instcombine` ou `mem2reg,sroa` nesse runner.

## Executando pipelines

```seal
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::run_passes;

let mut options = PassBuilderOptions::new()?;
options.set_verify_each(true)?;
options.set_loop_vectorization(true)?;
run_passes(&module, PassPipelinePreset::O2.pipeline(), &machine, &options)?;
```

`run_passes(module, pipeline, target_machine, options)` aceita uma string de
pipeline de módulo na mesma sintaxe de `opt -passes=...`. Formas comuns:

| Pipeline | Propósito |
|----------|-----------|
| `default<O0>` até `default<O3>` | Níveis padrão de otimização. |
| `default<Os>` / `default<Oz>` | Presets de tamanho executados via `optsize` / `minsize` e `default<O2>`. |
| `function(instcombine,dce)` | Pipeline de passes de função aplicado a cada função. |
| `function(mem2reg,sroa,instcombine)` | Promove memória e limpa IR escalar. |
| `function(loop-vectorize)` | Vetoriza loops elegíveis. |
| `verify` | Executa o verificador de módulo. |
| `default<O2>,verify` | Otimização padrão seguida do passe verificador. |

Ordem de validação e execução:

1. O texto do pipeline é checado: texto vazio retorna `InvalidArgument` com
   `pass pipeline must not be empty`; um NUL interior retorna `NulInString`
   com o deslocamento do byte; tokens de preset removidos em pipelines
   combinados retornam `PassPipelineFailed`.
2. O módulo é verificado antes de chamar o LLVM. IR inválida retorna
   `VerifyFailed` sem chamar o LLVM e sem avançar epochs de handles.
3. Para `default<Os>` e `default<Oz>` exatos, o atributo de tamanho é anexado a
   cada função definida.
4. `LLVMRunPasses` executa com o `TargetMachine` vivo e as opções fornecidos.
   Qualquer `LLVMErrorRef` retornado é consumido, sua mensagem é copiada e
   liberada, e a falha vira `PassPipelineFailed` com essa mensagem. Mensagem
   ausente sintetiza `pass pipeline failed`.
5. Todas as épocas de valores globais, blocos e instruções do módulo avançam
   de forma conservadora depois da chamada ao LLVM, em sucesso e em falha.
   Handles capturados antes da execução ficam obsoletos e retornam erros
   tipados; busque-os novamente ou execute passes em um módulo clonado.
6. Quando `set_verify_each(true)` está ativo, o módulo inteiro é verificado de
   novo depois de uma execução bem-sucedida e retorna `VerifyFailed` se o
   resultado for inválido.

`run_passes_on_function(function, pipeline, target_machine, options)` segue as
mesmas regras de validação e epochs para uma única função. Ele primeiro checa o
epoch do handle de função (`InvalidArgument` com `function is no longer valid`),
verifica a função antes do LLVM, executa um pipeline de passes de função e
avança todas as épocas de handles do módulo depois da chamada ao LLVM. Com
`set_verify_each(true)` ele verifica o módulo inteiro depois do sucesso.

O objeto de módulo continua utilizável depois de um pipeline falho ou
bem-sucedido; apenas handles emprestados capturados ficam obsoletos. O target
machine e as opções precisam continuar vivos durante a chamada.

## Erros

| Condição | Tipo e mensagem |
|----------|-----------------|
| Pipeline vazio | `InvalidArgument`: `pass pipeline must not be empty` |
| NUL interior no pipeline | `NulInString`: `interior zero byte at position N` |
| Preset de tamanho removido combinado | `PassPipelineFailed`: `LLVM 23 removed default<Os> and default<Oz>; run the exact preset pipeline or use default<O2> with optsize or minsize attributes` |
| Preset de módulo passado ao runner de função | `PassPipelineFailed`: `module pipeline presets cannot run on a single function; use run_passes` |
| IR inválida antes da execução | `VerifyFailed` com a mensagem do verificador do LLVM |
| Nome de passe inválido ou pipeline malformado | `PassPipelineFailed` com o diagnóstico copiado do LLVM |
| IR inválida depois da execução com `verify_each` | `VerifyFailed` com a mensagem do verificador do LLVM |
| Handle de função obsoleto | `InvalidArgument`: `function is no longer valid` |
| Pipeline AA vazio | `InvalidArgument`: `AA pipeline must not be empty` |
| Limite de inliner fora da faixa | `InvalidArgument`: `inliner threshold must fit in a 32-bit signed integer` |

## Exemplo de ponta a ponta

```seal
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::Module;
use sllvm::PassBuilderOptions;
use sllvm::PassPipelinePreset;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::run_passes;
use sllvm::targets::host_triple;

func optimize_and_emit() -> Result<(), Error> {
  let context = Context::new()?;
  let mut module = Module::new(&context, "optimized")?;
  // Construa a IR aqui.
  let target = Target::host()?;
  let triple = host_triple()?;
  let mut machine_options = TargetMachineOptions::new()?;
  machine_options.set_optimization_level(CodeGenOptimizationLevel::None)?;
  let machine = TargetMachine::new(target, triple.as_str(), &machine_options)?;
  machine.configure_module(&mut module)?;

  let mut options = PassBuilderOptions::new()?;
  options.set_verify_each(true)?;
  options.set_loop_interleaving(true)?;
  options.set_loop_vectorization(true)?;
  options.set_slp_vectorization(true)?;
  options.set_loop_unrolling(true)?;
  run_passes(&module, PassPipelinePreset::O2.pipeline(), &machine, &options)?;
  module.verify()?;
  machine.emit_object_to_file(&module, "optimized.o")
}
```

O consumidor linka e executa o objeto emitido com o driver do compilador host,
por exemplo `cc optimized.o -o optimized` e depois `./optimized`. O teste
`tests/pass_pipeline_e2e.sl` executa toda a sequência `IR -> otimizar -> emitir
objeto -> linkar -> executar` com `std::process` para cada preset e verifica o
código de saída 55, provando comportamento equivalente do programa em `O0`,
`O1`, `O2`, `O3`, `Os` e `Oz`.
