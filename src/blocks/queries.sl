//! Basic-block neighbor, terminator, instruction, and predecessor queries.

module blocks;

use functions::Function;
use error::Error;
use std::result::Result;
use values::InstructionValue;

impl<'m, 'ctx> BasicBlock<'m, 'ctx> {
  /// Returns the function that owns this block.
  public func function(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<Function<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_block_parent_function((*self).raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let module = (*self).raw_owner_module();
    Result::Ok(Function::from_raw(
      raw,
      module,
      module.raw_context_owner(),
    ))
  }

  /// Returns the next block in the owning function, or `Option::None` at the
  /// end.
  public func next_block(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<Option<BasicBlock<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = ffi::raw_next_basic_block((*self).raw_handle());
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    Result::Ok(Option::Some(BasicBlock::from_raw(
      raw,
      (*self).raw_owner_module(),
    )))
  }

  /// Returns the previous block in the owning function, or `Option::None` at
  /// the start.
  public func previous_block(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<Option<BasicBlock<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = ffi::raw_previous_basic_block((*self).raw_handle());
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    Result::Ok(Option::Some(BasicBlock::from_raw(
      raw,
      (*self).raw_owner_module(),
    )))
  }

  /// Returns the terminator instruction of this block, or `Option::None`.
  public func terminator(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<Option<InstructionValue<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_block_terminator((*self).raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        let module = (*self).raw_owner_module();
        match InstructionValue::from_raw(
          value,
          module,
          module.raw_context_owner(),
        ) {
          Result::Ok(instruction) => Result::Ok(Option::Some(instruction)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Returns the number of instructions in this block.
  public func instruction_count(self: *BasicBlock<'m, 'ctx>) -> Result<usize, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Result::Ok(ffi::raw_instruction_count((*self).raw_handle()))
  }

  /// Returns the first instruction of this block, or `Option::None`.
  public func first_instruction(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<Option<InstructionValue<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = ffi::raw_first_instruction((*self).raw_handle());
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    let module = (*self).raw_owner_module();
    match InstructionValue::from_raw(raw, module, module.raw_context_owner()) {
      Result::Ok(instruction) => Result::Ok(Option::Some(instruction)),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the last instruction of this block, or `Option::None`.
  public func last_instruction(
    self: *BasicBlock<'m, 'ctx>,
  ) -> Result<Option<InstructionValue<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = ffi::raw_last_instruction((*self).raw_handle());
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    let module = (*self).raw_owner_module();
    match InstructionValue::from_raw(raw, module, module.raw_context_owner()) {
      Result::Ok(instruction) => Result::Ok(Option::Some(instruction)),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Returns the instruction at `index`, or `Option::None` when out of range.
  public func instruction_at(
    self: *BasicBlock<'m, 'ctx>,
    index: usize,
  ) -> Result<Option<InstructionValue<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = ffi::raw_instruction_at((*self).raw_handle(), index);
    if raw.is_null() {
      return Result::Ok(Option::None);
    }
    let module = (*self).raw_owner_module();
    match InstructionValue::from_raw(raw, module, module.raw_context_owner()) {
      Result::Ok(instruction) => Result::Ok(Option::Some(instruction)),
      Result::Err(error) => Result::Err(error),
    }
  }

  /// Counts the control-flow edges from this function's blocks to this block.
  ///
  /// Each terminator successor equal to this block counts as one predecessor
  /// edge, matching LLVM's predecessor iteration.
  public func predecessor_count(self: *BasicBlock<'m, 'ctx>) -> Result<usize, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let target = (*self).raw_handle() as usize;
    let function = match ffi::raw_block_parent_function((*self).raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut count = 0usize;
    let mut block = ffi::raw_first_basic_block(function);
    // All blocks and terminators belong to the live function.
    while !block.is_null() {
      let terminator = match ffi::raw_block_terminator(block) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      match terminator {
        Option::Some(instruction) => {
          let successors = match ffi::raw_terminator_successor_count(instruction) {
            Result::Ok(value) => value,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          let mut index = 0usize;
          while index < successors {
            let successor = match ffi::raw_terminator_successor(instruction, index) {
              Result::Ok(value) => value,
              Result::Err(error) => {
                return Result::Err(error);
              }
            };
            if successor as usize == target {
              count += 1usize;
            }
            index += 1usize;
          }
        }
        Option::None => {}
      }
      block = ffi::raw_next_basic_block(block);
    }
    Result::Ok(count)
  }

  /// Returns predecessor edge `index`, or `Option::None` when out of range.
  public func predecessor_at(
    self: *BasicBlock<'m, 'ctx>,
    index: usize,
  ) -> Result<Option<BasicBlock<'m, 'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let target = (*self).raw_handle() as usize;
    let function = match ffi::raw_block_parent_function((*self).raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut position = 0usize;
    let mut block = ffi::raw_first_basic_block(function);
    // All blocks and terminators belong to the live function.
    while !block.is_null() {
      let terminator = match ffi::raw_block_terminator(block) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      match terminator {
        Option::Some(instruction) => {
          let successors = match ffi::raw_terminator_successor_count(instruction) {
            Result::Ok(value) => value,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          let mut successor_index = 0usize;
          while successor_index < successors {
            let successor = match ffi::raw_terminator_successor(
              instruction,
              successor_index,
            ) {
              Result::Ok(value) => value,
              Result::Err(error) => {
                return Result::Err(error);
              }
            };
            if successor as usize == target {
              if position == index {
                return Result::Ok(Option::Some(BasicBlock::from_raw(
                  block,
                  (*self).raw_owner_module(),
                )));
              }
              position += 1usize;
            }
            successor_index += 1usize;
          }
        }
        Option::None => {}
      }
      block = ffi::raw_next_basic_block(block);
    }
    Result::Ok(Option::None)
  }
}
