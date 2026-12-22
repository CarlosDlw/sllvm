// Integration tests for inline-assembly value construction and queries.

use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::InlineAsmDialect;
use sllvm::InlineAsmValue;
use sllvm::Type;

func context() -> Context {
  match Context::new() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("context creation must succeed"),
  }
}

func expect_type<'ctx>(result: Result<Type<'ctx>, Error>) -> Type<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("type construction must succeed"),
  }
}

func expect_inline_asm<'ctx>(
  result: Result<InlineAsmValue<'ctx>, Error>,
) -> InlineAsmValue<'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("inline assembly construction must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

func expect_string(result: Result<String, Error>) -> String {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("string query must succeed"),
  }
}

func assert_invalid_argument(error: Error, expected: *str) {
  let kind = error.kind();
  assert(kind == ErrorKind::InvalidArgument);
  match error.message() {
    Option::Some(message) => assert_eq!(message, expected),
    Option::None => panic("the error must carry its message"),
  }
}

@test
func inline_asm_values_expose_text_flags_dialect_and_function_type() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let params: [Type; 0] = [];
  let fn_type = expect_type(ctx.function_type(i32_type, &params[..], false));
  let value = expect_inline_asm(
    ctx.inline_asm(
      fn_type,
      "add $1, $0",
      "=r,r",
      true,
      false,
      InlineAsmDialect::Intel,
      false,
    ),
  );
  assert_eq!(expect_string(value.asm_string()).as_str(), "add $1, $0");
  assert_eq!(expect_string(value.constraints()).as_str(), "=r,r");
  assert(value.dialect().unwrap() == InlineAsmDialect::Intel);
  assert(value.has_side_effects());
  assert(!value.needs_aligned_stack());
  assert(!value.can_unwind());
  let queried_type = expect_type(value.function_type());
  assert(queried_type.is_same(fn_type));
  let printed = expect_string(value.print_to_string());
  assert(printed.contains("asm"));
  let same = expect_inline_asm(
    ctx.inline_asm(
      fn_type,
      "add $1, $0",
      "=r,r",
      true,
      false,
      InlineAsmDialect::Intel,
      false,
    ),
  );
  assert(value.is_same(same));
  let other = expect_inline_asm(
    ctx.inline_asm(fn_type, "nop", "", false, true, InlineAsmDialect::Att, true),
  );
  assert(!value.is_same(other));
  assert(other.dialect().unwrap() == InlineAsmDialect::Att);
  assert(!other.has_side_effects());
  assert(other.needs_aligned_stack());
  assert(other.can_unwind());

  let empty = expect_inline_asm(
    ctx.inline_asm(fn_type, "", "", false, false, InlineAsmDialect::Att, false),
  );
  assert_eq!(expect_string(empty.asm_string()).as_str(), "");
  assert_eq!(expect_string(empty.constraints()).as_str(), "");
}

@test
func inline_asm_construction_rejects_invalid_types_dialects_and_nul() {
  let ctx = context();
  let i32_type = expect_type(ctx.int32_type());
  let params: [Type; 0] = [];
  let fn_type = expect_type(ctx.function_type(i32_type, &params[..], false));
  let not_function = expect_error(
    ctx.inline_asm(
      i32_type,
      "nop",
      "",
      false,
      false,
      InlineAsmDialect::Att,
      false,
    ),
  );
  assert_invalid_argument(not_function, "inline assembly type must be a function type");
  let bad_dialect = expect_error(
    ctx.inline_asm(
      fn_type,
      "nop",
      "",
      false,
      false,
      InlineAsmDialect::Unknown(2u32),
      false,
    ),
  );
  assert_invalid_argument(bad_dialect, "inline assembly dialect must be 0 (ATT) or 1 (Intel)");
  let nul_asm = expect_error(
    ctx.inline_asm(
      fn_type,
      "a\u{0}b",
      "",
      false,
      false,
      InlineAsmDialect::Att,
      false,
    ),
  );
  assert(nul_asm.kind() == ErrorKind::NulInString);
  let nul_constraints = expect_error(
    ctx.inline_asm(
      fn_type,
      "nop",
      "=r\u{0}",
      false,
      false,
      InlineAsmDialect::Att,
      false,
    ),
  );
  assert(nul_constraints.kind() == ErrorKind::NulInString);

  let other_ctx = context();
  let foreign_i32 = expect_type(other_ctx.int32_type());
  let foreign_fn = expect_type(other_ctx.function_type(foreign_i32, &params[..], false));
  let wrong_owner = expect_error(
    ctx.inline_asm(
      foreign_fn,
      "nop",
      "",
      false,
      false,
      InlineAsmDialect::Att,
      false,
    ),
  );
  assert(wrong_owner.kind() == ErrorKind::WrongOwner);
  assert_eq!(InlineAsmDialect::Att.code(), 0u32);
  assert_eq!(InlineAsmDialect::Intel.code(), 1u32);
  assert_eq!(InlineAsmDialect::Unknown(9u32).code(), 9u32);
}
