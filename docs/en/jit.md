# JIT execution

The `sllvm::jit` module provides a safe, owned LLJIT execution layer. It is
optional for AOT compilers: a program can build IR, optimize it, emit an object
or assembly, or hand the same verified IR to `Jit` and call the result in
process. The public API never exposes raw pointers or opaque C handles and
never requires `unsafe`.

`Jit` owns one LLJIT instance, every module and LLVM context transferred into
it, and all JIT-generated code. `JitSymbol` borrows its engine, so the compiler
prevents a remembered symbol from outliving the engine or being used while the
engine is borrowed mutably for another module add.

## Engine lifecycle

```seal
use sllvm::Jit;

func create() -> Result<Jit, Error> {
  Jit::new_host()
}
```

- `Jit::new_host()` checks the LLVM version, initializes all target backends,
  and detects the host target.
- `Jit::new(machine)` consumes an owned `TargetMachine` and builds the LLJIT
  target machine from it. The machine is consumed on every outcome because
  LLVM's JIT target-machine builder takes ownership of it.
- `Jit::triple()` and `Jit::data_layout()` return owned copies of the engine
  target and layout strings.
- `Jit::global_prefix()` returns the symbol prefix byte (`0u8` on ELF targets,
  `b'_'` on Mach-O targets).
- `Jit::mangled_name(name)` returns the engine-mangled and interned form of a
  symbol name. An empty name returns `InvalidArgument` with
  `symbol name must not be empty`; an interior zero byte returns `NulInString`.
- `Jit::enable_debug_support()` installs LLVM GDB JIT debug support for
  subsequently added code. Failures return `JitFailed` with LLVM's copied
  diagnostic.
- Dropping `Jit` disposes the LLJIT instance once, which releases every JIT'd
  code allocation, every added module, and every private context. A disposal
  error diagnostic is consumed and released so drop cannot leak.

## Adding code

Every add operation validates and prepares its input in a private context owned
by the engine. The prepared module is configured with the engine's target
triple and data layout and verified with LLVM before it is transferred. The
caller's contexts and diagnostics are not touched.

### Text IR: `add_ir`

```seal
let mut jit = Jit::new_host()?;
jit.add_ir("define i32 @main() {\nentry:\n  ret i32 42\n}\n")?;
```

An interior zero byte in the text returns `NulInString` before parsing. Invalid
syntax returns `InvalidArgument` with the copied parser diagnostic. Valid
syntax rejected by the verifier returns `VerifyFailed` with LLVM's verification
message. Adding an empty string adds a valid empty module.

### Bitcode: `add_bitcode`

`add_bitcode(bytes)` takes a borrowed byte slice. An empty slice returns
`InvalidArgument` with `bitcode buffer must not be empty`; malformed bitcode
returns `InvalidArgument` with the copied reader diagnostic. Valid bitcode is
verified and configured for the engine target before transfer.

### Source module: `add_module`

`add_module(module)` consumes a `Module<'ctx>` by value. It verifies the source
module first, copies its IR into the engine, and leaves the caller's `Context`
valid and independent. A module that is already invalid returns `VerifyFailed`
before any copy. The caller cannot use the consumed module after the call, and
the context can immediately create new modules or types.

```seal
use sllvm::Builder;
use sllvm::Context;
use sllvm::Error;
use sllvm::Jit;
use sllvm::Module;
use sllvm::Type;

func run() -> Result<i32, Error> {
  let context = Context::new()?;
  let module = Module::new(&context, "jit-demo")?;
  let i32_type = context.int32_type()?;
  let params: [Type; 0] = [];
  let function_type = context.function_type(i32_type, &params[..], false)?;
  let function = module.add_function("main", function_type)?;
  let entry = function.append_basic_block("entry")?;
  let mut builder = Builder::new(&module)?;
  builder.position_at_end(entry)?;
  let answer = builder.int_constant(i32_type, 42)?;
  let _ = builder.build_ret(answer)?;
  drop(builder);
  module.verify()?;

  let mut jit = Jit::new_host()?;
  jit.add_module(module)?;
  let symbol = jit.lookup("main")?;
  symbol.call_i32()
}
```

### Native objects: `add_object`

`add_object(buffer)` consumes a `MemoryBuffer` containing a native object file
and transfers buffer ownership to LLJIT on every outcome after the call. JIT'd
IR can call functions defined in the object through LLVM's object-linking
layer. An object format error returns `JitFailed` with LLVM's copied diagnostic;
a duplicate definition returns `JitDuplicateSymbol` when LLVM reports it.

Object formats do not carry a typed function signature. Looking up a symbol
defined only by an object returns `JitSignature::Unsupported`, and the typed
call helpers reject it before any call. Define the directly invoked entry in
IR, bitcode, or a source module to call it through typed helpers.

### Duplicate symbols

A definition whose name is already known to this engine is rejected before the
LLVM add call with `ErrorKind::JitDuplicateSymbol` and the stable message
`symbol '<name>' is already defined in this JIT`. The engine's recorded symbols
and previously added code remain unchanged. Definitions not tracked by the
engine, such as symbols from an object file, are classified from LLVM's
diagnostic when LLVM reports a duplicate.

## Symbol lookup

```seal
let symbol = jit.lookup("main")?;
assert(symbol.name() == "main");
let value = symbol.call_i32()?;
```

`Jit::lookup(name)` resolves the symbol in the main JITDylib and returns a
borrowed `JitSymbol`. An empty name returns `InvalidArgument` with
`symbol name must not be empty`; an interior zero byte returns `NulInString`;
an unresolved symbol returns `JitLookupFailed` with LLVM's copied diagnostic.
A null resolved address is also rejected with `JitLookupFailed`.

