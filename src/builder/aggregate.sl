//! Aggregate, vector, selection, and PHI builders for [`Builder`].
//!
//! Types, aggregate indices, vector shapes, and mask types are validated
//! before LLVM is called.

module builder;

use error::Error;
use error::ErrorKind;
use std::result::Result;
use types::Type;
use values::InstructionValue;
use values::Value;

func require_select_value_type(
  value_type: ffi::LLVMTypeRef,
) -> Result<(), Error> {
  if !ffi::type_is_valid_function_return(value_type)
    || ffi::type_is_void(value_type)
  {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "select values must be first-class non-void values",
    ));
  }
  Result::Ok(())
}

func is_i1_vector(ty: ffi::LLVMTypeRef) -> bool {
  if !ffi::type_is_vector(ty) {
    return false;
  }
  let element = match ffi::raw_element_type(ty) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return false;
    }
  };
  ffi::type_is_i1(element)
}

func require_aggregate_element(
  aggregate_type: ffi::LLVMTypeRef,
  index: u32,
) -> Result<ffi::LLVMTypeRef, Error> {
  let kind = ffi::type_kind(aggregate_type);
  if kind == KIND_STRUCT {
    let count = match ffi::raw_struct_element_count(aggregate_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index as usize >= count {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "aggregate index is out of range",
      ));
    }
    return ffi::raw_struct_element_type(aggregate_type, index as usize);
  }
  if kind == KIND_ARRAY {
    let count = match ffi::raw_array_length(aggregate_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if index as u64 >= count {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "aggregate index is out of range",
      ));
    }
    return ffi::raw_element_type(aggregate_type);
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "aggregate operand must be a struct or array",
  ))
}

