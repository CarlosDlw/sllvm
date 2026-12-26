//! New Pass Manager execution for modules and functions.

module passes;

use attributes::Attribute;
use attributes::AttributeLocation;
use attributes::EnumAttribute;
use error::Error;
use error::ErrorKind;
use functions::Function;
use modules::Module;
use std::result::Result;
use target_machine::TargetMachine;

/// How a pipeline string is executed against LLVM 23.
enum PipelineMode {
  /// Pass the pipeline string unchanged to LLVM.
  Direct,
  /// Apply `optsize` to every defined function, then run `default<O2>`.
  OptimizeForSize,
  /// Apply `minsize` to every defined function, then run `default<O2>`.
  MinSize,
}

impl Copy for PipelineMode {}

/// Validates pipeline text and classifies the LLVM 23 size presets.
///
/// Empty text returns `ErrorKind::InvalidArgument` with
/// `pass pipeline must not be empty`; an interior zero byte returns
/// `ErrorKind::NulInString` with its byte position. Exact `default<Os>` and
/// `default<Oz>` strings are executed through the documented LLVM 23
/// attribute migration path. Any other pipeline containing those removed
/// tokens returns `ErrorKind::PassPipelineFailed` before LLVM is called, so
/// LLVM cannot terminate the process with its removed-level fatal error.
func classify_pipeline(pipeline: *str) -> Result<PipelineMode, Error> {
  if pipeline.is_empty() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "pass pipeline must not be empty",
    ));
  }
  let bytes = pipeline.as_bytes();
  let mut index = 0usize;
  while index < bytes.len() {
    if bytes[index] == 0u8 {
      let message = format!("interior zero byte at position {}", index);
      return Result::Err(Error::with_message(
        ErrorKind::NulInString,
        message.as_str(),
      ));
    }
    index += 1usize;
  }
  if pipeline == "default<Os>" {
    return Result::Ok(PipelineMode::OptimizeForSize);
  }
  if pipeline == "default<Oz>" {
    return Result::Ok(PipelineMode::MinSize);
  }
  if pipeline.contains("default<Os>") || pipeline.contains("default<Oz>") {
    return Result::Err(Error::with_message(
      ErrorKind::PassPipelineFailed,
      "LLVM 23 removed default<Os> and default<Oz>; run the exact preset pipeline or use default<O2> with optsize or minsize attributes",
    ));
  }
  Result::Ok(PipelineMode::Direct)
}

/// Returns the pipeline string passed to LLVM for `mode`.
func effective_pipeline(pipeline: *str, mode: PipelineMode) -> *str {
  match mode {
    PipelineMode::Direct => pipeline,
    PipelineMode::OptimizeForSize => "default<O2>",
    PipelineMode::MinSize => "default<O2>",
  }
}

/// Attaches `attribute` to `function` when the function is a definition and
/// does not already have the enum attribute `kind`.
func ensure_function_size_attribute<'m, 'ctx>(
  function: *Function<'m, 'ctx>,
  kind: EnumAttribute,
  attribute: Attribute<'ctx>,
) -> Result<(), Error> {
  if !function.is_definition() {
    return Result::Ok(());
  }
  match function.enum_attribute(AttributeLocation::Function, kind) {
    Result::Ok(Option::Some(_)) => Result::Ok(()),
    Result::Ok(Option::None) => {
      function.add_attribute(AttributeLocation::Function, attribute)
    }
    Result::Err(error) => Result::Err(error),
  }
}

/// Applies `kind` to every defined function in `module`.
func apply_size_attribute_to_module<'ctx>(
  module: *Module<'ctx>,
  kind: EnumAttribute,
) -> Result<(), Error> {
  let context = module.context();
  let attribute = match context.enum_attribute(kind) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let count = module.function_count();
  let mut index = 0usize;
  while index < count {
    match module.function_at(index) {
      Option::Some(function) => {
        match ensure_function_size_attribute(&function, kind, attribute) {
          Result::Ok(_) => {}
          Result::Err(error) => {
            return Result::Err(error);
          }
        }
      }
      Option::None => {}
    }
    index += 1usize;
  }
  Result::Ok(())
}

