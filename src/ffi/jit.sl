//! Internal LLJIT/Orc wrappers and owned JIT module preparation.
//!
//! The JIT never borrows the caller's LLVM context or module. IR and bitcode
//! are parsed into a fresh context owned by the JIT, configured for the JIT
//! target, verified, and transferred to a thread-safe module before the LLJIT
//! call. Every LLVM error reference is consumed, and every owned LLVM object is
//! released exactly once on success and on every failure path.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;

extern "c" {
  // llvm-c/LLJIT.h
  func LLVMOrcCreateLLJITBuilder() -> LLVMOrcLLJITBuilderRef;
  func LLVMOrcLLJITBuilderSetJITTargetMachineBuilder(
    builder: LLVMOrcLLJITBuilderRef,
    target_machine_builder: LLVMOrcJITTargetMachineBuilderRef,
  );
  func LLVMOrcCreateLLJIT(
    result: *raw mut LLVMOrcLLJITRef,
    builder: LLVMOrcLLJITBuilderRef,
  ) -> LLVMErrorRef;
  func LLVMOrcDisposeLLJIT(jit: LLVMOrcLLJITRef) -> LLVMErrorRef;
  func LLVMOrcLLJITGetMainJITDylib(
    jit: LLVMOrcLLJITRef,
  ) -> LLVMOrcJITDylibRef;
  func LLVMOrcLLJITGetTripleString(jit: LLVMOrcLLJITRef) -> *raw c_char;
  func LLVMOrcLLJITGetDataLayoutStr(jit: LLVMOrcLLJITRef) -> *raw c_char;
  func LLVMOrcLLJITGetGlobalPrefix(jit: LLVMOrcLLJITRef) -> c_char;
  func LLVMOrcLLJITMangleAndIntern(
    jit: LLVMOrcLLJITRef,
    unmangled_name: *raw c_char,
  ) -> LLVMOrcSymbolStringPoolEntryRef;
  func LLVMOrcLLJITAddObjectFile(
    jit: LLVMOrcLLJITRef,
    jit_dylib: LLVMOrcJITDylibRef,
    object_buffer: LLVMMemoryBufferRef,
  ) -> LLVMErrorRef;
  func LLVMOrcLLJITAddLLVMIRModule(
    jit: LLVMOrcLLJITRef,
    jit_dylib: LLVMOrcJITDylibRef,
    module: LLVMOrcThreadSafeModuleRef,
  ) -> LLVMErrorRef;
  func LLVMOrcLLJITLookup(
    jit: LLVMOrcLLJITRef,
    result: *raw mut LLVMOrcExecutorAddress,
    name: *raw c_char,
  ) -> LLVMErrorRef;

  // llvm-c/LLJITUtils.h
  func LLVMOrcLLJITEnableDebugSupport(jit: LLVMOrcLLJITRef) -> LLVMErrorRef;

  // llvm-c/Orc.h
  func LLVMOrcCreateNewThreadSafeContextFromLLVMContext(
    context: LLVMContextRef,
  ) -> LLVMOrcThreadSafeContextRef;
  func LLVMOrcDisposeThreadSafeContext(
    context: LLVMOrcThreadSafeContextRef,
  );
  func LLVMOrcCreateNewThreadSafeModule(
    module: LLVMModuleRef,
    context: LLVMOrcThreadSafeContextRef,
  ) -> LLVMOrcThreadSafeModuleRef;
  func LLVMOrcJITTargetMachineBuilderDetectHost(
    result: *raw mut LLVMOrcJITTargetMachineBuilderRef,
  ) -> LLVMErrorRef;
  func LLVMOrcJITTargetMachineBuilderCreateFromTargetMachine(
    target_machine: LLVMTargetMachineRef,
  ) -> LLVMOrcJITTargetMachineBuilderRef;
  func LLVMOrcDisposeJITTargetMachineBuilder(
    builder: LLVMOrcJITTargetMachineBuilderRef,
  );
  func LLVMOrcSymbolStringPoolEntryStr(
    entry: LLVMOrcSymbolStringPoolEntryRef,
  ) -> *raw c_char;
  func LLVMOrcReleaseSymbolStringPoolEntry(
    entry: LLVMOrcSymbolStringPoolEntryRef,
  );
}

/// Owns the private LLVM context and module prepared for JIT transfer.
///
/// The module is disposed before its context. A successful transfer clears
/// both handles so the drop never releases memory owned by the JIT.
internal struct RawJitModule {
  context: LLVMContextRef,
  module: LLVMModuleRef,
}

