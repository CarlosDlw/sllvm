//! LLVM instruction builder bound to one module.
//!
//! [`Builder`] owns LLVM's builder object and borrows the module it edits.
//! Dropping or mutably borrowing the module while a builder is live is a
//! compile error. Insertion points, ownership, operand types, memory/atomic
//! options, GEP shapes, aggregate indices, call signatures, and terminator
//! rules are validated before LLVM is called; every public signature uses only
//! safe Seal types.

module builder;

use blocks::BasicBlock;
use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use values::InstructionValue;

/// An owning LLVM instruction builder associated with one module and context.
///
/// The builder disposes its LLVM builder exactly once on drop. Its module
/// borrow keeps the edited module alive and prevents mutable module metadata
/// changes while the builder or any handle derived from it is live.
public struct Builder<'m, 'ctx> {
  raw: ffi::LLVMBuilderRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  at_end: bool,
  positioned: bool,
  position_epoch: u64,
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Creates an unpositioned builder for `module`.
  ///
  /// A position must be set with `position_at_end` or `position_before` before
  /// any instruction is built. Creation failure returns
  /// `ErrorKind::AllocationFailed`.
  public func new(
    module: *'m Module<'ctx>,
  ) -> Result<Builder<'m, 'ctx>, Error> {
    let raw = match ffi::raw_create_builder(module.raw_context()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Builder {
      raw: raw,
      owner: module,
      context: (*module).owner,
      at_end: false,
      positioned: false,
      position_epoch: 0u64,
    })
  }

  /// Returns the private LLVM builder handle for internal builder operations.
  internal func raw_handle(self: *Builder<'m, 'ctx>) -> ffi::LLVMBuilderRef {
    (*self).raw
  }

  /// Returns the module that owns this builder.
  internal func raw_module_owner(
    self: *Builder<'m, 'ctx>,
  ) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the private LLVM context handle of the owning module.
  internal func raw_context_handle(
    self: *Builder<'m, 'ctx>,
  ) -> ffi::LLVMContextRef {
    (*self).context.raw_handle()
  }

  /// Returns the owning context.
  public func context<'b>(self: *'b Builder<'m, 'ctx>) -> *'ctx Context {
    (*self).context
  }

  /// Rejects a builder whose insertion position was invalidated by deletion.
  internal func validate_position(
    self: *Builder<'m, 'ctx>,
  ) -> Result<(), Error> {
    if !(*self).positioned {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "builder has no insertion position",
      ));
    }
    let current: u64 = if (*self).at_end {
      (*self).owner.block_epoch()
    } else {
      (*self).owner.instruction_epoch()
    };
    if current != (*self).position_epoch {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "builder insertion position is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the current insertion block, or `Option::None` when unpositioned.
  ///
  /// A position invalidated by deleting its block or instruction returns
  /// `ErrorKind::InvalidArgument` with
  /// `builder insertion position is no longer valid`.
  public func insertion_block<'b>(
    self: *'b Builder<'m, 'ctx>,
  ) -> Result<Option<BasicBlock<'m, 'ctx>>, Error> {
    if !(*self).positioned {
      return Result::Ok(Option::None);
    }
    match self.validate_position() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = ffi::raw_builder_insert_block((*self).raw);
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    Result::Ok(Option::Some(BasicBlock::from_raw(raw, (*self).owner)))
  }

  /// Positions the builder at the end of `block`.
  ///
  /// A block from another module returns `ErrorKind::WrongOwner` with
  /// `basic block belongs to a different LLVM module`. A block that already
  /// has a terminator returns `ErrorKind::InvalidArgument` with
  /// `basic block already has a terminator`; use `position_before` to insert
  /// before an existing instruction. On error the previous position stays
  /// unchanged.
  public func position_at_end(
    self: *mut Builder<'m, 'ctx>,
    block: BasicBlock<'m, 'ctx>,
  ) -> Result<(), Error> {
    if !same_module((*self).owner.raw_handle(), block.raw_owner_module().raw_handle()) {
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
    if ffi::raw_block_has_terminator(block.raw_handle()) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "basic block already has a terminator",
      ));
    }
    match ffi::raw_position_builder_at_end((*self).raw, block.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).at_end = true;
    (*self).positioned = true;
    (*self).position_epoch = (*self).owner.block_epoch();
    Result::Ok(())
  }

  /// Positions the builder immediately before `instruction`.
  ///
  /// An instruction from another module returns `ErrorKind::WrongOwner` with
  /// `instruction belongs to a different LLVM module`. An instruction not
  /// attached to a basic block returns `ErrorKind::InvalidArgument` with
  /// `instruction is not attached to a basic block`. On error the previous
  /// position stays unchanged.
  public func position_before(
    self: *mut Builder<'m, 'ctx>,
    instruction: InstructionValue<'m, 'ctx>,
  ) -> Result<(), Error> {
    if !same_module(
      (*self).owner.raw_handle(),
      instruction.raw_owner_module().raw_handle(),
    ) {
      return Result::Err(Error::with_message(
        ErrorKind::WrongOwner,
        "instruction belongs to a different LLVM module",
      ));
    }
    match instruction.ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_instruction_parent(instruction.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    match ffi::raw_position_builder_before((*self).raw, instruction.raw_handle()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).at_end = false;
    (*self).positioned = true;
    (*self).position_epoch = (*self).owner.instruction_epoch();
    Result::Ok(())
  }

  /// Clears the insertion position.
  ///
  /// Building an instruction before positioning again returns
  /// `ErrorKind::InvalidArgument` with `builder has no insertion position`.
  /// Clearing an already clear position is valid.
  public func clear_insertion_point(
    self: *mut Builder<'m, 'ctx>,
  ) -> Result<(), Error> {
    match ffi::raw_clear_insertion_position((*self).raw) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    (*self).at_end = false;
    (*self).positioned = false;
    (*self).position_epoch = 0u64;
    Result::Ok(())
  }
}

impl<'m, 'ctx> Drop for Builder<'m, 'ctx> {
  func drop(self: *mut Builder<'m, 'ctx>) {
    if (*self).raw.is_null() {
      return;
    }
    ffi::raw_dispose_builder((*self).raw);
    (*self).raw = 0usize as ffi::LLVMBuilderRef;
  }
}

/// Compares two module handles by identity.
func same_module(first: ffi::LLVMModuleRef, second: ffi::LLVMModuleRef) -> bool {
  first as usize == second as usize
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Requires a live insertion block and, when the builder is positioned at
  /// the end, rejects a block that already has a terminator.
  internal func ensure_insertable(
    self: *Builder<'m, 'ctx>,
  ) -> Result<(), Error> {
    match self.validate_position() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let block = ffi::raw_builder_insert_block((*self).raw);
    if block.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "builder has no insertion position",
      ));
    }
    if (*self).at_end && ffi::raw_block_has_terminator(block) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "basic block already has a terminator",
      ));
    }
    Result::Ok(())
  }

  /// Requires a live insertion block that does not already have a terminator.
  internal func ensure_terminator_position(
    self: *Builder<'m, 'ctx>,
  ) -> Result<ffi::LLVMBasicBlockRef, Error> {
    match self.validate_position() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let block = ffi::raw_builder_insert_block((*self).raw);
    if block.is_null() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "builder has no insertion position",
      ));
    }
    if ffi::raw_block_has_terminator(block) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "basic block already has a terminator",
      ));
    }
    Result::Ok(block)
  }
}
