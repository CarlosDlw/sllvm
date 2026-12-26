//! Internal extended terminator builder wrappers.

@cfg(feature("llvm_23_1"))
module ffi;

use error::Error;
use error::ErrorKind;
use std::result::Result;

/// Builds a switch terminator with no cases yet.
internal func raw_build_switch(
  builder: LLVMBuilderRef,
  value: LLVMValueRef,
  default_destination: LLVMBasicBlockRef,
  case_count: usize,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || value.is_null() || default_destination.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if case_count > 4_294_967_295usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many switch cases",
    ));
  }
  // The builder is positioned with a validated integer condition, default
  // block, and case count.
  ensure_built_value(unsafe {
    LLVMBuildSwitch(
      builder,
      value,
      default_destination,
      case_count as c_uint,
    )
  })
}

/// Adds one validated case to a switch instruction.
internal func raw_add_switch_case(
  switch_instruction: LLVMValueRef,
  case_value: LLVMValueRef,
  destination: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if switch_instruction.is_null() || case_value.is_null() || destination.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The switch, constant case value, and destination are live and validated.
  unsafe {
    LLVMAddCase(switch_instruction, case_value, destination);
  }
  Result::Ok(())
}

/// Builds an indirect branch terminator with no destinations yet.
internal func raw_build_indirectbr(
  builder: LLVMBuilderRef,
  address: LLVMValueRef,
  destination_count: usize,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || address.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if destination_count > 4_294_967_295usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many indirect branch destinations",
    ));
  }
  // The builder is positioned with a validated pointer address.
  ensure_built_value(unsafe {
    LLVMBuildIndirectBr(builder, address, destination_count as c_uint)
  })
}

/// Adds one validated destination to an indirect branch.
internal func raw_add_indirect_destination(
  indirect_branch: LLVMValueRef,
  destination: LLVMBasicBlockRef,
) -> Result<(), Error> {
  if indirect_branch.is_null() || destination.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The branch and destination block are live and validated.
  unsafe {
    LLVMAddDestination(indirect_branch, destination);
  }
  Result::Ok(())
}

/// Builds an invoke terminator with validated call arguments and blocks.
internal func raw_build_invoke2(
  builder: LLVMBuilderRef,
  function_type: LLVMTypeRef,
  callee: LLVMValueRef,
  arguments: *raw mut LLVMValueRef,
  argument_count: usize,
  then_block: LLVMBasicBlockRef,
  catch_block: LLVMBasicBlockRef,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || function_type.is_null()
    || callee.is_null()
    || then_block.is_null()
    || catch_block.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if (argument_count != 0usize && arguments.is_null())
    || argument_count > 4_294_967_295usize
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid invoke argument array",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned with validated call arguments and blocks; the
  // name buffer stays alive for the call.
  ensure_built_value(unsafe {
    LLVMBuildInvoke2(
      builder,
      function_type,
      callee,
      arguments,
      argument_count as c_uint,
      then_block,
      catch_block,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds a resume terminator.
internal func raw_build_resume(
  builder: LLVMBuilderRef,
  exception: LLVMValueRef,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || exception.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The builder is positioned and `exception` is a live module value.
  ensure_built_value(unsafe { LLVMBuildResume(builder, exception) })
}

/// Builds a callbr terminator with validated call arguments and blocks.
internal func raw_build_callbr(
  builder: LLVMBuilderRef,
  function_type: LLVMTypeRef,
  callee: LLVMValueRef,
  default_destination: LLVMBasicBlockRef,
  indirect_destinations: *raw mut LLVMBasicBlockRef,
  indirect_destination_count: usize,
  arguments: *raw mut LLVMValueRef,
  argument_count: usize,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null()
    || function_type.is_null()
    || callee.is_null()
    || default_destination.is_null()
  {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if indirect_destination_count == 0usize
    || indirect_destinations.is_null()
    || indirect_destination_count > 4_294_967_295usize
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "callbr requires at least one indirect destination",
    ));
  }
  if (argument_count != 0usize && arguments.is_null())
    || argument_count > 4_294_967_295usize
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "invalid callbr argument array",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let no_bundles = 0usize as *raw mut LLVMOperandBundleRef;
  // The builder is positioned with validated call arguments and blocks; the
  // name buffer stays alive for the call.
  ensure_built_value(unsafe {
    LLVMBuildCallBr(
      builder,
      function_type,
      callee,
      default_destination,
      indirect_destinations,
      indirect_destination_count as c_uint,
      arguments,
      argument_count as c_uint,
      no_bundles,
      0u32,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Builds a landingpad instruction with no clauses yet.
internal func raw_build_landingpad(
  builder: LLVMBuilderRef,
  result_type: LLVMTypeRef,
  clause_count: usize,
  name: *str,
) -> Result<LLVMValueRef, Error> {
  if builder.is_null() || result_type.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  if clause_count > 4_294_967_295usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "too many landingpad clauses",
    ));
  }
  let c_name = match to_c_string(name) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  // The builder is positioned with a validated landingpad result type; the
  // personality operand is deprecated in the C API and stays null.
  ensure_built_value(unsafe {
    LLVMBuildLandingPad(
      builder,
      result_type,
      0usize as LLVMValueRef,
      clause_count as c_uint,
      c_name.as_c_char_ptr(),
    )
  })
}

/// Adds one validated clause to a landingpad instruction.
internal func raw_add_landingpad_clause(
  landing_pad: LLVMValueRef,
  clause_value: LLVMValueRef,
) -> Result<(), Error> {
  if landing_pad.is_null() || clause_value.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  // The landingpad and clause constant are live and validated.
  unsafe {
    LLVMAddClause(landing_pad, clause_value);
  }
  Result::Ok(())
}

/// Sets or clears the cleanup flag on a landingpad instruction.
internal func raw_set_landingpad_cleanup(
  landing_pad: LLVMValueRef,
  cleanup: bool,
) -> Result<(), Error> {
  if landing_pad.is_null() {
    return Result::Err(Error::new(ErrorKind::NullHandle));
  }
  let flag: LLVMBool = if cleanup { 1 } else { 0 };
  // The landingpad instruction is live and validated.
  unsafe {
    LLVMSetCleanup(landing_pad, flag);
  }
  Result::Ok(())
}
