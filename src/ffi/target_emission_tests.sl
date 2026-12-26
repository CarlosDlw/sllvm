// Unit tests for native target-machine emission FFI wrappers, error-message
// ownership, buffer disposal, owned-buffer construction, and all-category
// epoch invalidation.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func emission_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw emission operation must fail"),
    Result::Err(error) => error,
  }
}

func emission_assert_kind(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the raw emission error kind must match");
  }
}

func emission_assert_failure(error: Error, kind: ErrorKind, expected: *str) {
  if error.kind() != kind {
    panic("the raw emission error kind must match");
  }
  match error.message() {
    Option::Some(message) => {
      if message != expected {
        panic("the raw emission error message must match");
      }
    }
    Option::None => panic("the emission error must carry its message"),
  }
}

func emission_host_target() -> LLVMTargetRef {
  raw_initialize_targets();
  let triple = match raw_default_target_triple() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host triple query must succeed"),
  };
  match raw_target_from_triple(triple.as_str()) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host target lookup must succeed"),
  }
}

func emission_host_triple() -> String {
  match raw_default_target_triple() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the host triple query must succeed"),
  }
}

func emission_create_options() -> LLVMTargetMachineOptionsRef {
  match raw_create_target_machine_options() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target-machine options creation must succeed"),
  }
}

func emission_create_machine(
  target: LLVMTargetRef,
  triple: *str,
  options: LLVMTargetMachineOptionsRef,
) -> LLVMTargetMachineRef {
  match raw_create_target_machine(target, triple, options) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target-machine creation must succeed"),
  }
}

func emission_create_context_and_module() -> LLVMContextRef {
  match raw_create_context() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

@test
func raw_target_machine_emission_rejects_null_handles_and_unknown_kinds() {
  let null_machine = 0usize as LLVMTargetMachineRef;
  let null_module = 0usize as LLVMModuleRef;
  emission_assert_kind(
    emission_expect_error(
      raw_target_machine_emit_to_memory_buffer(null_machine, null_module, 0u32),
    ),
    ErrorKind::NullHandle,
  );
  emission_assert_kind(
    emission_expect_error(
      raw_target_machine_emit_to_memory_buffer(null_machine, null_module, 99u32),
    ),
    ErrorKind::NullHandle,
  );

  let target = emission_host_target();
  let triple = emission_host_triple();
  let options = emission_create_options();
  let machine = emission_create_machine(target, triple.as_str(), options);
  let context = emission_create_context_and_module();
  let mut module = match raw_create_module(context, "raw-emission") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };

  emission_assert_kind(
    emission_expect_error(
      raw_target_machine_emit_to_memory_buffer(machine, null_module, 0u32),
    ),
    ErrorKind::NullHandle,
  );
  emission_assert_kind(
    emission_expect_error(
      raw_target_machine_emit_to_memory_buffer(null_machine, module, 0u32),
    ),
    ErrorKind::NullHandle,
  );

  let code_two = emission_expect_error(
    raw_target_machine_emit_to_memory_buffer(machine, module, 2u32),
  );
  emission_assert_failure(
    code_two,
    ErrorKind::InvalidArgument,
    "codegen file type code is not supported",
  );
  let code_max = emission_expect_error(
    raw_target_machine_emit_to_memory_buffer(
      machine,
      module,
      4294967295u32,
    ),
  );
  emission_assert_failure(
    code_max,
    ErrorKind::InvalidArgument,
    "codegen file type code is not supported",
  );

  raw_dispose_module(module);
  raw_dispose_context(context);
  raw_dispose_target_machine(machine);
  raw_dispose_target_machine_options(options);
}