impl RawJitModule {
  /// Returns the private LLVM module handle for definition inspection.
  internal func raw_handle(self: *RawJitModule) -> LLVMModuleRef {
    (*self).module
  }

  /// Transfers ownership of the context and module to a thread-safe module.
  ///
  /// The wrapper is cleared before LLVM takes ownership, so every outcome
  /// leaves this value empty. The temporary thread-safe context reference is
  /// released after the thread-safe module retains the shared state.
  internal func into_thread_safe_module(
    self: *mut RawJitModule,
  ) -> Result<LLVMOrcThreadSafeModuleRef, Error> {
    if (*self).context.is_null() || (*self).module.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "JIT module has already been transferred",
      ));
    }
    let context = (*self).context;
    let module = (*self).module;
    (*self).context = 0usize as LLVMContextRef;
    (*self).module = 0usize as LLVMModuleRef;
    // LLVM takes ownership of the context even if it cannot allocate the
    // thread-safe wrapper; the context must not be disposed here.
    let thread_context = unsafe {
      LLVMOrcCreateNewThreadSafeContextFromLLVMContext(context)
    };
    if thread_context.is_null() {
      raw_dispose_module(module);
      return Result::Err(Error::with_message(
        ErrorKind::JitFailed,
        "failed to create a thread-safe JIT context",
      ));
    }
    // The thread-safe module takes ownership of the module and shares the
    // underlying context.
    let thread_module = unsafe {
      LLVMOrcCreateNewThreadSafeModule(module, thread_context)
    };
    unsafe { LLVMOrcDisposeThreadSafeContext(thread_context); }
    if thread_module.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::JitFailed,
        "failed to create a thread-safe JIT module",
      ));
    }
    Result::Ok(thread_module)
  }
}

impl Drop for RawJitModule {
  func drop(self: *mut RawJitModule) {
    if !(*self).module.is_null() {
      raw_dispose_module((*self).module);
      (*self).module = 0usize as LLVMModuleRef;
    }
    if !(*self).context.is_null() {
      // The module has already been disposed, so the context has no children.
      unsafe { LLVMContextDispose((*self).context); }
      (*self).context = 0usize as LLVMContextRef;
    }
  }
}

/// Creates an LLJIT instance configured for the host target.
internal func raw_jit_create_host() -> Result<LLVMOrcLLJITRef, Error> {
  let mut target_builder = 0usize as LLVMOrcJITTargetMachineBuilderRef;
  // The out-parameter receives a newly owned builder on success; the error
  // reference is consumed by `error_from_jit_ref` on failure.
  let error = unsafe {
    LLVMOrcJITTargetMachineBuilderDetectHost(
      &mut target_builder as *raw mut LLVMOrcJITTargetMachineBuilderRef,
    )
  };
  if !error.is_null() {
    return Result::Err(error_from_jit_ref(error, ErrorKind::JitFailed));
  }
  if target_builder.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "failed to detect the host target for the JIT",
    ));
  }
  create_lljit_from_target_builder(target_builder)
}

/// Creates an LLJIT instance taking ownership of `target_machine`.
///
/// LLVM destroys the target machine before returning. A null handle returns
/// `ErrorKind::NullHandle` without calling LLVM.
internal func raw_jit_create_from_target_machine(
  target_machine: LLVMTargetMachineRef,
) -> Result<LLVMOrcLLJITRef, Error> {
  if target_machine.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // This call takes ownership of `target_machine` even when it returns null.
  let target_builder = unsafe {
    LLVMOrcJITTargetMachineBuilderCreateFromTargetMachine(target_machine)
  };
  if target_builder.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "failed to create a JIT target machine builder",
    ));
  }
  create_lljit_from_target_builder(target_builder)
}

/// Creates an LLJIT instance taking ownership of `target_builder`.
func create_lljit_from_target_builder(
  target_builder: LLVMOrcJITTargetMachineBuilderRef,
) -> Result<LLVMOrcLLJITRef, Error> {
  let builder = unsafe { LLVMOrcCreateLLJITBuilder() };
  if builder.is_null() {
    unsafe { LLVMOrcDisposeJITTargetMachineBuilder(target_builder); }
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "failed to create an LLJIT builder",
    ));
  }
  // The builder takes ownership of the target builder.
  unsafe {
    LLVMOrcLLJITBuilderSetJITTargetMachineBuilder(builder, target_builder);
  }
  let mut jit = 0usize as LLVMOrcLLJITRef;
  // LLVM takes ownership of `builder` even when creation fails.
  let error = unsafe {
    LLVMOrcCreateLLJIT(&mut jit as *raw mut LLVMOrcLLJITRef, builder)
  };
  if !error.is_null() {
    let converted = error_from_jit_ref(error, ErrorKind::JitFailed);
    if !jit.is_null() {
      raw_jit_dispose(jit);
    }
    return Result::Err(converted);
  }
  if jit.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "LLVM returned no LLJIT instance",
    ));
  }
  Result::Ok(jit)
}