/// Runs a New Pass Manager pipeline over `module`.
///
/// The pipeline text is validated before LLVM is called: empty text returns
/// `ErrorKind::InvalidArgument`, an interior zero byte returns
/// `ErrorKind::NulInString`, and a combined pipeline containing LLVM 23's
/// removed `default<Os>` or `default<Oz>` tokens returns
/// `ErrorKind::PassPipelineFailed`. The module is always verified before the
/// pipeline runs; invalid IR returns `ErrorKind::VerifyFailed` without calling
/// LLVM or invalidating handles. LLVM pipeline failures return
/// `ErrorKind::PassPipelineFailed` with LLVM's copied diagnostic.
///
/// The exact `PassPipelinePreset::Os.pipeline()` and
/// `PassPipelinePreset::Oz.pipeline()` strings run `default<O2>` after
/// attaching `optsize` or `minsize` to every defined function. Functions that
/// already carry that attribute are left unchanged.
///
/// After any LLVM pipeline call, on success or failure, every module global,
/// block, and instruction epoch advances conservatively. Handles captured
/// before the run are stale and return typed errors; the module itself stays
/// usable and handles can be fetched again. When
/// `PassBuilderOptions::set_verify_each(true)` is active, the module is
/// verified again after a successful run and returns `ErrorKind::VerifyFailed`
/// if the result is invalid. `target_machine` and `options` must stay alive
/// for the call.
public func run_passes<'ctx>(
  module: *Module<'ctx>,
  pipeline: *str,
  target_machine: *TargetMachine,
  options: *PassBuilderOptions,
) -> Result<(), Error> {
  let mode = match classify_pipeline(pipeline) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match module.verify() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  match mode {
    PipelineMode::OptimizeForSize => {
      match apply_size_attribute_to_module(
        module,
        EnumAttribute::OptimizeForSize,
      ) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
    }
    PipelineMode::MinSize => {
      match apply_size_attribute_to_module(module, EnumAttribute::MinSize) {
        Result::Ok(_) => {}
        Result::Err(error) => {
          return Result::Err(error);
        }
      }
    }
    PipelineMode::Direct => {}
  }
  let effective = effective_pipeline(pipeline, mode);
  let outcome = ffi::raw_run_passes(
    module.raw_handle(),
    effective,
    target_machine.raw_handle(),
    options.raw_handle(),
  );
  module.bump_all_epochs();
  match outcome {
    Result::Ok(_) => {
      if options.verification_enabled() {
        module.verify()
      } else {
        Result::Ok(())
      }
    }
    Result::Err(error) => Result::Err(error),
  }
}

/// Runs a New Pass Manager pipeline over one function.
///
/// The function handle is checked against the module global-value epoch before
/// LLVM is called; a stale handle returns `ErrorKind::InvalidArgument` with
/// `function is no longer valid`. Pipeline text validation matches
/// `run_passes`, and module pipeline presets (`default<O0>` through
/// `default<Oz>`) return `ErrorKind::PassPipelineFailed` with
/// `module pipeline presets cannot run on a single function; use run_passes`
/// before LLVM is called, because they name module pipelines. Function
/// pipelines such as `instcombine` or `mem2reg,sroa` run directly. The
/// function is verified before the pipeline runs; invalid IR returns
/// `ErrorKind::VerifyFailed` without calling LLVM or invalidating handles.
///
/// After any LLVM call, on success or failure, every module handle epoch
/// advances conservatively. When `set_verify_each(true)` is active, the whole
/// module is verified again after a successful run. `target_machine` and
/// `options` must stay alive for the call.
public func run_passes_on_function<'m, 'ctx>(
  function: *Function<'m, 'ctx>,
  pipeline: *str,
  target_machine: *TargetMachine,
  options: *PassBuilderOptions,
) -> Result<(), Error> {
  let mode = match classify_pipeline(pipeline) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match mode {
    PipelineMode::Direct => {}
    PipelineMode::OptimizeForSize => {
      return Result::Err(Error::with_message(
        ErrorKind::PassPipelineFailed,
        "module pipeline presets cannot run on a single function; use run_passes",
      ));
    }
    PipelineMode::MinSize => {
      return Result::Err(Error::with_message(
        ErrorKind::PassPipelineFailed,
        "module pipeline presets cannot run on a single function; use run_passes",
      ));
    }
  }
  if pipeline.contains("default<") {
    return Result::Err(Error::with_message(
      ErrorKind::PassPipelineFailed,
      "module pipeline presets cannot run on a single function; use run_passes",
    ));
  }
  match (*function).ensure_current() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match function.verify() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      return Result::Err(error);
    }
  }
  let module = (*function).raw_module();
  let outcome = ffi::raw_run_passes_on_function(
    function.raw_handle(),
    pipeline,
    target_machine.raw_handle(),
    options.raw_handle(),
  );
  module.bump_all_epochs();
  match outcome {
    Result::Ok(_) => {
      if options.verification_enabled() {
        module.verify()
      } else {
        Result::Ok(())
      }
    }
    Result::Err(error) => Result::Err(error),
  }
}
