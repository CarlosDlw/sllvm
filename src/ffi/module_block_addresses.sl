//! Internal module block-address reference scanner.
//!
//! LLVM blockaddress constants do not record a use on their target basic block,
//! so deletion safety must inspect constants, instructions, debug records, and
//! metadata imported by parsing, cloning, linking, or any other module source.
//! Traversal is iterative and visited-guarded for cyclic metadata graphs.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::vec::Vec;

/// Converts a live metadata handle into its metadata-as-value wrapper.
func module_block_metadata_value(
  context: LLVMContextRef,
  metadata: LLVMMetadataRef,
) -> Result<LLVMValueRef, Error> {
  if metadata.is_null() {
    return Result::Ok(0usize as LLVMValueRef);
  }
  raw_metadata_as_value(context, metadata)
}

/// Reports whether `target` is referenced by a blockaddress anywhere in
/// `module`, including nested constant expressions, global initializers,
/// aliases, IFunc resolvers, instruction operands, debug records, metadata
/// attachments, and named metadata. The visited sets terminate on cyclic
/// metadata and value graphs.
internal func raw_module_block_has_address(
  module: LLVMModuleRef,
  target: LLVMBasicBlockRef,
) -> Result<bool, Error> {
  if module.is_null() || target.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let context = match raw_module_context(module) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let mut stack = match Vec::<LLVMValueRef>::try_with_capacity(16usize) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  // Global variables: initializers and global-object metadata attachments.
  let mut global = unsafe { LLVMGetFirstGlobal(module) };
  while !global.is_null() {
    let initializer = unsafe { LLVMGetInitializer(global) };
    if !initializer.is_null() {
      stack.push(initializer);
    }
    let entries = match raw_global_metadata_entries(global) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut entry_index = 0usize;
    while entry_index < entries.len() {
      let value = match module_block_metadata_value(
        context,
        entries[entry_index].metadata,
      ) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if !value.is_null() {
        stack.push(value);
      }
      entry_index += 1usize;
    }
    global = unsafe { LLVMGetNextGlobal(global) };
  }
  // Global aliases: aliasees may be nested constant expressions.
  let mut alias = unsafe { LLVMGetFirstGlobalAlias(module) };
  while !alias.is_null() {
    let aliasee = unsafe { LLVMAliasGetAliasee(alias) };
    if !aliasee.is_null() {
      stack.push(aliasee);
    }
    alias = unsafe { LLVMGetNextGlobalAlias(alias) };
  }
  // Global IFuncs: resolver expressions.
  let mut ifunc = unsafe { LLVMGetFirstGlobalIFunc(module) };
  while !ifunc.is_null() {
    let resolver = unsafe { LLVMGetGlobalIFuncResolver(ifunc) };
    if !resolver.is_null() {
      stack.push(resolver);
    }
    ifunc = unsafe { LLVMGetNextGlobalIFunc(ifunc) };
  }
  // Functions: personality, metadata, every instruction, debug location, and
  // debug records.
  let mut function = unsafe { LLVMGetFirstFunction(module) };
  while !function.is_null() {
    let has_personality = unsafe { LLVMHasPersonalityFn(function) };
    if has_personality != 0 {
      let personality = unsafe { LLVMGetPersonalityFn(function) };
      if !personality.is_null() {
        stack.push(personality);
      }
    }
    let function_entries = match raw_global_metadata_entries(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut function_entry = 0usize;
    while function_entry < function_entries.len() {
      let value = match module_block_metadata_value(
        context,
        function_entries[function_entry].metadata,
      ) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if !value.is_null() {
        stack.push(value);
      }
      function_entry += 1usize;
    }
    let mut block = unsafe { LLVMGetFirstBasicBlock(function) };
    while !block.is_null() {
      let mut instruction = unsafe { LLVMGetFirstInstruction(block) };
      while !instruction.is_null() {
        stack.push(instruction);
        let instruction_entries = match raw_instruction_metadata_entries(
          instruction,
        ) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        let mut instruction_entry = 0usize;
        while instruction_entry < instruction_entries.len() {
          let value = match module_block_metadata_value(
            context,
            instruction_entries[instruction_entry].metadata,
          ) {
            Result::Ok(item) => item,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          if !value.is_null() {
            stack.push(value);
          }
          instruction_entry += 1usize;
        }
        let debug_location = unsafe { LLVMInstructionGetDebugLoc(instruction) };
        let location_value = match module_block_metadata_value(
          context,
          debug_location,
        ) {
          Result::Ok(item) => item,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        if !location_value.is_null() {
          stack.push(location_value);
        }
        let mut record = unsafe { LLVMGetFirstDbgRecord(instruction) };
        while !record.is_null() {
          let record_kind = unsafe { LLVMDbgRecordGetKind(record) } as u32;
          let record_location = unsafe { LLVMDbgRecordGetDebugLoc(record) };
          let record_location_value = match module_block_metadata_value(
            context,
            record_location,
          ) {
            Result::Ok(item) => item,
            Result::Err(error) => {
              return Result::Err(error);
            }
          };
          if !record_location_value.is_null() {
            stack.push(record_location_value);
          }
          if record_kind != 0u32 {
            let record_value = unsafe {
              LLVMDbgVariableRecordGetValue(record, 0u32)
            };
            if !record_value.is_null() {
              stack.push(record_value);
            }
            let variable = unsafe {
              LLVMDbgVariableRecordGetVariable(record)
            };
            let variable_value = match module_block_metadata_value(
              context,
              variable,
            ) {
              Result::Ok(item) => item,
              Result::Err(error) => {
                return Result::Err(error);
              }
            };
            if !variable_value.is_null() {
              stack.push(variable_value);
            }
            let expression = unsafe {
              LLVMDbgVariableRecordGetExpression(record)
            };
            let expression_value = match module_block_metadata_value(
              context,
              expression,
            ) {
              Result::Ok(item) => item,
              Result::Err(error) => {
                return Result::Err(error);
              }
            };
            if !expression_value.is_null() {
              stack.push(expression_value);
            }
          }
          record = unsafe { LLVMGetNextDbgRecord(record) };
        }
        instruction = unsafe { LLVMGetNextInstruction(instruction) };
      }
      block = unsafe { LLVMGetNextBasicBlock(block) };
    }
    function = unsafe { LLVMGetNextFunction(function) };
  }
  // Named metadata: module flags, debug information, and custom nodes.
  let mut named = unsafe { LLVMGetFirstNamedMetadata(module) };
  while !named.is_null() {
    let operands = match raw_named_metadata_node_operands(module, named) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let mut named_index = 0usize;
    while named_index < operands.len() {
      let value = match module_block_metadata_value(
        context,
        operands[named_index],
      ) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      if !value.is_null() {
        stack.push(value);
      }
      named_index += 1usize;
    }
    named = unsafe { LLVMGetNextNamedMetadata(named) };
  }
  let mut visited_values = match Vec::<usize>::try_with_capacity(16usize) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut visited_metadata = match Vec::<usize>::try_with_capacity(16usize) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut position = 0usize;
  while position < stack.len() {
    let value = stack[position];
    position += 1usize;
    if value.is_null() {
      continue;
    }
    let kind = match raw_value_kind(value) {
      Result::Ok(code) => code,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if kind == VALUE_KIND_BLOCK_ADDRESS {
      let address_block = unsafe { LLVMGetBlockAddressBasicBlock(value) };
      if address_block as usize == target as usize {
        return Result::Ok(true);
      }
      continue;
    }
    if kind == VALUE_KIND_METADATA_AS_VALUE {
      let metadata = unsafe { LLVMValueAsMetadata(value) };
      if metadata.is_null() {
        continue;
      }
      let identity = metadata as usize;
      let mut already_seen = false;
      let mut metadata_index = 0usize;
      while metadata_index < visited_metadata.len() {
        if visited_metadata[metadata_index] == identity {
          already_seen = true;
        }
        metadata_index += 1usize;
      }
      if already_seen {
        continue;
      }
      visited_metadata.push(identity);
      let node = unsafe { LLVMIsAMDNode(value) };
      if node.is_null() {
        continue;
      }
      let count = unsafe { LLVMGetMDNodeNumOperands(value) } as usize;
      if count == 0usize {
        continue;
      }
      let mut operands = match Vec::<LLVMValueRef>::try_with_capacity(count) {
        Result::Ok(item) => item,
        Result::Err(_) => {
          return Result::Err(Error::new(ErrorKind::AllocationFailed));
        }
      };
      let mut fill = 0usize;
      while fill < count {
        operands.push(0usize as LLVMValueRef);
        fill += 1usize;
      }
      unsafe {
        LLVMGetMDNodeOperands(
          value,
          operands.as_mut_ptr() as *raw mut LLVMValueRef,
        );
      }
      let mut operand_index = 0usize;
      while operand_index < count {
        if !operands[operand_index].is_null() {
          stack.push(operands[operand_index]);
        }
        operand_index += 1usize;
      }
      continue;
    }
    let identity = value as usize;
    let mut already_seen = false;
    let mut value_index = 0usize;
    while value_index < visited_values.len() {
      if visited_values[value_index] == identity {
        already_seen = true;
      }
      value_index += 1usize;
    }
    if already_seen {
      continue;
    }
    visited_values.push(identity);
    let has_operands = kind == VALUE_KIND_CONSTANT_EXPR
      || kind == VALUE_KIND_CONSTANT_ARRAY
      || kind == VALUE_KIND_CONSTANT_STRUCT
      || kind == VALUE_KIND_CONSTANT_VECTOR
      || kind == VALUE_KIND_INSTRUCTION;
    if !has_operands {
      continue;
    }
    let count = unsafe { LLVMGetNumOperands(value) };
    if count <= 0 {
      continue;
    }
    let operand_count = count as usize;
    let mut operand_index = 0usize;
    while operand_index < operand_count {
      let operand = unsafe {
        LLVMGetOperand(value, operand_index as c_uint)
      };
      if !operand.is_null() {
        stack.push(operand);
      }
      operand_index += 1usize;
    }
  }
  Result::Ok(false)
}
