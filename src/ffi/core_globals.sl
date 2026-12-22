//! LLVM 23.1 C declarations for global values, globals, aliases, IFuncs,
//! comdats, and use-list iteration.
//!
//! Prototypes use the exact C parameter names and types from the LLVM 23.1
//! `llvm-c/Core.h` and `llvm-c/Comdat.h` headers. The library link directive
//! lives in `ffi/core.sl`.

@cfg(feature("llvm_23_1"))
module ffi;

extern "c" {
  // llvm-c/Core.h — global value properties
  func LLVMGetGlobalParent(global: LLVMValueRef) -> LLVMModuleRef;
  func LLVMGetLinkage(global: LLVMValueRef) -> LLVMLinkage;
  func LLVMSetLinkage(global: LLVMValueRef, linkage: LLVMLinkage);
  func LLVMGetSection(global: LLVMValueRef) -> *raw c_char;
  func LLVMSetSection(global: LLVMValueRef, section: *raw c_char);
  func LLVMGetVisibility(global: LLVMValueRef) -> LLVMVisibility;
  func LLVMSetVisibility(global: LLVMValueRef, visibility: LLVMVisibility);
  func LLVMGetDLLStorageClass(global: LLVMValueRef) -> LLVMDLLStorageClass;
  func LLVMSetDLLStorageClass(
    global: LLVMValueRef,
    storage_class: LLVMDLLStorageClass,
  );
  func LLVMGetUnnamedAddress(global: LLVMValueRef) -> LLVMUnnamedAddr;
  func LLVMSetUnnamedAddress(
    global: LLVMValueRef,
    unnamed_address: LLVMUnnamedAddr,
  );
  func LLVMGetAlignment(value: LLVMValueRef) -> c_uint;
  func LLVMSetAlignment(value: LLVMValueRef, bytes: c_uint);

  // llvm-c/Core.h — global variables
  func LLVMAddGlobal(
    module: LLVMModuleRef,
    ty: LLVMTypeRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMAddGlobalInAddressSpace(
    module: LLVMModuleRef,
    ty: LLVMTypeRef,
    name: *raw c_char,
    address_space: c_uint,
  ) -> LLVMValueRef;
  func LLVMGetNamedGlobal(
    module: LLVMModuleRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMGetNamedGlobalWithLength(
    module: LLVMModuleRef,
    name: *raw c_char,
    length: size_t,
  ) -> LLVMValueRef;
  func LLVMGetFirstGlobal(module: LLVMModuleRef) -> LLVMValueRef;
  func LLVMGetLastGlobal(module: LLVMModuleRef) -> LLVMValueRef;
  func LLVMGetNextGlobal(global: LLVMValueRef) -> LLVMValueRef;
  func LLVMGetPreviousGlobal(global: LLVMValueRef) -> LLVMValueRef;
  func LLVMDeleteGlobal(global: LLVMValueRef);
  func LLVMGetInitializer(global: LLVMValueRef) -> LLVMValueRef;
  func LLVMSetInitializer(global: LLVMValueRef, constant: LLVMValueRef);
  func LLVMIsThreadLocal(global: LLVMValueRef) -> LLVMBool;
  func LLVMSetThreadLocal(global: LLVMValueRef, is_thread_local: LLVMBool);
  func LLVMIsGlobalConstant(global: LLVMValueRef) -> LLVMBool;
  func LLVMSetGlobalConstant(global: LLVMValueRef, is_constant: LLVMBool);
  func LLVMGetThreadLocalMode(
    global: LLVMValueRef,
  ) -> LLVMThreadLocalMode;
  func LLVMSetThreadLocalMode(
    global: LLVMValueRef,
    mode: LLVMThreadLocalMode,
  );
  func LLVMIsExternallyInitialized(global: LLVMValueRef) -> LLVMBool;
  func LLVMSetExternallyInitialized(
    global: LLVMValueRef,
    is_ext_init: LLVMBool,
  );

  // llvm-c/Core.h — global aliases
  func LLVMAddAlias2(
    module: LLVMModuleRef,
    value_ty: LLVMTypeRef,
    addr_space: c_uint,
    aliasee: LLVMValueRef,
    name: *raw c_char,
  ) -> LLVMValueRef;
  func LLVMGetNamedGlobalAlias(
    module: LLVMModuleRef,
    name: *raw c_char,
    name_len: size_t,
  ) -> LLVMValueRef;
  func LLVMGetFirstGlobalAlias(module: LLVMModuleRef) -> LLVMValueRef;
  func LLVMGetLastGlobalAlias(module: LLVMModuleRef) -> LLVMValueRef;
  func LLVMGetNextGlobalAlias(alias: LLVMValueRef) -> LLVMValueRef;
  func LLVMGetPreviousGlobalAlias(alias: LLVMValueRef) -> LLVMValueRef;
  func LLVMAliasGetAliasee(alias: LLVMValueRef) -> LLVMValueRef;
  func LLVMAliasSetAliasee(alias: LLVMValueRef, aliasee: LLVMValueRef);

  // llvm-c/Core.h — global IFuncs
  func LLVMAddGlobalIFunc(
    module: LLVMModuleRef,
    name: *raw c_char,
    name_len: size_t,
    ty: LLVMTypeRef,
    addr_space: c_uint,
    resolver: LLVMValueRef,
  ) -> LLVMValueRef;
  func LLVMGetNamedGlobalIFunc(
    module: LLVMModuleRef,
    name: *raw c_char,
    name_len: size_t,
  ) -> LLVMValueRef;
  func LLVMGetFirstGlobalIFunc(module: LLVMModuleRef) -> LLVMValueRef;
  func LLVMGetLastGlobalIFunc(module: LLVMModuleRef) -> LLVMValueRef;
  func LLVMGetNextGlobalIFunc(ifunc: LLVMValueRef) -> LLVMValueRef;
  func LLVMGetPreviousGlobalIFunc(ifunc: LLVMValueRef) -> LLVMValueRef;
  func LLVMGetGlobalIFuncResolver(ifunc: LLVMValueRef) -> LLVMValueRef;
  func LLVMSetGlobalIFuncResolver(
    ifunc: LLVMValueRef,
    resolver: LLVMValueRef,
  );
  func LLVMEraseGlobalIFunc(ifunc: LLVMValueRef);

  // llvm-c/Core.h — uses
  func LLVMGetFirstUse(value: LLVMValueRef) -> LLVMUseRef;
  func LLVMGetNextUse(use: LLVMUseRef) -> LLVMUseRef;
  func LLVMGetUser(use: LLVMUseRef) -> LLVMValueRef;
  func LLVMGetUsedValue(use: LLVMUseRef) -> LLVMValueRef;

  // llvm-c/Comdat.h
  func LLVMGetOrInsertComdat(
    module: LLVMModuleRef,
    name: *raw c_char,
  ) -> LLVMComdatRef;
  func LLVMGetComdat(value: LLVMValueRef) -> LLVMComdatRef;
  func LLVMSetComdat(value: LLVMValueRef, comdat: LLVMComdatRef);
  func LLVMGetComdatSelectionKind(
    comdat: LLVMComdatRef,
  ) -> LLVMComdatSelectionKind;
  func LLVMSetComdatSelectionKind(
    comdat: LLVMComdatRef,
    kind: LLVMComdatSelectionKind,
  );
}