/// Disposes a live LLJIT instance and consumes any disposal error.
///
/// The JIT owns all modules, JIT'd code, and resources. A null handle is
/// ignored defensively; a disposal error message is converted and dropped
/// because `Drop` cannot return a `Result`.
internal func raw_jit_dispose(jit: LLVMOrcLLJITRef) {
  if jit.is_null() {
    return;
  }
  let error = unsafe { LLVMOrcDisposeLLJIT(jit) };
  if !error.is_null() {
    let _ = error_from_jit_ref(error, ErrorKind::JitFailed);
  }
}

/// Copies the LLJIT target triple.
internal func raw_jit_triple(jit: LLVMOrcLLJITRef) -> Result<String, Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The string is owned by the live LLJIT instance.
  let pointer = unsafe { LLVMOrcLLJITGetTripleString(jit) };
  copy_c_string(pointer)
}

/// Copies the LLJIT data layout string.
internal func raw_jit_data_layout(
  jit: LLVMOrcLLJITRef,
) -> Result<String, Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The string is owned by the live LLJIT instance.
  let pointer = unsafe { LLVMOrcLLJITGetDataLayoutStr(jit) };
  copy_c_string(pointer)
}

/// Returns the LLJIT global symbol prefix byte.
internal func raw_jit_global_prefix(
  jit: LLVMOrcLLJITRef,
) -> Result<u8, Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The prefix is a single byte defined by the JIT data layout.
  let prefix = unsafe { LLVMOrcLLJITGetGlobalPrefix(jit) };
  Result::Ok(prefix as u8)
}

/// Returns the target-mangled and interned form of `name`.
internal func raw_jit_mangled_name(
  jit: LLVMOrcLLJITRef,
  name: *str,
) -> Result<String, Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The JIT is live and the name buffer stays alive for the call. The returned
  // pool entry is retained and must be released after copying its string.
  let entry = unsafe {
    LLVMOrcLLJITMangleAndIntern(jit, c_name.as_c_char_ptr())
  };
  if entry.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "failed to intern a JIT symbol name",
    ));
  }
  // The pool entry owns the C string while retained.
  let pointer = unsafe { LLVMOrcSymbolStringPoolEntryStr(entry) };
  let result = copy_c_string(pointer);
  unsafe { LLVMOrcReleaseSymbolStringPoolEntry(entry); }
  result
}

/// Enables GDB JIT debug support on a live LLJIT instance.
internal func raw_jit_enable_debug_support(
  jit: LLVMOrcLLJITRef,
) -> Result<(), Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The JIT is live; LLVM returns an owned error reference on failure.
  let error = unsafe { LLVMOrcLLJITEnableDebugSupport(jit) };
  if !error.is_null() {
    return Result::Err(error_from_jit_ref(error, ErrorKind::JitFailed));
  }
  Result::Ok(())
}

/// Configures a fresh module for the LLJIT target machine.
func configure_jit_module(
  jit: LLVMOrcLLJITRef,
  module: LLVMModuleRef,
) -> Result<(), Error> {
  let triple = unsafe { LLVMOrcLLJITGetTripleString(jit) };
  let layout = unsafe { LLVMOrcLLJITGetDataLayoutStr(jit) };
  if triple.is_null() || layout.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "JIT target triple or data layout is unavailable",
    ));
  }
  // Both strings are borrowed from the live JIT and remain valid during the
  // calls; the module is newly owned and live.
  unsafe {
    LLVMSetTarget(module, triple);
    LLVMSetDataLayout(module, layout);
  }
  Result::Ok(())
}

/// Finishes preparing a fresh context and module, disposing both on failure.
func finish_jit_prepare(
  jit: LLVMOrcLLJITRef,
  context: LLVMContextRef,
  module: LLVMModuleRef,
) -> Result<RawJitModule, Error> {
  match configure_jit_module(jit, module) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      raw_dispose_module(module);
      unsafe { LLVMContextDispose(context); }
      return Result::Err(error);
    }
  }
  match raw_verify_module(module) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      raw_dispose_module(module);
      unsafe { LLVMContextDispose(context); }
      return Result::Err(error);
    }
  }
  Result::Ok(RawJitModule {
    context: context,
    module: module,
  })
}

