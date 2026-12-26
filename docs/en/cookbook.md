# Cookbook

The recipes below are implemented as tested packages under `examples/`.
`tests/examples_acceptance.sl` compiles and runs each package in release mode
from the repository root and checks its exit status and output marker. The
recipes link to the tested source instead of duplicating code that could drift
from the API.

Run an example with:

```console
$ seal run -p <package> --release --offline --color=never
```

Or run every example with:

```console
$ seal task examples
```

## Build and verify a module

Reference: [`examples/minimal-ir/src/main.sl`](../../examples/minimal-ir/src/main.sl)

Steps shown by the tested example:

1. Create a `Context` and a `Module` owned by that context.
2. Get the `i32` type from the context and build a function type with no
   parameters.
3. Add the function and append an `entry` basic block.
4. Create a `Builder`, position it at the end of `entry`, and build an integer
   constant and `ret`.
5. Call `module.verify()` and print the module IR with `module.print_to_string()`.
6. Check the returned IR contains the expected function and return constant.

The example prints `minimal-ir: answer returns i32 42`. Use this recipe as the
starting skeleton for IR producers; the error-handling recipe shows how to
inspect failures from each step.

## Compile an expression to an object file

Reference: [`examples/kaleidoscope/src/main.sl`](../../examples/kaleidoscope/src/main.sl)

The tested Kaleidoscope-style compiler demonstrates a complete small pipeline:

1. Lex characters into tokens and parse expressions into an arena AST.
2. Emit LLVM IR recursively: numeric literals become `double` constants and
   binary expressions build floating-point arithmetic in the current block.
3. Configure a `TargetMachine` with `TargetMachineOptions`, register the module
   triple and data layout, and run `PassPipelinePreset::O2` through
   `run_passes`.
4. After the pass run, reacquire handles by name instead of reusing stale
   pre-pass handles.
5. Call `module.verify()` and emit a native object to
   `/tmp/sllvm-example-kaleidoscope.o` with `CodeGenFileType::ObjectFile`.

The example prints the optimized IR and
`kaleidoscope: emitted native object to /tmp/sllvm-example-kaleidoscope.o`.
Use `while true` loops with a trailing `Result::Err` return in Seal where a
typed result is required; Seal has no `loop` keyword.

## Attach debug information

Reference: [`examples/debug-info/src/main.sl`](../../examples/debug-info/src/main.sl)

The tested debug example shows the shortest path to a verified module with DWARF
metadata:

1. Create a `DIBuilder` from the module.
2. Build a `DIFile` and a `DICompileUnit` with language, file, producer, and
   optimization flags.
3. Build a subroutine type and a `DISubprogram` for the function, then attach
   it.
4. Create debug locations and attach them to builder-created instructions.
5. Finalize the builder and call `module.verify()`; print the IR and check for
   `!DICompileUnit` and `!DISubprogram`.

The example prints
`debug-info: attached DWARF compile unit and subprogram`. See
[debug.md](debug.md) for all debug type and scope handles.

## Inspect targets and data layout

Reference: [`examples/target-layout/src/main.sl`](../../examples/target-layout/src/main.sl)

The tested target example covers the target discovery surface:

1. Call `initialize_targets()` and `initialize_native_targets()`.
2. Enumerate targets with `Target::target_count()` / `Target::target_at()`, and
   query the host target, triple, CPU, and CPU features.
3. Create a `TargetData` from a layout string and query size, ABI alignment,
   pointer size, byte order, and the default intptr type from a `Context`.
4. Print the normalized triple, layout properties, and intptr spelling.

The example prints `target-layout: default intptr type is i64` on the current
64-bit host. Use `targets::normalize_triple()` when consuming user-provided
triples.

## Optimize with a pass pipeline

Reference: [`examples/pass-pipeline/src/main.sl`](../../examples/pass-pipeline/src/main.sl)

The tested pass example shows:

