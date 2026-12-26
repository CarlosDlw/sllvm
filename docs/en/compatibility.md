# Compatibility and versioning

## LLVM baseline

sllvm targets the LLVM 23.1 C API. The default package feature is `llvm_23_1`,
which selects the LLVM 23.1 declarations. At runtime:

- `llvm_version()` reports the loaded `libLLVM` version.
- `is_supported_version()` and `require_supported_version()` compare the loaded
  version with the baseline constants `SUPPORTED_LLVM_MAJOR` (23) and
  `SUPPORTED_LLVM_MINOR` (1).
- `initialize_native_targets()` and `targets::initialize_native()` validate
  that the host backend is present before target-machine work starts.

The library links against the host shared `libLLVM` and reads `llvm-c` headers
at build/audit time; it does not bundle LLVM or generate native code itself.

## Toolchain and platform

- Seal 0.1 (`seal` and `sealc`) with the 2026 edition, as declared by the
  package manifest.
- LLVM 23.1 C API headers and shared `libLLVM` installed on the host.
- POSIX file and atomic-rename semantics for `write_file_atomic` and atomic
  target output.
- The public API is single-thread-confined and has no mutable global state.
- The FFI audit task needs Python 3, `clang`, `nm`, and `llvm-config` (or
  discoverable `llvm-c` headers and `libLLVM`).
- The example acceptance tests invoke `seal run` and therefore need `seal` on
  `PATH`.

## Supported behavior

The supported surface is the public API snapshot in
[`api/sllvm-api.json`](../api/sllvm-api.json). It includes the root facade and
the public modules `sllvm`, `sllvm::error`, `sllvm::support`, `sllvm::targets`,
`sllvm::target_machine`, `sllvm::passes`, `sllvm::context`, `sllvm::types`,
`sllvm::modules`, `sllvm::functions`, `sllvm::blocks`, `sllvm::values`,
`sllvm::builder`, `sllvm::metadata`, `sllvm::debug`, `sllvm::enums`,
`sllvm::globals`, `sllvm::attributes`, and `sllvm::io`.

The snapshot is generated with:

```console
$ seal api --project . --json > /tmp/sllvm-api.json
$ diff -u api/sllvm-api.json /tmp/sllvm-api.json
```

The snapshot contains no raw pointers, `unsafe`, or public declarations from
the private FFI layer; the `ffi` module entry is marked unexposed and has no
items. Behavior covered by the snapshot includes:

- owned/borrowed lifetime rules and epoch invalidation of stale handles;
- typed `Result` errors with stable `ErrorKind` values and LLVM diagnostic
  messages copied when available;
- all target, data-layout, target-machine, object/assembly emission, and New
  Pass Manager operations;
- metadata, debug information, globals, attributes, constants, inline
  assembly, block addresses, module input/output, cloning, and linking;
- LLVM 23 behavior for `PassPipelinePreset::Os` and `Oz` (`optsize`/`minsize`
  attributes), module configuration rollback, and post-pass/post-emission
  handle invalidation.

## Compatibility policy

- Public API additions are backward compatible within a minor release.
- Existing public signatures and observable error kinds are not changed without
  a documented compatibility break and a new API snapshot.
- Behavior that depends on LLVM internals is documented at the public boundary:
  unsupported LLVM versions fail through `require_supported_version()` or the
  typed compatibility error of target-machine operations.
- JIT execution is not part of this release. `Target::has_jit()` reports
  backend capability, but no JIT API is exposed yet.

## CI tasks

The manifest defines reproducible tasks:

```console
$ seal task ci          # check, build, tests, docs, API output, FFI audit
$ seal task examples    # run every standalone example package
$ seal task ffi_audit   # audit private FFI prototypes and symbols
```

Task steps run in the Seal task sandbox with an empty environment plus the
declared values, so the manifest explicitly sets `PATH` to
`/usr/local/bin:/usr/bin:/bin` for every step. If Seal is installed in another
directory, add that directory to the task step `PATH` values.

The `ci` task runs, in order: `seal check --release --offline --color=never`,
`seal build --release --offline --color=never`,
`seal test --release --offline --color=never -j 1`,
`seal doc --project . --format json`, `seal api --project . --json`, and
`python3 tools/ffi_audit.py`. A CI pipeline should also run `seal verify-repro`
and compare generated artifacts from repeated runs. The focused hardening and
example acceptance targets are available with:

```console
$ seal test --release --offline --color=never -j 1 hardening
$ seal test --release --offline --color=never -j 1 examples_acceptance
```

Valgrind Memcheck is part of the release verification, not of the `ci` task.
The tested binaries are `seal/target/release/hardening` and
`seal/target/release/examples_acceptance`; run each test with
`--run <test-name>` under `valgrind --leak-check=full` as recorded in
[safety.md](safety.md).

## Breaking-change checklist

Before changing a public signature, type, enum variant, or error message:

1. Update the implementation, tests, and both documentation directories.
2. Regenerate and review `api/sllvm-api.json`.
3. Confirm the FFI audit still reports zero failures.
4. Run the release gate, focused Valgrind checks, example acceptance tests, and
   `seal verify-repro`.