/// Parses IR text into a fresh verified module configured for `jit`.
internal func raw_jit_prepare_ir(
  jit: LLVMOrcLLJITRef,
  ir: *str,
) -> Result<RawJitModule, Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // A fresh context owns every type and entity created by the parser.
  let context = unsafe { LLVMContextCreate() };
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  let buffer = match RawMemoryBuffer::from_bytes_copy(
    ir.as_bytes(),
    "sllvm-jit-ir",
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      unsafe { LLVMContextDispose(context); }
      return Result::Err(error);
    }
  };
  let module = match raw_parse_ir_buffer(context, buffer.raw_handle()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      unsafe { LLVMContextDispose(context); }
      return Result::Err(error);
    }
  };
  finish_jit_prepare(jit, context, module)
}

/// Parses bitcode bytes into a fresh verified module configured for `jit`.
internal func raw_jit_prepare_bitcode(
  jit: LLVMOrcLLJITRef,
  bitcode: *[u8],
) -> Result<RawJitModule, Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // A fresh context owns every type and entity created by the reader.
  let context = unsafe { LLVMContextCreate() };
  if context.is_null() {
    return Result::Err(Error::new(ErrorKind::AllocationFailed));
  }
  let buffer = match RawMemoryBuffer::from_bytes_copy(
    bitcode,
    "sllvm-jit-bitcode",
  ) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      unsafe { LLVMContextDispose(context); }
      return Result::Err(error);
    }
  };
  let module = match raw_parse_bitcode_buffer(context, buffer.raw_handle()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      unsafe { LLVMContextDispose(context); }
      return Result::Err(error);
    }
  };
  finish_jit_prepare(jit, context, module)
}

/// Transfers a prepared module into the main JITDylib.
///
/// Ownership of the prepared context and module is consumed on every outcome
/// after both handles are validated. LLVM takes ownership of the thread-safe
/// module before the add call returns, even on error.
internal func raw_jit_add_prepared(
  jit: LLVMOrcLLJITRef,
  prepared: *mut RawJitModule,
) -> Result<(), Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let dylib = unsafe { LLVMOrcLLJITGetMainJITDylib(jit) };
  if dylib.is_null() {
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "JIT main JITDylib is unavailable",
    ));
  }
  let module = match (*prepared).into_thread_safe_module() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // LLJIT takes ownership of the thread-safe module on this call, including
  // when it returns an error reference.
  let error = unsafe {
    LLVMOrcLLJITAddLLVMIRModule(jit, dylib, module)
  };
  if !error.is_null() {
    return Result::Err(error_from_jit_ref(error, ErrorKind::JitFailed));
  }
  Result::Ok(())
}

/// Adds a compiled object buffer and consumes it on every path.
internal func raw_jit_add_object(
  jit: LLVMOrcLLJITRef,
  object_buffer: LLVMMemoryBufferRef,
) -> Result<(), Error> {
  if jit.is_null() {
    if !object_buffer.is_null() {
      raw_dispose_memory_buffer(object_buffer);
    }
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if object_buffer.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let dylib = unsafe { LLVMOrcLLJITGetMainJITDylib(jit) };
  if dylib.is_null() {
    raw_dispose_memory_buffer(object_buffer);
    return Result::Err(Error::with_message(
      ErrorKind::JitFailed,
      "JIT main JITDylib is unavailable",
    ));
  }
  // The object buffer is transferred to LLJIT on this call, including when
  // LLVM returns an error reference.
  let error = unsafe {
    LLVMOrcLLJITAddObjectFile(jit, dylib, object_buffer)
  };
  if !error.is_null() {
    return Result::Err(error_from_jit_ref(error, ErrorKind::JitFailed));
  }
  Result::Ok(())
}

/// Resolves a symbol to its executable address in the main JITDylib.
internal func raw_jit_lookup(
  jit: LLVMOrcLLJITRef,
  name: *str,
) -> Result<LLVMOrcExecutorAddress, Error> {
  if jit.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut address: LLVMOrcExecutorAddress = 0u64;
  // The JIT and name buffer are live; the out-parameter receives the address
  // on success and the error reference is consumed on failure.
  let error = unsafe {
    LLVMOrcLLJITLookup(
      jit,
      &mut address as *raw mut LLVMOrcExecutorAddress,
      c_name.as_c_char_ptr(),
    )
  };
  if !error.is_null() {
    return Result::Err(error_from_jit_ref(error, ErrorKind::JitLookupFailed));
  }
  if address == 0u64 {
    return Result::Err(Error::with_message(
      ErrorKind::JitLookupFailed,
      "symbol resolved to a null executable address",
    ));
  }
  Result::Ok(address)
}
