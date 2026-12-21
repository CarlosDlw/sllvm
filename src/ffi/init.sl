//! LLVM 23.1 target-registry initialization declarations.
//!
//! The C header defines `LLVMInitializeAllTargetInfos` and its siblings as
//! inline functions that call one exported initializer per configured backend.
//! Seal cannot include the header, so the same calls are declared explicitly
//! here. The list matches `/usr/include/llvm/Config/Targets.def`,
//! `AsmPrinters.def`, and `AsmParsers.def` for the LLVM 23.1 baseline.

@cfg(feature("llvm_23_1"))
module ffi;

extern "c" {
  // Target information for every backend built into libLLVM 23.1.
  func LLVMInitializeAArch64TargetInfo();
  func LLVMInitializeAMDGPUTargetInfo();
  func LLVMInitializeARMTargetInfo();
  func LLVMInitializeAVRTargetInfo();
  func LLVMInitializeBPFTargetInfo();
  func LLVMInitializeHexagonTargetInfo();
  func LLVMInitializeLanaiTargetInfo();
  func LLVMInitializeLoongArchTargetInfo();
  func LLVMInitializeMipsTargetInfo();
  func LLVMInitializeMSP430TargetInfo();
  func LLVMInitializeNVPTXTargetInfo();
  func LLVMInitializePowerPCTargetInfo();
  func LLVMInitializeRISCVTargetInfo();
  func LLVMInitializeSparcTargetInfo();
  func LLVMInitializeSPIRVTargetInfo();
  func LLVMInitializeSystemZTargetInfo();
  func LLVMInitializeVETargetInfo();
  func LLVMInitializeWebAssemblyTargetInfo();
  func LLVMInitializeX86TargetInfo();
  func LLVMInitializeXCoreTargetInfo();

  // Target code generation for every backend built into libLLVM 23.1.
  func LLVMInitializeAArch64Target();
  func LLVMInitializeAMDGPUTarget();
  func LLVMInitializeARMTarget();
  func LLVMInitializeAVRTarget();
  func LLVMInitializeBPFTarget();
  func LLVMInitializeHexagonTarget();
  func LLVMInitializeLanaiTarget();
  func LLVMInitializeLoongArchTarget();
  func LLVMInitializeMipsTarget();
  func LLVMInitializeMSP430Target();
  func LLVMInitializeNVPTXTarget();
  func LLVMInitializePowerPCTarget();
  func LLVMInitializeRISCVTarget();
  func LLVMInitializeSparcTarget();
  func LLVMInitializeSPIRVTarget();
  func LLVMInitializeSystemZTarget();
  func LLVMInitializeVETarget();
  func LLVMInitializeWebAssemblyTarget();
  func LLVMInitializeX86Target();
  func LLVMInitializeXCoreTarget();

  // Target machine code generation for every backend built into libLLVM 23.1.
  func LLVMInitializeAArch64TargetMC();
  func LLVMInitializeAMDGPUTargetMC();
  func LLVMInitializeARMTargetMC();
  func LLVMInitializeAVRTargetMC();
  func LLVMInitializeBPFTargetMC();
  func LLVMInitializeHexagonTargetMC();
  func LLVMInitializeLanaiTargetMC();
  func LLVMInitializeLoongArchTargetMC();
  func LLVMInitializeMipsTargetMC();
  func LLVMInitializeMSP430TargetMC();
  func LLVMInitializeNVPTXTargetMC();
  func LLVMInitializePowerPCTargetMC();
  func LLVMInitializeRISCVTargetMC();
  func LLVMInitializeSparcTargetMC();
  func LLVMInitializeSPIRVTargetMC();
  func LLVMInitializeSystemZTargetMC();
  func LLVMInitializeVETargetMC();
  func LLVMInitializeWebAssemblyTargetMC();
  func LLVMInitializeX86TargetMC();
  func LLVMInitializeXCoreTargetMC();

  // Assembly printers for every backend built into libLLVM 23.1.
  func LLVMInitializeAArch64AsmPrinter();
  func LLVMInitializeAMDGPUAsmPrinter();
  func LLVMInitializeARMAsmPrinter();
  func LLVMInitializeAVRAsmPrinter();
  func LLVMInitializeBPFAsmPrinter();
  func LLVMInitializeHexagonAsmPrinter();
  func LLVMInitializeLanaiAsmPrinter();
  func LLVMInitializeLoongArchAsmPrinter();
  func LLVMInitializeMipsAsmPrinter();
  func LLVMInitializeMSP430AsmPrinter();
  func LLVMInitializeNVPTXAsmPrinter();
  func LLVMInitializePowerPCAsmPrinter();
  func LLVMInitializeRISCVAsmPrinter();
  func LLVMInitializeSparcAsmPrinter();
  func LLVMInitializeSPIRVAsmPrinter();
  func LLVMInitializeSystemZAsmPrinter();
  func LLVMInitializeVEAsmPrinter();
  func LLVMInitializeWebAssemblyAsmPrinter();
  func LLVMInitializeX86AsmPrinter();
  func LLVMInitializeXCoreAsmPrinter();

  // Assembly parsers for every backend with a parser in libLLVM 23.1.
  // AsmParsers.def omits NVPTX and XCore for this baseline build.
  func LLVMInitializeAArch64AsmParser();
  func LLVMInitializeAMDGPUAsmParser();
  func LLVMInitializeARMAsmParser();
  func LLVMInitializeAVRAsmParser();
  func LLVMInitializeBPFAsmParser();
  func LLVMInitializeHexagonAsmParser();
  func LLVMInitializeLanaiAsmParser();
  func LLVMInitializeLoongArchAsmParser();
  func LLVMInitializeMipsAsmParser();
  func LLVMInitializeMSP430AsmParser();
  func LLVMInitializePowerPCAsmParser();
  func LLVMInitializeRISCVAsmParser();
  func LLVMInitializeSparcAsmParser();
  func LLVMInitializeSystemZAsmParser();
  func LLVMInitializeVEAsmParser();
  func LLVMInitializeWebAssemblyAsmParser();
  func LLVMInitializeX86AsmParser();
}
