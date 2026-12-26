//! Internal typed calls into executable JIT addresses.
//!
//! The public JIT validates the symbol signature before calling these helpers,
//! so each cast builds the exact C function-pointer type for the declared ABI.
//! A null address is rejected before the cast or call.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Rejects a null executable address before a JIT call.
func require_jit_callable(
  address: LLVMOrcExecutorAddress,
) -> Result<(), Error> {
  if address == 0u64 {
    return Result::Err(Error::with_message(
      ErrorKind::JitLookupFailed,
      "JIT symbol resolved to a null executable address",
    ));
  }
  Result::Ok(())
}

/// Calls a JIT function with the C signature `void ()`.
internal func raw_jit_call_void(
  address: LLVMOrcExecutorAddress,
) -> Result<(), Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching void ABI.
  unsafe {
    let function = raw_address as *raw extern "c" func();
    function();
  }
  Result::Ok(())
}

/// Calls a JIT function with the C signature `i32 ()`.
internal func raw_jit_call_i32(
  address: LLVMOrcExecutorAddress,
) -> Result<i32, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching i32 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func() -> i32;
    function()
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `i32 (i32)`.
internal func raw_jit_call_i32_with(
  address: LLVMOrcExecutorAddress,
  value: i32,
) -> Result<i32, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching i32 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func(i32) -> i32;
    function(value)
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `i32 (i32, i32)`.
internal func raw_jit_call_i32_with_two(
  address: LLVMOrcExecutorAddress,
  left: i32,
  right: i32,
) -> Result<i32, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching i32 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func(i32, i32) -> i32;
    function(left, right)
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `i64 ()`.
internal func raw_jit_call_i64(
  address: LLVMOrcExecutorAddress,
) -> Result<i64, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching i64 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func() -> i64;
    function()
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `i64 (i64)`.
internal func raw_jit_call_i64_with(
  address: LLVMOrcExecutorAddress,
  value: i64,
) -> Result<i64, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching i64 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func(i64) -> i64;
    function(value)
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `i64 (i64, i64)`.
internal func raw_jit_call_i64_with_two(
  address: LLVMOrcExecutorAddress,
  left: i64,
  right: i64,
) -> Result<i64, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching i64 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func(i64, i64) -> i64;
    function(left, right)
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `f64 ()`.
internal func raw_jit_call_f64(
  address: LLVMOrcExecutorAddress,
) -> Result<f64, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching f64 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func() -> f64;
    function()
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `f64 (f64)`.
internal func raw_jit_call_f64_with(
  address: LLVMOrcExecutorAddress,
  value: f64,
) -> Result<f64, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching f64 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func(f64) -> f64;
    function(value)
  };
  Result::Ok(result)
}

/// Calls a JIT function with the C signature `f64 (f64, f64)`.
internal func raw_jit_call_f64_with_two(
  address: LLVMOrcExecutorAddress,
  left: f64,
  right: f64,
) -> Result<f64, Error> {
  match require_jit_callable(address) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let raw_address = address as usize;
  // The public layer validated that the symbol has the matching f64 ABI.
  let result = unsafe {
    let function = raw_address as *raw extern "c" func(f64, f64) -> f64;
    function(left, right)
  };
  Result::Ok(result)
}
