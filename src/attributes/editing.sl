//! Validated attribute attachment, lookup, and removal on functions,
//! parameters, returns, and call sites.

module attributes;

use error::Error;
use error::ErrorKind;
use functions::Function;
use functions::Parameter;
use std::result::Result;
use values::InstructionValue;

/// Rejects an attribute created in a different context.
func validate_attribute_context(
  attribute: Attribute,
  context: ffi::LLVMContextRef,
) -> Result<(), Error> {
  if attribute.raw_context_handle() as usize != context as usize {
    return Result::Err(Error::with_message(
      ErrorKind::WrongOwner,
      "attribute belongs to a different LLVM context",
    ));
  }
  Result::Ok(())
}

/// Validates the attribute category and its applicability to a location.
func validate_attribute_attachment(
  attribute: Attribute,
  location: AttributeLocation,
) -> Result<(), Error> {
  if attribute.is_type_attribute() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type attributes are not supported",
    ));
  }
  if attribute.is_enum_attribute() {
    let kind = match attribute.enum_kind() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    return validate_enum_attribute_location(kind, location);
  }
  if attribute.is_string_attribute() {
    return Result::Ok(());
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "unknown attribute kind",
  ))
}

/// Computes the LLVM attribute slot for a raw function handle.
func function_attribute_slot_raw(
  function: ffi::LLVMValueRef,
  location: AttributeLocation,
) -> Result<u32, Error> {
  let parameter_count = ffi::raw_function_param_count(function);
  let slot = match attribute_slot_index(location, parameter_count) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if location == AttributeLocation::Return {
    let return_type = match ffi::raw_function_return_type(function) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if ffi::type_is_void(return_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "void function cannot have return attributes",
      ));
    }
  }
  Result::Ok(slot)
}

/// Computes the LLVM attribute slot for a function or call site.
func function_attribute_slot<'m, 'ctx>(
  function: *Function<'m, 'ctx>,
  location: AttributeLocation,
) -> Result<u32, Error> {
  match (*function).ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  function_attribute_slot_raw(function.raw_handle(), location)
}

