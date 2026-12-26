//! LLVM functions and parameters owned by a [`Module`].
//!
//! [`Function`] and [`Parameter`] are `Copy` borrowed handles tied to the
//! module region. LLVM owns the function, parameter, and basic-block storage;
//! these handles never dispose LLVM objects. Dropping the module while a
//! function or parameter handle is live is a compile error.

module functions;

use context::Context;
use error::Error;
use error::ErrorKind;
use modules::Module;
use std::result::Result;
use std::string::String;
use types::Type;
use values::FloatValue;
use values::FunctionValue;
use values::IntValue;
use values::Value;

/// A borrowed handle to a function in a module.
///
/// The handle is `Copy`; the module owns the LLVM function and keeps its
/// context alive. Dropping or mutably borrowing the module while this handle
/// is live is a compile error.
public struct Function<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  internal context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for Function<'m, 'ctx> {}

impl<'m, 'ctx> Clone for Function<'m, 'ctx> {
  func clone(self: *Function<'m, 'ctx>) -> Function<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> Function<'m, 'ctx> {
  /// Wraps a live LLVM function handle owned by `owner`.
  internal func from_raw(
    raw: ffi::LLVMValueRef,
    owner: *'m Module<'ctx>,
    context: *'ctx Context,
  ) -> Function<'m, 'ctx> {
    Function {
      raw: raw,
      owner: owner,
      context: context,
      epoch: owner.global_epoch(),
    }
  }

  /// Rejects a function handle created before a module global-value epoch
  /// change.
  internal func ensure_current(
    self: *Function<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "function is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM function value handle.
  internal func raw_handle(self: *Function<'m, 'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this function.
  internal func raw_module(self: *Function<'m, 'ctx>) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the private LLVM context handle of the owning module.
  internal func raw_context(self: *Function<'m, 'ctx>) -> ffi::LLVMContextRef {
    (*self).context.raw_handle()
  }

  /// Returns the context owner pointer for internal module-bound values.
  internal func raw_context_owner(self: *Function<'m, 'ctx>) -> *'ctx Context {
    (*self).context
  }

  /// Rejects a function handle whose module global-value epoch changed.
  internal func ensure_current_or_panic(self: *Function<'m, 'ctx>) {
    // Infallible accessors cannot return a typed error. A stale handle is a
    // caller invariant violation; panic before dereferencing freed LLVM state.
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(_) => panic("function is no longer valid"),
    }
  }

  /// Returns the function name as an owned `String`.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `function is no longer valid` before LLVM is called. An unnamed function
  /// returns an empty string.
  public func name(self: *Function<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the function name with `name`.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `function is no longer valid` before LLVM is called. An interior zero
  /// byte returns `ErrorKind::NulInString` before LLVM is called. When another
  /// function already has the name, LLVM assigns a numeric suffix to keep
  /// symbols unique.
  public func set_name(
    self: *Function<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Returns the function signature as a [`Type`] in the owning context.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `function is no longer valid` before LLVM is called.
  public func function_type(self: *Function<'m, 'ctx>) -> Result<Type<'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let raw_type = match ffi::raw_function_type_of((*self).raw) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Type::from_raw(raw_type, (*self).context)
  }

  /// Verifies this function with LLVM's verifier.
  ///
  /// Returns `ErrorKind::VerifyFailed` when the function is invalid. The error
  /// carries a copy of LLVM's module-verifier diagnostic when one is available.
  /// Verification does not invoke the owning context's diagnostic handler, so
  /// its handler, payload, and buffered diagnostics stay unchanged. It does not
  /// modify the function or consume handles.
  public func verify(self: *Function<'m, 'ctx>) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_verify_function(self.raw_handle(), self.raw_context())
  }

  /// Returns this function as a reusable [`FunctionValue`] handle.
  public func as_value(
    self: *Function<'m, 'ctx>,
  ) -> FunctionValue<'m, 'ctx> {
    FunctionValue::from_raw((*self).raw, (*self).owner, (*self).context, (*self).epoch)
  }

  /// Returns this function as a generic [`Value`] handle.
  public func to_value(
    self: *Function<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    self.as_value().to_value()
  }

  /// Reports whether this function is a declaration (has no basic blocks).
  ///
  /// Infallible accessor: a stale handle panics with `function is no longer
  /// valid` before LLVM is called; use [`Function::name`] or another fallible
  /// query when the handle may be stale.
  public func is_declaration(self: *Function<'m, 'ctx>) -> bool {
    self.ensure_current_or_panic();
    ffi::raw_function_is_declaration((*self).raw)
  }

  /// Reports whether this function is a definition (has at least one basic
  /// block).
  ///
  /// Infallible accessor: a stale handle panics before LLVM is called.
  public func is_definition(self: *Function<'m, 'ctx>) -> bool {
    self.ensure_current_or_panic();
    ffi::raw_function_is_declaration((*self).raw) == false
  }

  /// Reports whether both handles name the same LLVM function.
  public func is_same(self: *Function<'m, 'ctx>, other: Function<'m, 'ctx>) -> bool {
    (*self).raw as usize == other.raw as usize
  }

  /// Returns the number of parameters in this function.
  ///
  /// Infallible accessor: a stale handle panics before LLVM is called.
  public func param_count(self: *Function<'m, 'ctx>) -> usize {
    self.ensure_current_or_panic();
    ffi::raw_function_param_count((*self).raw)
  }

  /// Returns the parameter at `index`.
  ///
  /// An out-of-range index returns `ErrorKind::InvalidArgument` with
  /// `parameter index N is out of bounds`. Parameters are indexed from zero.
  public func param(
    self: *Function<'m, 'ctx>,
    index: usize,
  ) -> Result<Parameter<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    let count = ffi::raw_function_param_count((*self).raw);
    if index >= count {
      let message = format!("parameter index {} is out of bounds", index);
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ));
    }
    // `count` came from a C `unsigned int`, so an in-range index fits u32.
    let raw = match ffi::raw_function_param((*self).raw, index as u32) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Parameter {
      raw: raw,
      owner: (*self).owner,
      context: (*self).context,
      epoch: (*self).epoch,
    })
  }
}

