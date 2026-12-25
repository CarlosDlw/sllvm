// Unit tests for the private module input and composition FFI layer: raw IR and
// bitcode parsing, cloning, linking, inline assembly, invalid handles, message
// disposal, truncated buffers, and diagnostic handler restoration.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

func module_io_expect_ok<T>(result: Result<T, Error>) -> T {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the raw module operation must succeed"),
  }
}

func module_io_expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the raw module operation must fail"),
    Result::Err(error) => error,
  }
}

func module_io_expect_message(error: Error, kind: ErrorKind) {
  if error.kind() != kind {
    panic("the raw error must have the expected kind");
  }
  match error.message() {
    Option::Some(message) => {
      if message.is_empty() {
        panic("the raw error message must not be empty");
      }
    }
    Option::None => {
      match kind {
        ErrorKind::NullHandle => {}
        _ => panic("the raw error must carry a message"),
      }
    }
  }
}

func module_io_copy_prefix(bytes: *[u8], length: usize) -> Vec<u8> {
  let mut output = match Vec::<u8>::try_with_capacity(length) {
    Result::Ok(value) => value,
    Result::Err(_) => panic("raw test prefix allocation must succeed"),
  };
  let mut index = 0usize;
  while index < length {
    output.push(bytes[index]);
    index += 1usize;
  }
  output
}

@test
func raw_parse_ir_and_bitcode_round_trip() {
  let context = module_io_expect_ok(raw_create_context());
  let ir_text = "define i32 @f() {\nentry:\n  ret i32 1\n}\n";
  let ir_buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    ir_text.as_bytes(),
    "raw-ir",
  ));
  let module = module_io_expect_ok(raw_parse_ir_buffer(
    context,
    ir_buffer.raw_handle(),
  ));
  assert(ir_buffer.len() > 0usize);
  module_io_expect_ok(raw_verify_module(module));
  let printed = module_io_expect_ok(raw_print_module_to_string(module));
  assert(printed.as_str().contains("@f"));

  let bitcode = module_io_expect_ok(raw_write_bitcode_to_memory_buffer(module));
  let bytes = module_io_expect_ok(bitcode.copy_bytes());
  assert(bytes.len() > 4usize);
  let bc_buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    bytes.as_slice(),
    "raw-bitcode",
  ));
  let parsed = module_io_expect_ok(raw_parse_bitcode_buffer(
    context,
    bc_buffer.raw_handle(),
  ));
  assert_eq!(bc_buffer.len(), bytes.len());
  module_io_expect_ok(raw_verify_module(parsed));
  raw_dispose_module(parsed);
  drop(bc_buffer);
  drop(bitcode);
  raw_dispose_module(module);
  drop(ir_buffer);
  raw_dispose_context(context);
}

@test
func raw_parse_linking_and_inline_asm_reject_null_handles() {
  let context = module_io_expect_ok(raw_create_context());
  let buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    "not ir".as_bytes(),
    "raw-null",
  ));
  let null_context = 0usize as LLVMContextRef;
  let null_buffer = 0usize as LLVMMemoryBufferRef;
  let null_module = 0usize as LLVMModuleRef;
  module_io_expect_message(
    module_io_expect_error(raw_parse_ir_buffer(null_context, buffer.raw_handle())),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_parse_ir_buffer(context, null_buffer)),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_parse_bitcode_buffer(null_context, buffer.raw_handle())),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_parse_bitcode_buffer(context, null_buffer)),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_clone_module(null_module)),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_get_module_inline_asm(null_module)),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_set_module_inline_asm(null_module, "nop")),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_append_module_inline_asm(null_module, "nop")),
    ErrorKind::NullHandle,
  );

  let destination = module_io_expect_ok(raw_create_module(context, "raw-dest"));
  let source = module_io_expect_ok(raw_create_module(context, "raw-source"));
  module_io_expect_message(
    module_io_expect_error(raw_link_modules(destination, null_module)),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_link_modules(null_module, source)),
    ErrorKind::NullHandle,
  );
  module_io_expect_message(
    module_io_expect_error(raw_link_modules(null_module, null_module)),
    ErrorKind::NullHandle,
  );
  raw_dispose_module(destination);
  drop(buffer);
  raw_dispose_context(context);
}