1. Build and verify a module containing a foldable function.
2. Capture `module.print_to_string()` before optimization.
3. Create a `TargetMachine`, configure the module for it, and run a validated
   pipeline with `PassBuilderOptions` and `PassPipelinePreset::O2`.
4. After the pass run invalidates pre-run handles, verifies the module and
   reacquires values by name to print the optimized IR.
5. Check that the optimized IR remains valid and retains the `fold_me`
   function.

The example prints the before/after IR and
`pass-pipeline: O2 kept a valid fold_me function`. For size presets, `Os` and
`Oz` use the LLVM 23 `optsize`/`minsize` attributes handled by `run_passes`.

## Handle errors and recover

Reference: [`examples/error-handling/src/main.sl`](../../examples/error-handling/src/main.sl)

The tested error example demonstrates the recovery contract:

1. Trigger `NulInString` with an embedded zero byte, check the kind and
   message offset, and retry with a valid name.
2. Trigger `WrongOwner` by using an operand from another module, replace it
   with an operand from the target module, and rebuild the instruction.
3. Trigger `VerifyFailed` by omitting a terminator, add a `ret`, and verify
   again.
4. Delete a global and observe `InvalidArgument` with
   `global value is no longer valid`; reacquire a live global instead.
5. Trigger `EmitFailed` with an incompatible target/emission setup, correct the
   setup, emit again, and verify the recovered module.

The example prints `error-handling: recovered module still verifies`. Use
`&Error` helper functions when inspecting an error and passing it on, because
`Error` is not `Copy`. See [errors.md](errors.md) for every `ErrorKind` and the
stability of messages.

## Evaluate expressions with LLJIT

Reference: [`examples/jit-repl/src/main.sl`](../../examples/jit-repl/src/main.sl)

Use `Jit` when the module or expression must run in the current process
instead of being emitted to disk:

1. Build and verify the function in a normal `Context` and `Module`, or prepare
text IR or bitcode.
2. Create `let mut jit = Jit::new_host()?;` (or `Jit::new(machine)` to consume a
   configured `TargetMachine`) and call `jit.add_module(module)?`,
   `jit.add_ir(&text)?`, `jit.add_bitcode(bytes)?`, or `jit.add_object(buffer)?`.
   Duplicate definitions fail with `JitDuplicateSymbol` before an object or
   module is added.
3. Resolve the entry point with `let symbol = jit.lookup("main")?;`, then call
   the matching typed helper such as `symbol.call_i32()?` or
   `symbol.call_i64_with_two(a, b)?`. A signature mismatch returns
   `InvalidArgument` before any function call.
4. Keep symbol borrows shorter than mutable engine operations; call
   `drop(symbol)` before adding more code. Dropping `Jit` frees all JIT'd code
   and pending modules.

The REPL example compiles one expression per module, keeps all modules in one
engine, and prints each result:

```console
$ seal run -p jit-repl --release --offline --color=never -- "7 * 6" "100 - 58"
42
42
jit-repl: executed 2 expression(s) with LLJIT
```

See [jit.md](jit.md) for every supported `JitSignature`, object-linking rules,
debug support, and error messages.

## Recipe selection guide

| Goal | Start from | Main modules |
|------|------------|--------------|
| First module and verified IR | `minimal-ir` | `context`, `modules`, `types`, `builder` |
| End-to-end expression compiler | `kaleidoscope` | `builder`, `passes`, `target_machine`, `io` |
| DWARF debug metadata | `debug-info` | `debug`, `modules` |
| Target and layout queries | `target-layout` | `targets`, `context`, `types` |
| Optimization and post-pass invalidation | `pass-pipeline` | `passes`, `target_machine`, `modules` |
| Validation and recovery | `error-handling` | `error`, `globals`, `builder`, `target_machine` |
| In-process JIT execution and REPL | `jit-repl` | `jit`, `builder`, `modules`, `types` |
| Parsing, cloning, linking modules | Existing guides | [modules.md](modules.md) |
| Attributes and metadata | Existing guides | [attributes.md](attributes.md), [metadata.md](metadata.md) |
