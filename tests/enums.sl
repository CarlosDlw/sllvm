// Integration tests for the public LLVM enum wrappers: code, name, equality,
// and rejection of unknown setter codes.

use sllvm::AtomicOrdering;
use sllvm::AtomicRMWBinOp;
use sllvm::CallingConv;
use sllvm::ComdatSelectionKind;
use sllvm::Context;
use sllvm::DLLStorageClass;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Linkage;
use sllvm::Module;
use sllvm::TailCallKind;
use sllvm::ThreadLocalMode;
use sllvm::Type;
use sllvm::UnnamedAddr;
use sllvm::Visibility;

func expect_context(result: Result<Context, Error>) -> Context {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func expect_module<'ctx>(result: Result<Module<'ctx>, Error>) -> Module<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  }
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type construction must succeed"),
  }
}

func expect_function<'m, 'ctx>(
  result: Result<Function<'m, 'ctx>, Error>,
) -> Function<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("function construction must succeed"),
  }
}

func expect_value<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("operation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_ok(result: Result<(), Error>) {
  match result {
    Result::Ok(_) => {}
    Result::Err(_) => panic("operation must succeed"),
  }
}

func assert_error(error: Error, kind: ErrorKind, expected: *str) {
  let actual = error.kind();
  assert(actual == kind);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func linkage_covers_every_code_and_name() {
  assert_eq!(Linkage::External.code(), 0u32);
  assert_eq!(Linkage::External.name(), "External");
  assert_eq!(Linkage::AvailableExternally.code(), 1u32);
  assert_eq!(Linkage::AvailableExternally.name(), "AvailableExternally");
  assert_eq!(Linkage::LinkOnceAny.code(), 2u32);
  assert_eq!(Linkage::LinkOnceAny.name(), "LinkOnceAny");
  assert_eq!(Linkage::LinkOnceODR.code(), 3u32);
  assert_eq!(Linkage::LinkOnceODR.name(), "LinkOnceODR");
  assert_eq!(Linkage::LinkOnceODRAutoHide.code(), 4u32);
  assert_eq!(Linkage::LinkOnceODRAutoHide.name(), "LinkOnceODRAutoHide");
  assert_eq!(Linkage::WeakAny.code(), 5u32);
  assert_eq!(Linkage::WeakAny.name(), "WeakAny");
  assert_eq!(Linkage::WeakODR.code(), 6u32);
  assert_eq!(Linkage::WeakODR.name(), "WeakODR");
  assert_eq!(Linkage::Appending.code(), 7u32);
  assert_eq!(Linkage::Appending.name(), "Appending");
  assert_eq!(Linkage::Internal.code(), 8u32);
  assert_eq!(Linkage::Internal.name(), "Internal");
  assert_eq!(Linkage::Private.code(), 9u32);
  assert_eq!(Linkage::Private.name(), "Private");
  assert_eq!(Linkage::DLLImport.code(), 10u32);
  assert_eq!(Linkage::DLLImport.name(), "DLLImport");
  assert_eq!(Linkage::DLLExport.code(), 11u32);
  assert_eq!(Linkage::DLLExport.name(), "DLLExport");
  assert_eq!(Linkage::ExternalWeak.code(), 12u32);
  assert_eq!(Linkage::ExternalWeak.name(), "ExternalWeak");
  assert_eq!(Linkage::Ghost.code(), 13u32);
  assert_eq!(Linkage::Ghost.name(), "Ghost");
  assert_eq!(Linkage::Common.code(), 14u32);
  assert_eq!(Linkage::Common.name(), "Common");
  assert_eq!(Linkage::LinkerPrivate.code(), 15u32);
  assert_eq!(Linkage::LinkerPrivate.name(), "LinkerPrivate");
  assert_eq!(Linkage::LinkerPrivateWeak.code(), 16u32);
  assert_eq!(Linkage::LinkerPrivateWeak.name(), "LinkerPrivateWeak");
  assert_eq!(Linkage::Unknown(99u32).code(), 99u32);
  assert_eq!(Linkage::Unknown(99u32).name(), "Unknown");
  assert(Linkage::External == Linkage::External);
  assert(Linkage::External != Linkage::Unknown(0u32));
  assert(Linkage::Unknown(77u32) == Linkage::Unknown(77u32));
}

@test
func visibility_dll_unnamed_and_comdat_codes_match_llvm() {
  assert_eq!(Visibility::Default.code(), 0u32);
  assert_eq!(Visibility::Default.name(), "Default");
  assert_eq!(Visibility::Hidden.code(), 1u32);
  assert_eq!(Visibility::Hidden.name(), "Hidden");
  assert_eq!(Visibility::Protected.code(), 2u32);
  assert_eq!(Visibility::Protected.name(), "Protected");
  assert_eq!(Visibility::Unknown(9u32).name(), "Unknown");

  assert_eq!(DLLStorageClass::Default.code(), 0u32);
  assert_eq!(DLLStorageClass::Default.name(), "Default");
  assert_eq!(DLLStorageClass::DLLImport.code(), 1u32);
  assert_eq!(DLLStorageClass::DLLImport.name(), "DLLImport");
  assert_eq!(DLLStorageClass::DLLExport.code(), 2u32);
  assert_eq!(DLLStorageClass::DLLExport.name(), "DLLExport");
  assert_eq!(DLLStorageClass::Unknown(9u32).name(), "Unknown");

  assert_eq!(UnnamedAddr::NoUnnamedAddr.code(), 0u32);
  assert_eq!(UnnamedAddr::NoUnnamedAddr.name(), "NoUnnamedAddr");
  assert_eq!(UnnamedAddr::LocalUnnamedAddr.code(), 1u32);
  assert_eq!(UnnamedAddr::LocalUnnamedAddr.name(), "LocalUnnamedAddr");
  assert_eq!(UnnamedAddr::GlobalUnnamedAddr.code(), 2u32);
  assert_eq!(UnnamedAddr::GlobalUnnamedAddr.name(), "GlobalUnnamedAddr");
  assert_eq!(UnnamedAddr::Unknown(9u32).name(), "Unknown");

  assert_eq!(ComdatSelectionKind::Any.code(), 0u32);
  assert_eq!(ComdatSelectionKind::Any.name(), "Any");
  assert_eq!(ComdatSelectionKind::ExactMatch.code(), 1u32);
  assert_eq!(ComdatSelectionKind::ExactMatch.name(), "ExactMatch");
  assert_eq!(ComdatSelectionKind::Largest.code(), 2u32);
  assert_eq!(ComdatSelectionKind::Largest.name(), "Largest");
  assert_eq!(ComdatSelectionKind::NoDeduplicate.code(), 3u32);
  assert_eq!(ComdatSelectionKind::NoDeduplicate.name(), "NoDeduplicate");
  assert_eq!(ComdatSelectionKind::SameSize.code(), 4u32);
  assert_eq!(ComdatSelectionKind::SameSize.name(), "SameSize");
  assert_eq!(ComdatSelectionKind::Unknown(9u32).name(), "Unknown");
}

@test
func thread_local_modes_match_llvm() {
  assert_eq!(ThreadLocalMode::NotThreadLocal.code(), 0u32);
  assert_eq!(ThreadLocalMode::NotThreadLocal.name(), "NotThreadLocal");
  assert_eq!(ThreadLocalMode::GeneralDynamic.code(), 1u32);
  assert_eq!(ThreadLocalMode::GeneralDynamic.name(), "GeneralDynamic");
  assert_eq!(ThreadLocalMode::LocalDynamic.code(), 2u32);
  assert_eq!(ThreadLocalMode::LocalDynamic.name(), "LocalDynamic");
  assert_eq!(ThreadLocalMode::InitialExec.code(), 3u32);
  assert_eq!(ThreadLocalMode::InitialExec.name(), "InitialExec");
  assert_eq!(ThreadLocalMode::LocalExec.code(), 4u32);
  assert_eq!(ThreadLocalMode::LocalExec.name(), "LocalExec");
  assert_eq!(ThreadLocalMode::Unknown(9u32).name(), "Unknown");
}

@test
func calling_conventions_match_llvm_codes() {
  assert_eq!(CallingConv::C.code(), 0u32);
  assert_eq!(CallingConv::C.name(), "C");
  assert_eq!(CallingConv::Fast.code(), 8u32);
  assert_eq!(CallingConv::Cold.code(), 9u32);
  assert_eq!(CallingConv::GHC.code(), 10u32);
  assert_eq!(CallingConv::HiPE.code(), 11u32);
  assert_eq!(CallingConv::AnyReg.code(), 13u32);
  assert_eq!(CallingConv::PreserveMost.code(), 14u32);
  assert_eq!(CallingConv::PreserveAll.code(), 15u32);
  assert_eq!(CallingConv::Swift.code(), 16u32);
  assert_eq!(CallingConv::CXXFASTTLS.code(), 17u32);
  assert_eq!(CallingConv::X86Stdcall.code(), 64u32);
  assert_eq!(CallingConv::X86Fastcall.code(), 65u32);
  assert_eq!(CallingConv::ARM_APCS.code(), 66u32);
  assert_eq!(CallingConv::ARM_AAPCS.code(), 67u32);
  assert_eq!(CallingConv::ARM_AAPCS_VFP.code(), 68u32);
  assert_eq!(CallingConv::MSP430_INTR.code(), 69u32);
  assert_eq!(CallingConv::X86_ThisCall.code(), 70u32);
  assert_eq!(CallingConv::PTX_Kernel.code(), 71u32);
  assert_eq!(CallingConv::PTX_Device.code(), 72u32);
  assert_eq!(CallingConv::SPIR_FUNC.code(), 75u32);
  assert_eq!(CallingConv::SPIR_KERNEL.code(), 76u32);
  assert_eq!(CallingConv::Intel_OCL_BI.code(), 77u32);
  assert_eq!(CallingConv::X86_64_SysV.code(), 78u32);
  assert_eq!(CallingConv::Win64.code(), 79u32);
  assert_eq!(CallingConv::X86_VectorCall.code(), 80u32);
  assert_eq!(CallingConv::HHVM.code(), 81u32);
  assert_eq!(CallingConv::HHVM_C.code(), 82u32);
  assert_eq!(CallingConv::X86_INTR.code(), 83u32);
  assert_eq!(CallingConv::AVR_INTR.code(), 84u32);
  assert_eq!(CallingConv::AVR_SIGNAL.code(), 85u32);
  assert_eq!(CallingConv::AVR_BUILTIN.code(), 86u32);
  assert_eq!(CallingConv::AMDGPU_VS.code(), 87u32);
  assert_eq!(CallingConv::AMDGPU_GS.code(), 88u32);
  assert_eq!(CallingConv::AMDGPU_PS.code(), 89u32);
  assert_eq!(CallingConv::AMDGPU_CS.code(), 90u32);
  assert_eq!(CallingConv::AMDGPU_KERNEL.code(), 91u32);
  assert_eq!(CallingConv::X86_RegCall.code(), 92u32);
  assert_eq!(CallingConv::AMDGPU_HS.code(), 93u32);
  assert_eq!(CallingConv::MSP430_BUILTIN.code(), 94u32);
  assert_eq!(CallingConv::AMDGPU_LS.code(), 95u32);
  assert_eq!(CallingConv::AMDGPU_ES.code(), 96u32);
  assert_eq!(CallingConv::Unknown(200u32).code(), 200u32);
  assert_eq!(CallingConv::Unknown(200u32).name(), "Unknown");
}

@test
func atomic_and_tail_call_enums_cover_codes_names_and_equality() {
  assert_eq!(AtomicOrdering::NotAtomic.code(), 0u32);
  assert_eq!(AtomicOrdering::NotAtomic.name(), "NotAtomic");
  assert_eq!(AtomicOrdering::Unordered.code(), 1u32);
  assert_eq!(AtomicOrdering::Monotonic.code(), 2u32);
  assert_eq!(AtomicOrdering::Acquire.code(), 4u32);
  assert_eq!(AtomicOrdering::Release.code(), 5u32);
  assert_eq!(AtomicOrdering::AcquireRelease.code(), 6u32);
  assert_eq!(AtomicOrdering::SequentiallyConsistent.code(), 7u32);
  assert_eq!(AtomicOrdering::SequentiallyConsistent.name(), "SequentiallyConsistent");
  assert_eq!(AtomicOrdering::Unknown(3u32).code(), 3u32);
  assert_eq!(AtomicOrdering::Unknown(3u32).name(), "Unknown");
  assert(AtomicOrdering::Acquire == AtomicOrdering::Acquire);
  assert(!(AtomicOrdering::Acquire == AtomicOrdering::Release));

  assert_eq!(AtomicRMWBinOp::Xchg.code(), 0u32);
  assert_eq!(AtomicRMWBinOp::Add.code(), 1u32);
  assert_eq!(AtomicRMWBinOp::Sub.code(), 2u32);
  assert_eq!(AtomicRMWBinOp::And.code(), 3u32);
  assert_eq!(AtomicRMWBinOp::Nand.code(), 4u32);
  assert_eq!(AtomicRMWBinOp::Or.code(), 5u32);
  assert_eq!(AtomicRMWBinOp::Xor.code(), 6u32);
  assert_eq!(AtomicRMWBinOp::Max.code(), 7u32);
  assert_eq!(AtomicRMWBinOp::Min.code(), 8u32);
  assert_eq!(AtomicRMWBinOp::UMax.code(), 9u32);
  assert_eq!(AtomicRMWBinOp::UMin.code(), 10u32);
  assert_eq!(AtomicRMWBinOp::FAdd.code(), 11u32);
  assert_eq!(AtomicRMWBinOp::FSub.code(), 12u32);
  assert_eq!(AtomicRMWBinOp::FMax.code(), 13u32);
  assert_eq!(AtomicRMWBinOp::FMin.code(), 14u32);
  assert_eq!(AtomicRMWBinOp::UIncWrap.code(), 15u32);
  assert_eq!(AtomicRMWBinOp::UDecWrap.code(), 16u32);
  assert_eq!(AtomicRMWBinOp::USubCond.code(), 17u32);
  assert_eq!(AtomicRMWBinOp::USubSat.code(), 18u32);
  assert_eq!(AtomicRMWBinOp::FMaximum.code(), 19u32);
  assert_eq!(AtomicRMWBinOp::FMinimum.code(), 20u32);
  assert_eq!(AtomicRMWBinOp::FMaximumNum.code(), 21u32);
  assert_eq!(AtomicRMWBinOp::FMinimumNum.code(), 22u32);
  assert_eq!(AtomicRMWBinOp::Xchg.name(), "Xchg");
  assert_eq!(AtomicRMWBinOp::FMinimumNum.name(), "FMinimumNum");
  assert_eq!(AtomicRMWBinOp::Unknown(23u32).code(), 23u32);
  assert_eq!(AtomicRMWBinOp::Unknown(23u32).name(), "Unknown");
  assert(AtomicRMWBinOp::Add == AtomicRMWBinOp::Add);
  assert(!(AtomicRMWBinOp::Add == AtomicRMWBinOp::Sub));

  assert_eq!(TailCallKind::None.code(), 0u32);
  assert_eq!(TailCallKind::Tail.code(), 1u32);
  assert_eq!(TailCallKind::MustTail.code(), 2u32);
  assert_eq!(TailCallKind::NoTail.code(), 3u32);
  assert_eq!(TailCallKind::None.name(), "None");
  assert_eq!(TailCallKind::Tail.name(), "Tail");
  assert_eq!(TailCallKind::MustTail.name(), "MustTail");
  assert_eq!(TailCallKind::NoTail.name(), "NoTail");
  assert_eq!(TailCallKind::Unknown(4u32).code(), 4u32);
  assert_eq!(TailCallKind::Unknown(4u32).name(), "Unknown");
  assert(TailCallKind::Tail == TailCallKind::Tail);
  assert(!(TailCallKind::Tail == TailCallKind::NoTail));
}

@test
func setters_reject_unknown_codes_and_preserve_state() {
  let context = expect_context(Context::new());
  let module = expect_module(Module::new(&context, "enum-errors"));
  let i32_type = expect_type(context.int32_type());
  let params: [Type; 0] = [];
  let function_type = expect_type(
    context.function_type(i32_type, &params[..], false),
  );
  let function = expect_function(module.add_function("f", function_type));

  expect_ok(function.set_linkage(Linkage::Internal));
  assert_error(
    expect_error(function.set_linkage(Linkage::Unknown(77u32))),
    ErrorKind::InvalidArgument,
    "linkage code is not supported",
  );
  assert(expect_value(function.linkage()) == Linkage::Internal);

  expect_ok(function.set_visibility(Visibility::Hidden));
  assert_error(
    expect_error(function.set_visibility(Visibility::Unknown(77u32))),
    ErrorKind::InvalidArgument,
    "visibility code is not supported",
  );
  assert(expect_value(function.visibility()) == Visibility::Hidden);

  expect_ok(function.set_dll_storage_class(DLLStorageClass::DLLExport));
  assert_error(
    expect_error(
      function.set_dll_storage_class(DLLStorageClass::Unknown(77u32)),
    ),
    ErrorKind::InvalidArgument,
    "dll storage class code is not supported",
  );
  assert(expect_value(function.dll_storage_class()) == DLLStorageClass::DLLExport);

  expect_ok(function.set_unnamed_address(UnnamedAddr::GlobalUnnamedAddr));
  assert_error(
    expect_error(
      function.set_unnamed_address(UnnamedAddr::Unknown(77u32)),
    ),
    ErrorKind::InvalidArgument,
    "unnamed address code is not supported",
  );
  assert(expect_value(function.unnamed_address()) == UnnamedAddr::GlobalUnnamedAddr);

  expect_ok(function.set_calling_convention(CallingConv::Fast));
  assert_error(
    expect_error(
      function.set_calling_convention(CallingConv::Unknown(200u32)),
    ),
    ErrorKind::InvalidArgument,
    "calling convention code is not supported",
  );
  assert(expect_value(function.calling_convention()) == CallingConv::Fast);

  let global = match module.add_global("g", i32_type) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("global creation must succeed"),
  };
  expect_ok(global.set_thread_local_mode(ThreadLocalMode::GeneralDynamic));
  assert_error(
    expect_error(
      global.set_thread_local_mode(ThreadLocalMode::Unknown(77u32)),
    ),
    ErrorKind::InvalidArgument,
    "thread local mode code is not supported",
  );
  assert(expect_value(global.thread_local_mode()) == ThreadLocalMode::GeneralDynamic);

  let comdat = match module.comdat("c") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("comdat creation must succeed"),
  };
  expect_ok(comdat.set_selection_kind(ComdatSelectionKind::ExactMatch));
  assert_error(
    expect_error(
      comdat.set_selection_kind(ComdatSelectionKind::Unknown(77u32)),
    ),
    ErrorKind::InvalidArgument,
    "comdat selection kind code is not supported",
  );
  assert(expect_value(comdat.selection_kind()) == ComdatSelectionKind::ExactMatch);
}