`JitSymbol` exposes:

- `name() -> *str`: the lookup name.
- `signature() -> JitSignature`: the signature recorded from the defining
  function, or `Unsupported`.
- `jit() -> *'j Jit`: the owning engine.
- Typed `call_*` methods listed below.

`JitSymbol<'j>` borrows the engine with lifetime `'j`. The borrow ends at the
symbol's last use, so call `drop(symbol)` or finish using it before calling
`add_ir`, `add_bitcode`, `add_module`, `add_object`, or another mutable engine
operation.

## Typed calls and the C ABI contract

When a module is added, the engine records every defined, named function's LLVM
signature. Only functions with the default C calling convention and one of the
following scalar shapes are callable through typed helpers:

| `JitSignature` | C signature | Helper |
|----------------|-------------|--------|
| `Void` | `void ()` | `call_void() -> Result<(), Error>` |
| `I32` | `int32_t ()` | `call_i32() -> Result<i32, Error>` |
| `I32FromI32` | `int32_t (int32_t)` | `call_i32_with(value) -> Result<i32, Error>` |
| `I32FromI32I32` | `int32_t (int32_t, int32_t)` | `call_i32_with_two(left, right) -> Result<i32, Error>` |
| `I64` | `int64_t ()` | `call_i64() -> Result<i64, Error>` |
| `I64FromI64` | `int64_t (int64_t)` | `call_i64_with(value) -> Result<i64, Error>` |
| `I64FromI64I64` | `int64_t (int64_t, int64_t)` | `call_i64_with_two(left, right) -> Result<i64, Error>` |
| `F64` | `double ()` | `call_f64() -> Result<f64, Error>` |
| `F64FromF64` | `double (double)` | `call_f64_with(value) -> Result<f64, Error>` |
| `F64FromF64F64` | `double (double, double)` | `call_f64_with_two(left, right) -> Result<f64, Error>` |
| `Unsupported` | any other shape | rejected by every helper |

`JitSignature` has stable `name()` and `display_name()` values, equality, and
`is_supported()`. Before a helper casts an executable address to a C function
pointer, it compares the recorded signature with the required signature. A
mismatch returns `InvalidArgument` with the recorded and required signatures,
for example:

```text
symbol 'add_i32' has JIT signature i32 (i32, i32), but call_i32 requires i32 ()
```

An unsupported signature returns:

```text
symbol 'many' has an unsupported JIT signature; call_i32 requires i32 ()
```

The address is never cast or called on a mismatch. A `void` result discards
the empty return value; integer and floating-point helpers return the exact C
scalar value. Variadic functions and non-default calling conventions are
recorded as `Unsupported`, but can still be called by other JIT'd code that
follows their actual ABI.

Direct calls assume the JIT'd function follows the C ABI for its scalar
signature and does not unwind through the Rust/Seal caller. Use the typed
helpers only for code generated from trusted IR. The public API does not expose
addresses or raw function pointers.

## Error kinds

| Kind | Meaning |
|------|---------|
| `JitFailed` | Engine creation, thread-safe module transfer, object linking, debug support, or another LLVM JIT operation failed. |
| `JitLookupFailed` | A symbol could not be resolved or resolved to a null executable address. |
| `JitDuplicateSymbol` | A module or object defined a symbol already defined in the engine. |

Validation errors keep their usual kinds: `NulInString`, `InvalidArgument`,
`VerifyFailed`, and `AllocationFailed`. Every LLVM error reference is consumed
and converted into a Seal-owned message; invalid UTF-8 produces `InvalidUtf8`.

## Lifecycle and memory rules

- The engine owns added modules, private contexts, and JIT'd code. A dropped
  symbol does not free code while the engine is alive.
- Dropping an engine with modules that were never materialized still disposes
  every pending module and context exactly once. Stress lifecycle tests run
  under Valgrind with zero errors and zero definite or indirect leaks.
- `add_module` consumes the source module; its context stays valid and never
  becomes owned by LLJIT.
- `add_object` consumes the buffer; neither caller nor engine disposes it
  twice.
- The engine is single-thread-confined like the rest of sllvm. Use one thread
  at a time and never call JIT'd code after its engine is dropped; the symbol
  lifetime makes the latter a compile-time error.

## REPL-style example

[`examples/jit-repl`](../../examples/jit-repl/src/main.sl) parses integer
expressions with `+`, `-`, `*`, and parentheses, builds one verified function
per expression, adds it to a single long-lived `Jit`, looks up the generated
entry, and calls it through `call_i32()`. With no arguments it prints a
scripted transcript; pass expressions after `--` to evaluate them directly:

```console
$ seal run -p jit-repl --release --offline --color=never
jit-repl> 20 + 22
jit-repl: result = 42
jit-repl> 6 * 7
jit-repl: result = 42
jit-repl> (10 - 4) * 7
jit-repl: result = 42
jit-repl: executed 3 expression(s) with LLJIT

$ seal run -p jit-repl --release --offline --color=never -- "7 * 6" "100 - 58"
jit-repl> 7 * 6
jit-repl: result = 42
jit-repl> 100 - 58
jit-repl: result = 42
jit-repl: executed 2 expression(s) with LLJIT
```

The integration suite [`tests/jit.sl`](../../tests/jit.sl) covers Seal-built
module handoff, every typed signature, signature mismatches, duplicate and
unresolved symbols, invalid IR and bitcode, object linking from IR, debug
support, and repeated lifecycle creation and cleanup.
