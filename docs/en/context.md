# Context

`Context` owns one LLVM context. Every LLVM object that belongs to that
context is tied to it; the context is single-thread confined and is disposed
exactly once when the value is dropped.

The public API is pure Seal. It exposes no raw pointers, C handles, or
`unsafe` blocks, and every fallible operation returns `Result<T, Error>`.

## Creating a context

`Context::new()` creates a context with the default options:

```seal
let context = Context::new()?;
```

`Context::with_options(options)` applies `ContextOptions` at creation time:

```seal
let options = ContextOptions {
  discard_value_names: true,
  capture_diagnostics: true,
};
let context = Context::with_options(options)?;
```

`ContextOptions::new()` returns the defaults: `discard_value_names = false`
and `capture_diagnostics = false`. The struct is `Copy`, `Clone`, `PartialEq`,
and `Eq`, and both fields are public.

Context creation returns `ErrorKind::AllocationFailed` when the context or its
diagnostic buffer cannot be allocated. If context creation fails after the
buffer was allocated, the buffer is released before the error is returned.

## Discarding value names

`set_discard_value_names(discard)` changes whether the context discards value
names. `should_discard_value_names()` reports the current setting. Discarding
names saves memory and time; only global value names stay available in printed
IR.

The setting belongs to one context: changing one context never changes another
context.

```seal
context.set_discard_value_names(true);
assert(context.should_discard_value_names());
```

## Capturing diagnostics

Diagnostic capture is opt-in. Without capture, LLVM uses its default diagnostic
handler. Enable it with `enable_diagnostics()` or with the
`capture_diagnostics` option. `disable_diagnostics()` removes the callback and
restores LLVM's default handler; buffered diagnostics stay available until they
are taken or cleared. Enabling or disabling more than once is a no-op.

- `diagnostics_enabled()` reports whether capture is active.
- `diagnostic_count()` returns the number of buffered diagnostics.
- `take_diagnostics()` drains the buffer and returns the values in capture
  order. It returns `ErrorKind::AllocationFailed` if the result vector cannot
  be allocated, keeping the buffer intact in that case.
- `clear_diagnostics()` drops every buffered diagnostic.
- `discarded_diagnostic_count()` returns the number of diagnostics that could
  not be buffered because a copy or vector allocation failed since the context
  was created.

```seal
context.enable_diagnostics();
let diagnostics = context.take_diagnostics()?;
```

Each `Diagnostic` owns its message. `severity()` returns a
`DiagnosticSeverity` (`Error`, `Warning`, `Remark`, `Note`, or `Unknown(u32)`),
and `message()` returns a borrowed `*str`. `Diagnostic` and
`DiagnosticSeverity` implement `Format<Human>` and `Format<Developer>`:

```text
warning: unused value
```

An LLVM diagnostic message is copied into a Seal `String` and released with
`LLVMDisposeMessage` on every path. If the message is not valid UTF-8, the
buffered diagnostic records the explicit conversion error
`invalid UTF-8 at byte N` instead of storing corrupted text. The callback never
panics across the C boundary: allocation failures increment the discarded
counter and leave the context usable.

## Synchronization scopes

`context.sync_scope_id(name)` maps a synchronization scope name to its
context-local numeric id and returns `Result<u32, Error>`. The empty name
selects the system scope (id 1), `singlethread` selects the single-thread
scope (id 0), and a target-specific name such as `agent` registers and returns
a context-local id above 1. Pass the returned id to `LoadOptions::sync_scope`,
`StoreOptions::sync_scope`, `AtomicCmpXchgOptions::sync_scope`,
`Builder::build_fence`, or `Builder::build_atomic_rmw`. An interior zero byte
returns `ErrorKind::NulInString` before LLVM is called.

## Lifecycle and safety

`Context` owns the LLVM entity and implements `Drop`. Dropping it removes the
diagnostic callback first, disposes the LLVM context once, and then releases
the buffered diagnostics. No callback can run after the buffer is released.

The context is confined to one thread. sllvm keeps no mutable global state.
Future context-scoped wrappers will borrow the context so the region system
prevents using a type, value, or module after its context is dropped.
