// Unit tests for the private module block-address reference scanner.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func module_block_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the block-address scan must fail"),
    Result::Err(error) => error,
  }
}

@test
func raw_module_block_has_address_rejects_null_handles() {
  let null_module = 0usize as LLVMModuleRef;
  let null_block = 0usize as LLVMBasicBlockRef;
  let null_both = module_block_expect_error(
    raw_module_block_has_address(null_module, null_block),
  );
  assert(null_both.kind() == ErrorKind::NullHandle);

  let context = match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  };
  let module = match raw_create_module(context, "scan-null") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let null_module_scan = module_block_expect_error(
    raw_module_block_has_address(null_module, null_block),
  );
  assert(null_module_scan.kind() == ErrorKind::NullHandle);
  let null_block_scan = module_block_expect_error(
    raw_module_block_has_address(module, null_block),
  );
  assert(null_block_scan.kind() == ErrorKind::NullHandle);
  raw_dispose_module(module);
  raw_dispose_context(context);
}
