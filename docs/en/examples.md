# Examples

Seven standalone example packages live under `examples/`. Each has its own
`seal.toml` and `src/main.sl`, depends on the repository root by path, and is
tested in release mode by `tests/examples_acceptance.sl`. Run any example from
the repository root with workspace package selection:

```console
$ seal run -p minimal-ir --release --offline --color=never
$ seal run -p kaleidoscope --release --offline --color=never
$ seal run -p debug-info --release --offline --color=never
$ seal run -p target-layout --release --offline --color=never
$ seal run -p pass-pipeline --release --offline --color=never
$ seal run -p error-handling --release --offline --color=never
$ seal run -p jit-repl --release --offline --color=never
$ seal run -p jit-repl --release --offline --color=never -- "7 * 6" "100 - 58"
```

All seven commands, or `seal task examples`, are expected to exit with status 0.
The root manifest lists the examples as workspace members
(`members = ["examples/*"]`), so `-p <package>` resolves from the repository
root. Running `seal run --project examples/<name>` directly is rejected by
Seal because the path dependency to the repository root leaves that project
root.

## Example index

| Package | Source | What it demonstrates | Acceptance marker |
|---------|--------|----------------------|-------------------|
| `minimal-ir` | [`examples/minimal-ir/src/main.sl`](../../examples/minimal-ir/src/main.sl) | The smallest useful pipeline: context, module, `i32` function, entry block, `ret 42`, verification, and IR printing. | `minimal-ir: answer returns i32 42` |
| `kaleidoscope` | [`examples/kaleidoscope/src/main.sl`](../../examples/kaleidoscope/src/main.sl) | A small expression compiler with lexer, parser, arena AST, recursive IR generation, O2 optimization through the New Pass Manager, target-machine setup, and native object emission. | `kaleidoscope: emitted native object to /tmp/sllvm-example-kaleidoscope.o` |
| `debug-info` | [`examples/debug-info/src/main.sl`](../../examples/debug-info/src/main.sl) | `DIBuilder` compile unit, subprogram, parameter debug metadata, debug location attachment, and IR printing of debug records. | `debug-info: attached DWARF compile unit and subprogram` |
| `target-layout` | [`examples/target-layout/src/main.sl`](../../examples/target-layout/src/main.sl) | Target initialization, registry enumeration, host target/triple/CPU/features queries, `TargetData` layout queries, and `ByteOrder`/intptr types. | `target-layout: default intptr type is i64` |
| `pass-pipeline` | [`examples/pass-pipeline/src/main.sl`](../../examples/pass-pipeline/src/main.sl) | Building a module, capturing IR before optimization, running O2 through a `TargetMachine` with `PassBuilderOptions`, and printing verified IR afterward. | `pass-pipeline: O2 kept a valid fold_me function` |
| `error-handling` | [`examples/error-handling/src/main.sl`](../../examples/error-handling/src/main.sl) | Typed failure recovery: `NulInString`, `WrongOwner`, `VerifyFailed`, a stale global (`InvalidArgument`), and `EmitFailed`, with repairs and final verification. | `error-handling: recovered module still verifies` |
| `jit-repl` | [`examples/jit-repl/src/main.sl`](../../examples/jit-repl/src/main.sl) | REPL-style evaluation of integer expressions: parses `+`, `-`, `*`, and parentheses, generates one LLVM function per expression in a single owned `Jit`, looks up the symbol, and executes it through the typed `call_i32` helper. | `jit-repl: executed 3 expression(s) with LLJIT` |

## `minimal-ir`

Creates a module named `answer` with a function `answer` returning `i32 42`,
verifies it, and prints the IR. It is the reference starting point for a new
sllvm program. See [cookbook.md](cookbook.md#build-and-verify-a-module) for the
recipe that points at this file.

## `kaleidoscope`

Implements a Kaleidoscope-style expression language: character lexer, recursive
descent parser, arena AST, LLVM IR generation for numeric and binary
expressions, an O2 pass pipeline, and native object emission to
`/tmp/sllvm-example-kaleidoscope.o`. It uses `while true` loops with a trailing
`Result::Err` return where Seal requires an explicit result. See
[cookbook.md](cookbook.md#compile-an-expression-to-an-object-file).

## `debug-info`

Builds debug metadata for a compile unit and subprogram with parameters,
attaches a debug location, and verifies and prints the module. It uses the
`debug` module handles from `DIBuilder`; see [debug.md](debug.md) for the full
debug guide.

## `target-layout`

Initializes targets, enumerates the registry, queries the host target, triple,
CPU, and CPU features, constructs a `TargetData` from a layout string, and
queries size, alignment, pointer size, byte order, and intptr type. See
[targets.md](targets.md) and [target_machine.md](target_machine.md).

## `pass-pipeline`

Builds a function that folds under optimization, shows the pre-optimization IR,
creates a `TargetMachine` from `TargetMachineOptions`, runs `PassPipelinePreset::O2`
with `run_passes`, prints the optimized IR, and verifies the module after
passes invalidated old handles. See [passes.md](passes.md).

## `error-handling`

Exercises the error contract end to end: triggers a NUL string error, a
wrong-owner operand, a verification failure, a stale global after deletion, and
an emission failure, fixes each condition, and verifies the final module. It
uses `&Error` helpers so inspecting an error does not move it. See
[errors.md](errors.md) for the kind table and recovery rules.

## `jit-repl`

Parses each argument as an integer expression with `+`, `-`, `*`, unary-free
integer literals, and parentheses, builds a fresh LLVM function per expression,
adds it to one owned `Jit` engine, looks up the generated symbol, and calls it
with `call_i32`. Without arguments it evaluates three default expressions
(`20 + 22`, `6 * 7`, `(10 - 4) * 7`) and prints one result per line followed by
`jit-repl: executed 3 expression(s) with LLJIT`. Invalid expressions fail with
a typed error and exit status 1. See [jit.md](jit.md) for the JIT guide and
[cookbook.md](cookbook.md#evaluate-expressions-with-lljit) for the recipe.

## Running the acceptance suite

The acceptance suite executes each package as a subprocess and checks both the
exit status and the marker in captured stdout:

```console
$ seal test --release --offline --color=never -j 1 examples_acceptance
```

It is also part of the full `seal test --release --offline --color=never -j 1`
suite and of `seal task ci`. The `kaleidoscope` example writes its object file
to `/tmp/sllvm-example-kaleidoscope.o`; it does not modify the repository.