@test
func raw_invalid_and_truncated_inputs_return_typed_errors() {
  let context = module_io_expect_ok(raw_create_context());
  let invalid_ir = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    "not valid ir\n".as_bytes(),
    "raw-invalid-ir",
  ));
  let ir_error = module_io_expect_error(raw_parse_ir_buffer(
    context,
    invalid_ir.raw_handle(),
  ));
  module_io_expect_message(ir_error, ErrorKind::InvalidArgument);

  let invalid_bc = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    "not bitcode".as_bytes(),
    "raw-invalid-bc",
  ));
  let bc_error = module_io_expect_error(raw_parse_bitcode_buffer(
    context,
    invalid_bc.raw_handle(),
  ));
  module_io_expect_message(bc_error, ErrorKind::InvalidArgument);

  let empty = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    "".as_bytes(),
    "raw-empty-bc",
  ));
  let empty_error = module_io_expect_error(raw_parse_bitcode_buffer(
    context,
    empty.raw_handle(),
  ));
  module_io_expect_message(empty_error, ErrorKind::InvalidArgument);

  let source = module_io_expect_ok(raw_create_module(context, "raw-truncated-source"));
  let bitcode = module_io_expect_ok(raw_write_bitcode_to_memory_buffer(source));
  let bytes = module_io_expect_ok(bitcode.copy_bytes());
  let prefix = module_io_copy_prefix(bytes.as_slice(), bytes.len() / 2usize);
  let truncated_buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    prefix.as_slice(),
    "raw-truncated-bc",
  ));
  let truncated_error = module_io_expect_error(raw_parse_bitcode_buffer(
    context,
    truncated_buffer.raw_handle(),
  ));
  module_io_expect_message(truncated_error, ErrorKind::InvalidArgument);
  assert_eq!(truncated_buffer.len(), prefix.len());

  let mut round = 0usize;
  while round < 16usize {
    let repeated = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
      "still not bitcode".as_bytes(),
      "raw-repeated-bc",
    ));
    let repeated_error = module_io_expect_error(raw_parse_bitcode_buffer(
      context,
      repeated.raw_handle(),
    ));
    module_io_expect_message(repeated_error, ErrorKind::InvalidArgument);
    drop(repeated);
    round += 1usize;
  }

  drop(truncated_buffer);
  drop(bitcode);
  raw_dispose_module(source);
  drop(empty);
  drop(invalid_bc);
  drop(invalid_ir);
  raw_dispose_context(context);
}

@test
func raw_inline_assembly_round_trips_and_rejects_nul() {
  let context = module_io_expect_ok(raw_create_context());
  let module = module_io_expect_ok(raw_create_module(context, "raw-inline-asm"));
  assert_eq!(
    module_io_expect_ok(raw_get_module_inline_asm(module)).as_str(),
    "",
  );
  module_io_expect_ok(raw_set_module_inline_asm(module, "nop"));
  assert_eq!(
    module_io_expect_ok(raw_get_module_inline_asm(module)).as_str(),
    "nop\n",
  );
  module_io_expect_ok(raw_append_module_inline_asm(module, "int3"));
  assert_eq!(
    module_io_expect_ok(raw_get_module_inline_asm(module)).as_str(),
    "nop\nint3\n",
  );
  module_io_expect_ok(raw_append_module_inline_asm(module, ""));
  assert_eq!(
    module_io_expect_ok(raw_get_module_inline_asm(module)).as_str(),
    "nop\nint3\n",
  );
  let set_nul = module_io_expect_error(raw_set_module_inline_asm(module, "a\u{0}b"));
  assert(set_nul.kind() == ErrorKind::NulInString);
  let append_nul =
    module_io_expect_error(raw_append_module_inline_asm(module, "a\u{0}b"));
  assert(append_nul.kind() == ErrorKind::NulInString);
  assert_eq!(
    module_io_expect_ok(raw_get_module_inline_asm(module)).as_str(),
    "nop\nint3\n",
  );
  module_io_expect_ok(raw_set_module_inline_asm(module, ""));
  assert_eq!(
    module_io_expect_ok(raw_get_module_inline_asm(module)).as_str(),
    "",
  );
  raw_dispose_module(module);
  raw_dispose_context(context);
}