/// A borrowed handle to one function parameter.
///
/// Parameters are owned by their function and module; this handle never
/// disposes LLVM memory.
public struct Parameter<'m, 'ctx> {
  raw: ffi::LLVMValueRef,
  owner: *'m Module<'ctx>,
  context: *'ctx Context,
  epoch: u64,
}

impl<'m, 'ctx> Copy for Parameter<'m, 'ctx> {}

impl<'m, 'ctx> Clone for Parameter<'m, 'ctx> {
  func clone(self: *Parameter<'m, 'ctx>) -> Parameter<'m, 'ctx> {
    *self
  }
}

impl<'m, 'ctx> Parameter<'m, 'ctx> {
  /// Rejects a parameter handle created before a module global-value epoch
  /// change.
  internal func ensure_current(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<(), Error> {
    if (*self).epoch != (*self).owner.global_epoch() {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "parameter is no longer valid",
      ));
    }
    Result::Ok(())
  }

  /// Returns the private LLVM parameter value handle.
  internal func raw_handle(self: *Parameter<'m, 'ctx>) -> ffi::LLVMValueRef {
    (*self).raw
  }

  /// Returns the module that owns this parameter.
  internal func raw_module(self: *Parameter<'m, 'ctx>) -> *'m Module<'ctx> {
    (*self).owner
  }

  /// Returns the context owner pointer of this parameter.
  internal func raw_context_owner(
    self: *Parameter<'m, 'ctx>,
  ) -> *'ctx Context {
    (*self).context
  }

  /// Returns the parameter name as an owned `String`.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `parameter is no longer valid` before LLVM is called. An unnamed
  /// parameter returns an empty string.
  public func name(self: *Parameter<'m, 'ctx>) -> Result<String, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_get_value_name((*self).raw)
  }

  /// Replaces the parameter name with `name`.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `parameter is no longer valid` before LLVM is called. An interior zero
  /// byte returns `ErrorKind::NulInString` before LLVM is called; an empty
  /// string clears the name.
  public func set_name(
    self: *Parameter<'m, 'ctx>,
    name: *str,
  ) -> Result<(), Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    ffi::raw_set_value_name((*self).raw, name)
  }

  /// Returns this parameter as an [`IntValue`] when its type is an integer.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `parameter is no longer valid` before LLVM is called. A non-integer
  /// parameter returns `ErrorKind::InvalidArgument` with `value is not an
  /// integer`.
  public func as_int_value(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<IntValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    IntValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns this parameter as a [`FloatValue`] when its type is
  /// floating-point.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `parameter is no longer valid` before LLVM is called. A non-floating
  /// parameter returns `ErrorKind::InvalidArgument` with `value is not a
  /// floating-point value`.
  public func as_float_value(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<FloatValue<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    FloatValue::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns this parameter as a generic [`Value`] handle.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `parameter is no longer valid` before LLVM is called.
  public func to_value(
    self: *Parameter<'m, 'ctx>,
  ) -> Result<Value<'m, 'ctx>, Error> {
    match (*self).ensure_current() {
      Result::Ok(_) => {}
      Result::Err(error) => {
        return Result::Err(error);
      }
    }
    Value::from_raw((*self).raw, (*self).owner, (*self).context)
  }

  /// Returns the parameter type as a [`Type`] in the owning context.
  ///
  /// A stale handle returns `ErrorKind::InvalidArgument` with
  /// `parameter is no longer valid` before LLVM is called.
  public func param_type(self: *Parameter<'m, 'ctx>) -> Result<Type<'ctx>, Error> {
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

  /// Reports whether both handles name the same LLVM parameter.
  public func is_same(
    self: *Parameter<'m, 'ctx>,
    other: Parameter<'m, 'ctx>,
  ) -> bool {
    (*self).raw as usize == other.raw as usize
  }
}

impl<'ctx> Module<'ctx> {
  /// Creates a function declaration named `name` with `function_type`.
  ///
  /// `function_type` must be a function type in this module's context; a
  /// non-function type returns `ErrorKind::InvalidArgument` with
  /// `type is not a function type`, and a type from another context returns
  /// `ErrorKind::WrongOwner`. An interior zero byte in `name` returns
  /// `ErrorKind::NulInString`; an empty name creates an unnamed function that
  /// `named_function("")` cannot find. Duplicate names receive a numeric
  /// suffix from LLVM.
  public func add_function<'m>(
    self: *'m Module<'ctx>,
    name: *str,
    function_type: Type<'ctx>,
  ) -> Result<Function<'m, 'ctx>, Error> {
    let raw = match ffi::raw_add_function(
      self.raw_handle(),
      self.raw_context(),
      name,
      function_type.raw_handle(),
    ) {
      Result::Ok(value) => value,
      Result::Err(error) => {
        return Result::Err(error);
      }
    };
    Result::Ok(Function::from_raw(raw, self, (*self).owner))
  }

  /// Returns the number of functions in this module.
  public func function_count(self: *Module<'ctx>) -> usize {
    ffi::raw_function_count(self.raw_handle())
  }

  /// Returns the function at `index`, or `Option::None` when out of range.
  public func function_at<'m>(
    self: *'m Module<'ctx>,
    index: usize,
  ) -> Option<Function<'m, 'ctx>> {
    let raw = ffi::raw_function_at(self.raw_handle(), index);
    if raw.is_null() {
      return Option::None;
    }
    Option::Some(Function::from_raw(raw, self, (*self).owner))
  }

  /// Looks up a function by exact name.
  ///
  /// A missing function returns `Option::None`; an interior zero byte in
  /// `name` returns `ErrorKind::NulInString`. Unnamed functions cannot be
  /// found by name; use `function_at`.
  public func named_function<'m>(
    self: *'m Module<'ctx>,
    name: *str,
  ) -> Result<Option<Function<'m, 'ctx>>, Error> {
    match ffi::raw_named_function(self.raw_handle(), name) {
      Result::Ok(Option::Some(raw)) => {
        Result::Ok(Option::Some(Function::from_raw(raw, self, (*self).owner)))
      }
      Result::Ok(Option::None) => Result::Ok(Option::None),
      Result::Err(error) => Result::Err(error),
    }
  }
}
