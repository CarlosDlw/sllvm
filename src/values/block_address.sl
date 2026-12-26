//! Module-owned block-address constants.
//!
//! [`BlockAddressValue`] is tied to the module region because LLVM block
//! addresses refer to a basic block inside a function in that module. It is
//! intentionally separate from context-owned [`ConstantValue`], which cannot
//! keep a module-owned address alive.

module values;

use blocks::BasicBlock;
use context::Context;
use error::Error;
use error::ErrorKind;
use functions::Function;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;

/// A borrowed, module-owned LLVM block-address constant.
public struct BlockAddressValue<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for BlockAddressValue<'m, 'ctx> {}

impl<'m, 'ctx> Clone for BlockAddressValue<'m, 'ctx> {
  func clone(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> BlockAddressValue<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> BlockAddressValue<'m, 'ctx> {
  /// Wraps a block-address handle after checking context and kind.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Result<BlockAddressValue<'m, 'ctx>, Error> {
    if raw.is_null() {
      return Result::Err(Error::new(ErrorKind::NullHandle));
    }
    match ffi::require_value_context(raw, context.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let code = match ffi::raw_value_kind(raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if code != 9u32 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is not a block address",
      ));
    }
    Result::Ok(BlockAddressValue {
      raw: raw,
      owner: owner,
      context: context,
      epoch: owner.block_epoch(),
    })
  }

  /// Rejects a block-address handle whose backing block or module epoch
  /// changed.
  internal func ensure_current(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.block_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "value is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM handle for internal operations.
  internal func raw_handle(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns this block address as a generic [`Value`] handle.
  public func to_value(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the context that owns this block address.
  public func context(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> *'ctx Context {
    (*self).context
  }

  /// Returns the value kind, always [`ValueKind::BlockAddress`].
  public func kind(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> ValueKind {
    ValueKind::BlockAddress
  }

  /// Reports whether both handles name the same block address.
  public func is_same(
    self: *BlockAddressValue<'m, 'ctx>,
    other: BlockAddressValue<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns the function that owns the referenced basic block.
  public func function(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> Result<Function<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_block_address_function((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Function::from_raw(raw, (*self).owner, (*self).context))
  }

  /// Returns the referenced basic block.
  public func basic_block(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> Result<BasicBlock<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_block_address_basic_block((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(BasicBlock::from_raw(raw, (*self).owner))
  }

  /// Returns the pointer type of this block address.
  public func value_type(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_value_type((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Returns the text of this block address as LLVM prints it.
  public func print_to_string(
    self: *BlockAddressValue<'m, 'ctx>,
  ) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_print_value_to_string((*self).raw)
  }
}

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Returns the block-address constant for `block` in this function.
  ///
  /// `block` must belong to this function; another function's block returns
  /// `ErrorKind::InvalidArgument` with `basic block does not belong to
  /// function` before LLVM is called.
  public func block_address(
    self: *Function<'m, 'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<BlockAddressValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let owner = self.raw_module();
    if block.raw_owner_module().raw_handle() as usize
      != owner.raw_handle() as usize
    {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "basic block belongs to a different LLVM module",
      ));
    }
    match block.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    // Pin the block before asking LLVM for the block address: LLVM does not
    // track blockaddress uses on the block, so deletion must be rejected from
    // the moment the constant exists.
    match owner.pin_block(block.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_block_address_constant(
      self.raw_handle(),
      block.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let context = self.raw_context_owner();
    BlockAddressValue::from_raw(raw, owner, context)
  }
}

impl<'m, 'ctx> Value<'m, 'ctx> {
  /// Converts this value to a [`BlockAddressValue`] when it is a block address.
  public func to_block_address(
    self: *Value<'m, 'ctx>,
  ) -> Result<BlockAddressValue<'m, 'ctx>, Error> {
    let raw = match (*self).raw_handle() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    BlockAddressValue::from_raw(
      raw,
      self.raw_owner_module(),
      self.raw_context_owner(),
    )
  }
}
