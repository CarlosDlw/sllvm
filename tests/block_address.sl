// Integration tests for module-owned block-address constants.

use sllvm::BasicBlock;
use sllvm::BlockAddressValue;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Function;
use sllvm::Module;
use sllvm::Type;
use sllvm::ValueKind;

func context() -> Context {
  match Context::new() {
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
    Result::Err(_) => panic("function creation must succeed"),
  }
}

func expect_block<'m, 'ctx>(
  result: Result<BasicBlock<'m, 'ctx>, Error>,
) -> BasicBlock<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block creation must succeed"),
  }
}

func expect_address<'m, 'ctx>(
  result: Result<BlockAddressValue<'m, 'ctx>, Error>,
) -> BlockAddressValue<'m, 'ctx> {
  match result {
    Result::Ok(value) => value,
    Result::Err(_) => panic("block address creation must succeed"),
  }
}

func expect_error<T>(result: Result<T, Error>) -> Error {
  match result {
    Result::Ok(_) => panic("the operation must fail"),
    Result::Err(error) => error,
  }
}

@test
func block_addresses_track_function_block_type_and_print() {
  let ctx = context();
  let module = expect_module(Module::new(&ctx, "block-address"));
  let i32_type = expect_type(ctx.int32_type());
  let pointer = expect_type(ctx.pointer_type());
  let params: [Type; 0] = [];
  let fn_type = expect_type(ctx.function_type(i32_type, &params[..], false));
  let first = expect_function(module.add_function("first", fn_type));
  let second = expect_function(module.add_function("second", fn_type));
  let entry = expect_block(first.append_basic_block("entry"));
  let other = expect_block(first.append_basic_block("other"));
  let second_block = expect_block(second.append_basic_block("entry"));

  let address = expect_address(first.block_address(entry));
  assert(address.kind() == ValueKind::BlockAddress);
  assert(!address.context().should_discard_value_names());
  let owner = expect_function(address.function());
  assert(owner.is_same(first));
  let block = expect_block(address.basic_block());
  assert(block.is_same(entry));
  let ty = expect_type(address.value_type());
  assert(ty.is_same(pointer));
  let printed = match address.print_to_string() {
    Result::Ok(text) => text,
    Result::Err(_) => panic("printing must succeed"),
  };
  assert(printed.contains("blockaddress"));
  let again = expect_address(first.block_address(entry));
  assert(address.is_same(again));
  let other_address = expect_address(first.block_address(other));
  assert(!address.is_same(other_address));

  let error = expect_error(first.block_address(second_block));
  assert(error.kind() == ErrorKind::InvalidArgument);
  match error.message() {
    Option::Some(message) => assert_eq!(message, "basic block does not belong to function"),
    Option::None => panic("the error must carry its message"),
  }
  let second_own = expect_address(second.block_address(second_block));
  assert(!address.is_same(second_own));
}