impl<'m, 'ctx> Builder<'m, 'ctx> {
  /// Builds an empty PHI node of `result_type`.
  ///
  /// The type must be a sized first-class type in the builder's context.
  /// Incoming entries are added with
  /// [`InstructionValue::add_phi_incoming`](crate::values::InstructionValue::add_phi_incoming).
  public func build_phi<'b>(
    self: *'b Builder<'m, 'ctx>,
    result_type: Type<'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match require_sized_type(
      self,
      result_type,
      "phi type must be a sized first-class type",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_phi(self.raw_handle(), raw_type, name) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `select` instruction.
  ///
  /// The condition must be `i1` or a vector of `i1`. The two values must have
  /// the same first-class non-void type. When the condition is a vector, the
  /// values must be vectors with the same shape.
  public func build_select<'b>(
    self: *'b Builder<'m, 'ctx>,
    condition: Value<'m, 'ctx>,
    then_value: Value<'m, 'ctx>,
    else_value: Value<'m, 'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let condition_operand = match require_value_operand(self, condition) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_i1(condition_operand.1)
      && !is_i1_vector(condition_operand.1)
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "select condition must be i1 or a vector of i1",
      ));
    }
    let then_operand = match require_value_operand(self, then_value) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let else_operand = match require_value_operand(self, else_value) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match require_select_value_type(then_operand.1) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    if then_operand.1 as usize != else_operand.1 as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "select values must have the same type",
      ));
    }
    if ffi::type_is_vector(condition_operand.1) {
      if !ffi::type_is_vector(then_operand.1)
        || !ffi::vector_shapes_match(condition_operand.1, then_operand.1)
      {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "select condition vector shape must match value shape",
        ));
      }
    }
    let raw = match ffi::raw_build_select(
      self.raw_handle(),
      condition_operand.0,
      then_operand.0,
      else_operand.0,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `va_arg` instruction reading `result_type` from `list`.
  ///
  /// `list` must be a scalar pointer value and `result_type` must be a sized
  /// first-class type in the builder's context.
  public func build_va_arg<'b>(
    self: *'b Builder<'m, 'ctx>,
    list: Value<'m, 'ctx>,
    result_type: Type<'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_list = match require_scalar_pointer_operand(
      self,
      list,
      "va_arg list must be a pointer value",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw_type = match require_sized_type(
      self,
      result_type,
      "va_arg type must be a sized first-class type",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let block = ffi::raw_builder_insert_block(self.raw_handle());
    let function = match ffi::raw_block_parent_function(block) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let function_type = match ffi::raw_function_type_of(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let is_vararg = match ffi::raw_function_type_is_vararg(function_type) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !is_vararg {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "va_arg requires a variadic function",
      ));
    }
    let raw = match ffi::raw_build_va_arg(
      self.raw_handle(),
      raw_list,
      raw_type,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `extractelement` instruction.
  ///
  /// `vector` must be a vector value and `index` must be a scalar integer.
  public func build_extract_element<'b>(
    self: *'b Builder<'m, 'ctx>,
    vector: Value<'m, 'ctx>,
    index: Value<'m, 'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let vector_operand = match require_value_operand(self, vector) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_vector(vector_operand.1) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "extractelement operand must be a vector",
      ));
    }
    let index_operand = match require_integer_operand(
      self,
      index,
      "extractelement index must be a scalar integer",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_extract_element(
      self.raw_handle(),
      vector_operand.0,
      index_operand.0,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `insertelement` instruction.
  ///
  /// `vector` must be a vector value, `element` must have its element type,
  /// and `index` must be a scalar integer.
  public func build_insert_element<'b>(
    self: *'b Builder<'m, 'ctx>,
    vector: Value<'m, 'ctx>,
    element: Value<'m, 'ctx>,
    index: Value<'m, 'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let vector_operand = match require_value_operand(self, vector) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_vector(vector_operand.1) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "insertelement operand must be a vector",
      ));
    }
    let element_type = match ffi::raw_element_type(vector_operand.1) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let element_operand = match require_value_operand(self, element) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if element_type as usize != element_operand.1 as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "insertelement element type does not match vector element type",
      ));
    }
    let index_operand = match require_integer_operand(
      self,
      index,
      "insertelement index must be a scalar integer",
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_build_insert_element(
      self.raw_handle(),
      vector_operand.0,
      element_operand.0,
      index_operand.0,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds a `shufflevector` instruction.
  ///
  /// The two vectors must have the same vector type. `mask` must be a
  /// constant i32 vector whose scalability matches the inputs.
  public func build_shuffle_vector<'b>(
    self: *'b Builder<'m, 'ctx>,
    vector_a: Value<'m, 'ctx>,
    vector_b: Value<'m, 'ctx>,
    mask: Value<'m, 'ctx>,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let operand_a = match require_value_operand(self, vector_a) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_vector(operand_a.1) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "shufflevector operands must be vectors",
      ));
    }
    let operand_b = match require_value_operand(self, vector_b) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if operand_a.1 as usize != operand_b.1 as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "shufflevector operands must have the same vector type",
      ));
    }
    let mask_operand = match require_value_operand(self, mask) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_vector(mask_operand.1) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "shufflevector mask must be a constant i32 vector",
      ));
    }
    let mask_element = match ffi::raw_element_type(mask_operand.1) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if !ffi::type_is_integer(mask_element) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "shufflevector mask must be a constant i32 vector",
      ));
    }
    let mask_width = match ffi::raw_integer_bit_width(mask_element) {
      Result::Ok(bits) => bits,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if mask_width != 32u32 || !ffi::raw_value_is_constant(mask_operand.0) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "shufflevector mask must be a constant i32 vector",
      ));
    }
    if ffi::type_is_scalable_vector_type(operand_a.1)
      != ffi::type_is_scalable_vector_type(mask_operand.1)
    {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "shufflevector mask scalability must match the operands",
      ));
    }
    let raw = match ffi::raw_build_shuffle_vector(
      self.raw_handle(),
      operand_a.0,
      operand_b.0,
      mask_operand.0,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `extractvalue` instruction.
  ///
  /// `aggregate` must be a struct or array value and `index` must be in range
  /// for its first-level element count.
  public func build_extract_value<'b>(
    self: *'b Builder<'m, 'ctx>,
    aggregate: Value<'m, 'ctx>,
    index: u32,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let operand = match require_value_operand(self, aggregate) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match require_aggregate_element(operand.1, index) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_build_extract_value(
      self.raw_handle(),
      operand.0,
      index,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }

  /// Builds an `insertvalue` instruction.
  ///
  /// `aggregate` must be a struct or array value, `index` must be in range,
  /// and `element` must match the indexed element type.
  public func build_insert_value<'b>(
    self: *'b Builder<'m, 'ctx>,
    aggregate: Value<'m, 'ctx>,
    element: Value<'m, 'ctx>,
    index: u32,
    name: *str,
  ) -> Result<InstructionValue<'m, 'ctx>, Error> {
    match self.ensure_insertable() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let aggregate_operand = match require_value_operand(self, aggregate) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let element_type = match require_aggregate_element(aggregate_operand.1, index) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let element_operand = match require_value_operand(self, element) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if element_type as usize != element_operand.1 as usize {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "insertvalue element type does not match aggregate element type",
      ));
    }
    let raw = match ffi::raw_build_insert_value(
      self.raw_handle(),
      aggregate_operand.0,
      element_operand.0,
      index,
      name,
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    InstructionValue::from_raw(raw, (*self).owner, (*self).context)
  }
}
