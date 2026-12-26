//! Basic-block insertion, movement, and validated deletion.
//!
//! Deletion is atomic from the public API: it rejects blocks with external
//! uses or a block-address constant before LLVM frees the block, then advances
//! the module epochs so every stale block and instruction handle is rejected.

module blocks;

use functions::Function;
use error::Error;
use error::ErrorKind;
use std::result::Result;

func ensure_block_in_function<'m, 'ctx>(
  function: *Function<'m, 'ctx>,
  block: BasicBlock<'m, 'ctx>,
) -> Result<(), Error> {
  match (*function).ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  if block.raw_owner_module().raw_handle() as usize
    != function.raw_module().raw_handle() as usize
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
  let parent = match ffi::raw_block_parent_function(block.raw_handle()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if parent as usize != function.raw_handle() as usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "basic block does not belong to function",
    ));
  }
  Result::Ok(())
}

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Inserts a new basic block named `name` immediately before `before`.
  ///
  /// A block from another module returns `ErrorKind::WrongOwner`; a stale
  /// block returns `ErrorKind::InvalidArgument` with
  /// `basic block is no longer valid`; a block in another function returns
  /// `ErrorKind::InvalidArgument` with `basic block does not belong to
  /// function`. An interior zero byte in `name` returns
  /// `ErrorKind::NulInString`.
  public func insert_basic_block_before(
    self: *Function<'m, 'ctx>,
    before: BasicBlock<'m, 'ctx>,
    name: *str,
  ) -> Result<BasicBlock<'m, 'ctx>, Error> {
    match ensure_block_in_function(self, before) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_insert_basic_block_before(
      self.raw_context(),
      before.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(BasicBlock::from_raw(raw, self.raw_module()))
  }

  /// Inserts a new basic block named `name` immediately after `after`.
  ///
  /// Validation matches `insert_basic_block_before`. Inserting after the last
  /// block appends the new block to the function.
  public func insert_basic_block_after(
    self: *Function<'m, 'ctx>,
    after: BasicBlock<'m, 'ctx>,
    name: *str,
  ) -> Result<BasicBlock<'m, 'ctx>, Error> {
    match ensure_block_in_function(self, after) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_insert_basic_block_after(
      self.raw_context(),
      after.raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(BasicBlock::from_raw(raw, self.raw_module()))
  }

  /// Moves `block` immediately before `position` in this function.
  ///
  /// Both blocks must belong to this function and be current; a stale block or
  /// a block from another function returns a typed error before LLVM is
  /// called. Moving a block before itself is a no-op.
  public func move_basic_block_before(
    self: *Function<'m, 'ctx>,
    block: BasicBlock<'m, 'ctx>,
    position: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    match ensure_block_in_function(self, block) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ensure_block_in_function(self, position) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if block.raw_handle() as usize == position.raw_handle() as usize {
      return Result::Ok(());
    }
    ffi::raw_move_basic_block_before(block.raw_handle(), position.raw_handle())
  }

  /// Moves `block` immediately after `position` in this function.
  ///
  /// Validation matches `move_basic_block_before`.
  public func move_basic_block_after(
    self: *Function<'m, 'ctx>,
    block: BasicBlock<'m, 'ctx>,
    position: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    match ensure_block_in_function(self, block) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ensure_block_in_function(self, position) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if block.raw_handle() as usize == position.raw_handle() as usize {
      return Result::Ok(());
    }
    ffi::raw_move_basic_block_after(block.raw_handle(), position.raw_handle())
  }

  /// Deletes `block` from this function and frees its instructions.
  ///
  /// The block must belong to this function and be current. A block referenced
  /// by a block-address constant anywhere in the module returns
  /// `ErrorKind::InvalidArgument` with `basic block has a block address`; a
  /// block or instruction value used outside the block returns
  /// `ErrorKind::InvalidArgument` with `basic block is still used`. Both checks
  /// cover parsed, cloned, and linked modules and run before LLVM is called, so
  /// a rejected deletion leaves the function unchanged. On success every
  /// existing block and instruction handle becomes stale and is rejected by
  /// the epoch checks. Deleting the sole block leaves a function declaration.
  public func delete_basic_block(
    self: *Function<'m, 'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    match ensure_block_in_function(self, block) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let module = self.raw_module();
    if module.block_is_pinned(block.raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "basic block has a block address",
      ));
    }
    match ffi::raw_module_block_has_address(
      module.raw_handle(),
      block.raw_handle(),
    ) {
      Result::Ok(true) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "basic block has a block address",
        ));
      }
      Result::Ok(false) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_block_has_external_uses(block.raw_handle()) {
      Result::Ok(true) => {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "basic block is still used",
        ));
      }
      Result::Ok(false) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_delete_basic_block(block.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    module.bump_block_epoch();
    module.bump_instruction_epoch();
    Result::Ok(())
  }
}