@test
func raw_target_machine_emission_owns_buffer_and_disposes_failed_results() {
  let null_buffer = 0usize as LLVMMemoryBufferRef;
  emission_assert_kind(
    emission_expect_error(RawMemoryBuffer::from_owned_llvm(null_buffer)),
    ErrorKind::NullHandle,
  );

  let payload: [u8; 4] = [1u8, 2u8, 3u8, 4u8];
  let mut source = match RawMemoryBuffer::from_bytes_copy(&payload[..], "owned") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("raw buffer creation must succeed"),
  };
  let owned_handle = source.raw;
  source.raw = null_buffer;
  let owned = match RawMemoryBuffer::from_owned_llvm(owned_handle) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("owned-buffer construction must succeed"),
  };
  let viewed = match owned.view_bytes() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("owned buffer view must succeed"),
  };
  assert_eq!(viewed.len(), 4usize);
  assert(viewed[0] == 1u8);
  assert(viewed[3] == 4u8);
  drop(owned);

  let mut disposable = match RawMemoryBuffer::from_bytes_copy(&payload[..], "dispose") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("raw buffer creation must succeed"),
  };
  let disposable_handle = disposable.raw;
  disposable.raw = null_buffer;
  let failure = target_machine_emission_failure(
    disposable_handle,
    0usize as *raw mut c_char,
  );
  emission_assert_failure(
    failure,
    ErrorKind::EmitFailed,
    "target machine emission failed",
  );

  let null_message = target_emission_error(0usize as *raw mut c_char);
  emission_assert_failure(
    null_message,
    ErrorKind::EmitFailed,
    "target machine emission failed",
  );

  emission_assert_kind(
    emission_expect_error(validate_codegen_file_type(2u32)),
    ErrorKind::InvalidArgument,
  );
  match validate_codegen_file_type(0u32) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("assembly code must be accepted"),
  }
  match validate_codegen_file_type(1u32) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("object code must be accepted"),
  }
}

@test
func raw_target_machine_emission_copies_llvm_failure_message() {
  raw_initialize_targets();
  let target = match raw_target_from_name("xcore") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the xcore target must be registered"),
  };
  let triple = "xcore-unknown-unknown";
  let options = emission_create_options();
  let machine = emission_create_machine(target, triple, options);
  let context = emission_create_context_and_module();
  let mut module = match raw_create_module(context, "raw-emission-xcore") {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module creation must succeed"),
  };
  let layout_ref = match raw_target_machine_data_layout(machine) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("target-machine layout query must succeed"),
  };
  let layout = match raw_copy_target_data_layout_string(layout_ref) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("layout string copy must succeed"),
  };
  raw_dispose_target_data(layout_ref);
  match raw_set_target(module, triple) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("module triple setup must succeed"),
  }
  match raw_set_data_layout(module, layout.as_str()) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("module layout setup must succeed"),
  }
  let failed = emission_expect_error(
    raw_target_machine_emit_to_memory_buffer(machine, module, 1u32),
  );
  if failed.kind() != ErrorKind::EmitFailed {
    panic("the LLVM emission failure must use EmitFailed");
  }
  match failed.message() {
    Option::Some(message) => {
      assert(!message.is_empty());
    }
    Option::None => panic("LLVM emission failure must carry its message"),
  }
  raw_dispose_module(module);
  raw_dispose_context(context);
  raw_dispose_target_machine(machine);
  raw_dispose_target_machine_options(options);
}

@test
func raw_state_bump_all_advances_every_epoch() {
  raw_state_bump_all(0usize as *raw mut RawModuleState);
  let state = match raw_state_new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("module state creation must succeed"),
  };
  assert_eq!(raw_state_global_epoch(state), 0u64);
  assert_eq!(raw_state_block_epoch(state), 0u64);
  assert_eq!(raw_state_instruction_epoch(state), 0u64);
  raw_state_bump_all(state);
  assert_eq!(raw_state_global_epoch(state), 1u64);
  assert_eq!(raw_state_block_epoch(state), 1u64);
  assert_eq!(raw_state_instruction_epoch(state), 1u64);
  raw_state_bump_all(state);
  raw_state_bump_all(state);
  assert_eq!(raw_state_global_epoch(state), 3u64);
  assert_eq!(raw_state_block_epoch(state), 3u64);
  assert_eq!(raw_state_instruction_epoch(state), 3u64);
  raw_state_free(state);
}
