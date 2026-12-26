//! LLVM basic blocks owned by a function in a [`Module`].
//!
//! [`BasicBlock`] is a `Copy` borrowed handle tied to the module region. LLVM
//! owns the block storage; this handle never disposes an LLVM object. Dropping
//! the module while a block handle is live is a compile error.

module blocks;

use functions::Function;
use modules::Module;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::string::String;
use values::Value;

/// A borrowed handle to a basic block in a function.
///
/// The handle is `Copy`; the module owns the LLVM function and basic block,
/// and the context borrow in [`Function`] keeps the storage alive.
public struct BasicBlock<'m, 'ctx> {
  raw: ffi::LLVMBasicBlockRef,
  owner: *'m Module<'ctx>,
  epoch: u64,
}

impl<'m, 'ctx> Copy for BasicBlock<'m, 'ctx> {}

impl<'m, 'ctx> Clone for BasicBlock<'m, 'ctx> {
  func clone(self: *BasicBlock<'m, 'ctx>) -> BasicBlock<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> BasicBlock<'m, 'ctx> {
  /// Wraps a live LLVM basic-block handle owned by `owner`.
  internal func from_raw(
    raw: ffi::LLVMBasicBlockRef,
    owner: *'m Module<'ctx>,
  ) -> BasicBlock<'m, 'ctx> {
    BasicBlock {
      raw: raw,
      owner: owner,
      epoch: owner.block_epoch(),
    }
  }

  /// Rejects a handle whose backing block was deleted.
  internal func ensure_current(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.block_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "basic block is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM basic-block handle for internal operations.
  internal func raw_handle(self: *BasicBlock<'m, 'ctx>) -> ffi::LLVMBasicBlockRef {
    (*self).raw
  }

  /// Returns the module that owns this basic block.
  internal func raw_owner_module(
    self: *BasicBlock<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns this block as a generic [`Value`] handle.
  public func to_value(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_block_value((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Value::from_raw(raw, (*self).owner, (*self).owner.raw_context_owner())
  }

  /// Returns the block name as an owned `String`.
  ///
  /// An unnamed block returns an empty string.
  public func name(self: *BasicBlock<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_basic_block_name((*self).raw)
  }

  /// Replaces the block name with `name`.
  ///
  /// An interior zero byte returns `ErrorKind::NulInString` before LLVM is
  /// called; an empty string clears the name. LLVM assigns numeric suffixes
  /// when names collide within a function.
  public func set_name(
    self: *BasicBlock<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_basic_block_name((*self).raw, name)
  }

  /// Reports whether both handles name the same LLVM basic block.
  public func is_same(
    self: *BasicBlock<'m, 'ctx>,
    other: BasicBlock<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Returns the number of basic blocks in this function.
  ///
  /// A declaration has zero basic blocks. Infallible accessor: a stale handle
  /// panics before LLVM is called.
  public func basic_block_count(self: *Function<'m, 'ctx>) -> usize {
    self.ensure_current_or_panic();
    ffi::raw_basic_block_count((*self).raw_handle())
  }

  /// Appends a new basic block named `name` to this function.
  ///
  /// An interior zero byte in `name` returns `ErrorKind::NulInString` before
  /// LLVM is called; an empty name creates an unnamed block. Duplicate names
  /// receive a numeric suffix from LLVM. The first appended block makes the
  /// function a definition and is its entry block.
  public func append_basic_block(
    self: *Function<'m, 'ctx>,
    name: *str,
  ) -> Result<BasicBlock<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_append_basic_block(
      (*self).raw_context(),
      (*self).raw_handle(),
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(BasicBlock::from_raw(raw, (*self).raw_module()))
  }

  /// Returns the entry basic block, or `Option::None` when this function is a
  /// declaration.
  public func entry_block(
    self: *Function<'m, 'ctx>,
  ) -> Option<BasicBlock<'m, 'ctx>> {
    self.ensure_current_or_panic();
    let raw = ffi::raw_first_basic_block((*self).raw_handle());
    if raw.is_null() {
      return Option::None;
    }
    Option::Some(BasicBlock::from_raw(raw, (*self).raw_module()))
  }

  /// Returns the last basic block, or `Option::None` when this function is a
  /// declaration.
  public func last_basic_block(
    self: *Function<'m, 'ctx>,
  ) -> Option<BasicBlock<'m, 'ctx>> {
    self.ensure_current_or_panic();
    let raw = ffi::raw_last_basic_block((*self).raw_handle());
    if raw.is_null() {
      return Option::None;
    }
    Option::Some(BasicBlock::from_raw(raw, (*self).raw_module()))
  }

  /// Returns the basic block at `index`, or `Option::None` when out of range.
  public func basic_block_at(
    self: *Function<'m, 'ctx>,
    index: usize,
  ) -> Option<BasicBlock<'m, 'ctx>> {
    self.ensure_current_or_panic();
    let raw = ffi::raw_basic_block_at((*self).raw_handle(), index);
    if raw.is_null() {
      return Option::None;
    }
    Option::Some(BasicBlock::from_raw(raw, (*self).raw_module()))
  }

  /// Looks up a basic block by exact name in this function.
  ///
  /// A missing block returns `Option::None`; an interior zero byte in `name`
  /// returns `ErrorKind::NulInString`.
  public func named_basic_block(
    self: *Function<'m, 'ctx>,
    name: *str,
  ) -> Result<Option<BasicBlock<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_find_basic_block((*self).raw_handle(), name) {
      Result::Ok(Option::Some(raw)) => {
        Result::Ok(Option::Some(BasicBlock::from_raw(raw, (*self).raw_module())))
      }
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Err(error) => Result::Err(error),
    }
  }
}