/// Computes the LLVM attribute slot for a call, invoke, or callbr.
func call_site_attribute_slot<'m, 'ctx>(
  instruction: *InstructionValue<'m, 'ctx>,
  location: AttributeLocation,
) -> Result<u32, Error> {
  match instruction.ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let opcode = match ffi::raw_instruction_opcode(instruction.raw_handle()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if opcode != 45u32 && opcode != 5u32 && opcode != 67u32 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "instruction is not a call site",
    ));
  }
  let argument_count = match ffi::raw_call_site_arg_count(instruction.raw_handle()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let slot = match attribute_slot_index(location, argument_count) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if location == AttributeLocation::Return {
    let value_type = match ffi::raw_value_type(instruction.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if ffi::type_is_void(value_type) {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "void call cannot have return attributes",
      ));
    }
  }
  Result::Ok(slot)
}

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Attaches `attribute` to the return, function, or zero-based parameter
  /// slot `location`.
  ///
  /// An attribute from another context returns `ErrorKind::WrongOwner` with
  /// `attribute belongs to a different LLVM context`. An out-of-range
  /// parameter index returns `ErrorKind::InvalidArgument` with
  /// `parameter index N is out of bounds`. A return attribute on a void
  /// function returns `ErrorKind::InvalidArgument` with
  /// `void function cannot have return attributes`. An enum attribute that
  /// does not apply at `location` returns `ErrorKind::InvalidArgument` with
  /// `attribute 'NAME' does not apply at this location`. Type attributes
  /// return `ErrorKind::InvalidArgument` with
  /// `type attributes are not supported`.
  public func add_attribute(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
    attribute: Attribute<'ctx>,
  ) -> Result<(), Error> {
    match validate_attribute_context(attribute, self.raw_context()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_attribute_attachment(attribute, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_function_add_attribute(
      self.raw_handle(),
      slot,
      attribute.raw_handle(),
    )
  }

  /// Returns the number of attributes attached at `location`.
  public func attribute_count(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
  ) -> Result<usize, Error> {
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_function_attribute_count(self.raw_handle(), slot)
  }

  /// Returns the attribute at `offset` in `location`, or `Option::None` when
  /// `offset` is out of range.
  public func attribute_at(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
    offset: usize,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_function_attribute_at(self.raw_handle(), slot, offset) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Attribute::from_raw(value, self.raw_context_owner()) {
          Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Looks up an enum attribute at `location`.
  ///
  /// An unknown or non-applicable kind returns `ErrorKind::InvalidArgument`
  /// before LLVM is called; a missing attribute returns `Option::None`.
  public func enum_attribute(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
    kind: EnumAttribute,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let code = match enum_attribute_code(kind) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_enum_attribute_location(kind, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_function_enum_attribute(self.raw_handle(), slot, code) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Attribute::from_raw(value, self.raw_context_owner()) {
          Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Looks up a string attribute by `key` at `location`.
  ///
  /// An empty key returns `ErrorKind::InvalidArgument`; an interior zero byte
  /// returns `ErrorKind::NulInString`; a missing attribute returns
  /// `Option::None`.
  public func string_attribute(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
    key: *str,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_function_string_attribute(self.raw_handle(), slot, key) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Attribute::from_raw(value, self.raw_context_owner()) {
          Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Removes an enum attribute from `location`; removing a missing attribute
  /// is valid and leaves the slot unchanged.
  public func remove_enum_attribute(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
    kind: EnumAttribute,
  ) -> Result<(), Error> {
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let code = match enum_attribute_code(kind) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_enum_attribute_location(kind, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_function_remove_enum_attribute(self.raw_handle(), slot, code)
  }

  /// Removes a string attribute by `key` from `location`; removing a missing
  /// attribute is valid and leaves the slot unchanged.
  public func remove_string_attribute(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
    key: *str,
  ) -> Result<(), Error> {
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_function_remove_string_attribute(self.raw_handle(), slot, key)
  }

  /// Removes `attribute` from `location`.
  ///
  /// Validation matches `add_attribute`; the matching enum kind or string key
  /// is removed. Removing an attribute that is not attached is valid.
  public func remove_attribute(
    self: *Function<'m, 'ctx>,
    location: AttributeLocation,
    attribute: Attribute<'ctx>,
  ) -> Result<(), Error> {
    match validate_attribute_context(attribute, self.raw_context()) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let slot = match function_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_attribute_attachment(attribute, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if attribute.is_enum_attribute() {
      let kind = match attribute.enum_kind() {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let code = match enum_attribute_code(kind) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      return ffi::raw_function_remove_enum_attribute(self.raw_handle(), slot, code);
    }
    if attribute.is_string_attribute() {
      let key = match attribute.string_key() {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      return ffi::raw_function_remove_string_attribute(
        self.raw_handle(),
        slot,
        key.as_str(),
      );
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type attributes are not supported",
    ))
  }
}

impl<'m, 'ctx> Parameter<'m, 'ctx> {
  /// Returns the owning function and zero-based index of this parameter.
  func locate(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<(Function<'m, 'ctx>, usize), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let located = match ffi::raw_parameter_index(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let function = Function::from_raw(
      located.0,
      self.raw_module(),
      self.raw_context_owner(),
    );
    Result::Ok((function, located.1))
  }

  /// Attaches `attribute` to this parameter slot.
  public func add_attribute(
    self: *Parameter<'m, 'ctx>,
    attribute: Attribute<'ctx>,
  ) -> Result<(), Error> {
    let located = match self.locate() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    located.0.add_attribute(
      AttributeLocation::Parameter(located.1),
      attribute,
    )
  }

  /// Returns the number of attributes attached to this parameter.
  public func attribute_count(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<usize, Error> {
    let located = match self.locate() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    located.0.attribute_count(AttributeLocation::Parameter(located.1))
  }

  /// Returns the attribute at `offset` on this parameter, or `Option::None`.
  public func attribute_at(
    self: *Parameter<'m, 'ctx>,
    offset: usize,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let located = match ffi::raw_parameter_index(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let slot = match function_attribute_slot_raw(
      located.0,
      AttributeLocation::Parameter(located.1),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_function_attribute_at(located.0, slot, offset) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => match Attribute::from_raw(value, self.raw_context_owner()) {
        Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
        Result::Err(error) => Result::Err(error),
      },
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Looks up an enum attribute on this parameter.
  public func enum_attribute(
    self: *Parameter<'m, 'ctx>,
    kind: EnumAttribute,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let located = match ffi::raw_parameter_index(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let location = AttributeLocation::Parameter(located.1);
    let slot = match function_attribute_slot_raw(located.0, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let code = match enum_attribute_code(kind) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_enum_attribute_location(kind, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_function_enum_attribute(located.0, slot, code) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => match Attribute::from_raw(value, self.raw_context_owner()) {
        Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
        Result::Err(error) => Result::Err(error),
      },
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Looks up a string attribute by `key` on this parameter.
  public func string_attribute(
    self: *Parameter<'m, 'ctx>,
    key: *str,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let located = match ffi::raw_parameter_index(self.raw_handle()) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let slot = match function_attribute_slot_raw(
      located.0,
      AttributeLocation::Parameter(located.1),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_function_string_attribute(located.0, slot, key) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => match Attribute::from_raw(value, self.raw_context_owner()) {
        Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
        Result::Err(error) => Result::Err(error),
      },
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Removes an enum attribute from this parameter.
  public func remove_enum_attribute(
    self: *Parameter<'m, 'ctx>,
    kind: EnumAttribute,
  ) -> Result<(), Error> {
    let located = match self.locate() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    located.0.remove_enum_attribute(AttributeLocation::Parameter(located.1), kind)
  }

  /// Removes a string attribute by `key` from this parameter.
  public func remove_string_attribute(
    self: *Parameter<'m, 'ctx>,
    key: *str,
  ) -> Result<(), Error> {
    let located = match self.locate() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    located.0.remove_string_attribute(AttributeLocation::Parameter(located.1), key)
  }

  /// Removes `attribute` from this parameter.
  public func remove_attribute(
    self: *Parameter<'m, 'ctx>,
    attribute: Attribute<'ctx>,
  ) -> Result<(), Error> {
    let located = match self.locate() {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    located.0.remove_attribute(
      AttributeLocation::Parameter(located.1),
      attribute,
    )
  }
}

impl<'m, 'ctx> InstructionValue<'m, 'ctx> {
  /// Attaches `attribute` to a call-site return, call, or zero-based argument
  /// slot.
  ///
  /// A non-call instruction returns `ErrorKind::InvalidArgument` with
  /// `instruction is not a call site`. Other validation matches
  /// [`Function::add_attribute`].
  public func add_call_attribute(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
    attribute: Attribute<'ctx>,
  ) -> Result<(), Error> {
    match validate_attribute_context(
      attribute,
      self.raw_context_owner().raw_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_attribute_attachment(attribute, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_call_site_add_attribute(self.raw_handle(), slot, attribute.raw_handle())
  }

  /// Returns the number of call-site attributes at `location`.
  public func call_attribute_count(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
  ) -> Result<usize, Error> {
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_call_site_attribute_count(self.raw_handle(), slot)
  }

  /// Returns the call-site attribute at `offset`, or `Option::None`.
  public func call_attribute_at(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
    offset: usize,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_call_site_attribute_at(self.raw_handle(), slot, offset) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Attribute::from_raw(value, self.raw_context_owner()) {
          Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Looks up a call-site enum attribute at `location`.
  public func call_enum_attribute(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
    kind: EnumAttribute,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let code = match enum_attribute_code(kind) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_enum_attribute_location(kind, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw = match ffi::raw_call_site_enum_attribute(self.raw_handle(), slot, code) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Attribute::from_raw(value, self.raw_context_owner()) {
          Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Looks up a call-site string attribute by `key` at `location`.
  public func call_string_attribute(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
    key: *str,
  ) -> Result<Option<Attribute<'ctx>>, Error> {
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let raw = match ffi::raw_call_site_string_attribute(self.raw_handle(), slot, key) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match raw {
      Option::Some(value) => {
        match Attribute::from_raw(value, self.raw_context_owner()) {
          Result::Ok(attribute) => Result::Ok(Option::Some(attribute)),
          Result::Err(error) => Result::Err(error),
        }
      }
      Option::None => Result::Ok(Option::None),
    }
  }

  /// Removes a call-site enum attribute from `location`.
  public func remove_call_enum_attribute(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
    kind: EnumAttribute,
  ) -> Result<(), Error> {
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    let code = match enum_attribute_code(kind) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_enum_attribute_location(kind, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_call_site_remove_enum_attribute(self.raw_handle(), slot, code)
  }

  /// Removes a call-site string attribute by `key` from `location`.
  public func remove_call_string_attribute(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
    key: *str,
  ) -> Result<(), Error> {
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    ffi::raw_call_site_remove_string_attribute(self.raw_handle(), slot, key)
  }

  /// Removes `attribute` from a call-site location.
  public func remove_call_attribute(
    self: *InstructionValue<'m, 'ctx>,
    location: AttributeLocation,
    attribute: Attribute<'ctx>,
  ) -> Result<(), Error> {
    match validate_attribute_context(
      attribute,
      self.raw_context_owner().raw_handle(),
    ) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let slot = match call_site_attribute_slot(self, location) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    match validate_attribute_attachment(attribute, location) {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    if attribute.is_enum_attribute() {
      let kind = match attribute.enum_kind() {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let code = match enum_attribute_code(kind) {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      return ffi::raw_call_site_remove_enum_attribute(
        self.raw_handle(),
        slot,
        code,
      );
    }
    if attribute.is_string_attribute() {
      let key = match attribute.string_key() {
        Result::Ok(value) => value,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      return ffi::raw_call_site_remove_string_attribute(
        self.raw_handle(),
        slot,
        key.as_str(),
      );
    }
    Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "type attributes are not supported",
    ))
  }
}