@test
func raw_clone_and_link_produce_independent_modules() {
  let context = module_io_expect_ok(raw_create_context());
  let dest_text = "define i32 @main() {\nentry:\n  ret i32 1\n}\n";
  let dest_buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    dest_text.as_bytes(),
    "raw-dest-ir",
  ));
  let destination = module_io_expect_ok(raw_parse_ir_buffer(
    context,
    dest_buffer.raw_handle(),
  ));
  drop(dest_buffer);
  let source_text = "define i32 @helper() {\nentry:\n  ret i32 2\n}\n";
  let source_buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    source_text.as_bytes(),
    "raw-source-ir",
  ));
  let source = module_io_expect_ok(raw_parse_ir_buffer(
    context,
    source_buffer.raw_handle(),
  ));
  drop(source_buffer);

  let clone = module_io_expect_ok(raw_clone_module(destination));
  module_io_expect_ok(raw_verify_module(clone));
  let clone_before = module_io_expect_ok(raw_print_module_to_string(clone));
  assert(clone_before.as_str().contains("@main"));
  assert(!clone_before.as_str().contains("@helper"));

  module_io_expect_ok(raw_link_modules(destination, source));
  module_io_expect_ok(raw_verify_module(destination));
  let linked_ir = module_io_expect_ok(raw_print_module_to_string(destination));
  assert(linked_ir.as_str().contains("@main"));
  assert(linked_ir.as_str().contains("@helper"));
  let clone_after = module_io_expect_ok(raw_print_module_to_string(clone));
  assert(!clone_after.as_str().contains("@helper"));

  raw_dispose_module(clone);
  raw_dispose_module(destination);
  raw_dispose_context(context);
}

@test
func raw_link_rejects_foreign_context_and_consumes_source() {
  let first = module_io_expect_ok(raw_create_context());
  let second = module_io_expect_ok(raw_create_context());
  let destination = module_io_expect_ok(raw_create_module(first, "raw-first"));
  let source = module_io_expect_ok(raw_create_module(second, "raw-second"));
  let error = module_io_expect_error(raw_link_modules(destination, source));
  assert(error.kind() == ErrorKind::WrongOwner);
  match error.message() {
    Option::Some(message) => {
      assert_eq!(message, "source module belongs to a different LLVM context");
    }
    Option::None => panic("wrong-context link must carry its message"),
  }
  module_io_expect_ok(raw_verify_module(destination));
  raw_dispose_module(destination);
  raw_dispose_context(first);
  raw_dispose_context(second);
}

@test
func raw_parse_and_link_restore_existing_diagnostic_sink() {
  let context = module_io_expect_ok(raw_create_context());
  let mut existing = module_io_expect_ok(create_diagnostic_sink());
  let existing_pointer = existing.as_mut_ptr();
  raw_install_diagnostic_sink(context, existing_pointer);
  let expected_payload = raw_diagnostic_payload(context);
  assert(raw_has_diagnostic_handler(context));

  let invalid = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    "not bitcode".as_bytes(),
    "raw-isolation-bc",
  ));
  let parse_error = module_io_expect_error(raw_parse_bitcode_buffer(
    context,
    invalid.raw_handle(),
  ));
  module_io_expect_message(parse_error, ErrorKind::InvalidArgument);
  drop(invalid);
  assert(existing.count() == 0usize);
  assert(raw_diagnostic_payload(context) as usize == expected_payload as usize);

  let first_text = "define i32 @dup() {\nentry:\n  ret i32 1\n}\n";
  let first_buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    first_text.as_bytes(),
    "raw-dup-one",
  ));
  let first = module_io_expect_ok(raw_parse_ir_buffer(
    context,
    first_buffer.raw_handle(),
  ));
  drop(first_buffer);
  let second_text = "define i32 @dup() {\nentry:\n  ret i32 2\n}\n";
  let second_buffer = module_io_expect_ok(RawMemoryBuffer::from_bytes_copy(
    second_text.as_bytes(),
    "raw-dup-two",
  ));
  let second = module_io_expect_ok(raw_parse_ir_buffer(
    context,
    second_buffer.raw_handle(),
  ));
  drop(second_buffer);
  let link_error = module_io_expect_error(raw_link_modules(first, second));
  assert(link_error.kind() == ErrorKind::LinkFailed);
  match link_error.message() {
    Option::Some(message) => {
      assert(!message.is_empty());
      assert(message.contains("dup"));
    }
    Option::None => panic("link failure must carry LLVM's diagnostic"),
  }
  assert(existing.count() == 0usize);
  assert(raw_has_diagnostic_handler(context));
  assert(raw_diagnostic_payload(context) as usize == expected_payload as usize);

  raw_clear_diagnostic_handler(context);
  assert(!raw_has_diagnostic_handler(context));
  drop(existing);
  raw_dispose_module(first);
  raw_dispose_context(context);
}
