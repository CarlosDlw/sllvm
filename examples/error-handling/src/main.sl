// Error-handling sample: trigger representative sllvm failures, inspect their
// stable ErrorKind names and diagnostic messages, and recover with live
// handles instead of aborting.

use sllvm::Builder;
use sllvm::CodeGenOptimizationLevel;
use sllvm::Context;
use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::Module;
use sllvm::Target;
use sllvm::TargetMachine;
use sllvm::TargetMachineOptions;
use sllvm::Type;
use sllvm::targets::host_triple;

func print_error(label: *str, error: *Error) {
  match error.message() {
    Option::Some(message) => println!("error-handling: {} -> {}: {}", label, error.kind().name(), message),
    Option::None => println!("error-handling: {} -> {}", label, error.kind().name()),
  }
}

func main() -> i32 {
  let context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("context", &error);
      return 1;
    }
  };
  let module = match Module::new(&context, "error-handling") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("module", &error);
      return 1;
    }
  };
  let i32_type = match context.int32_type() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("i32", &error);
      return 1;
    }
  };
  let no_params: [Type; 0] = [];
  let function_type = match context.function_type(i32_type, &no_params[..], false) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("function type", &error);
      return 1;
    }
  };

  match module.add_function("bad\u{0}name", function_type) {
    Result::Ok(_) => println!("error-handling: NUL validation was not enforced"),
    Result::Err(error) => {
      print_error("NUL name", &error);
      if error.kind() != ErrorKind::NulInString {
        return 1;
      }
    }
  }

  let other_context = match Context::new() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("other context", &error);
      return 1;
    }
  };
  let foreign_type = match other_context.int32_type() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("foreign type", &error);
      return 1;
    }
  };
  match module.add_global("foreign", foreign_type) {
    Result::Ok(_) => println!("error-handling: context ownership was not enforced"),
    Result::Err(error) => {
      print_error("foreign global type", &error);
      if error.kind() != ErrorKind::WrongOwner {
        return 1;
      }
    }
  }

  let broken = match module.add_function("broken", function_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("broken function", &error);
      return 1;
    }
  };
  let broken_entry = match broken.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("entry block", &error);
      return 1;
    }
  };
  match module.verify() {
    Result::Ok(_) => println!("error-handling: verifier did not reject a missing terminator"),
    Result::Err(error) => {
      print_error("unterminated block", &error);
      if error.kind() != ErrorKind::VerifyFailed {
        return 1;
      }
    }
  }

  let global = match module.add_global("ephemeral", i32_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("global", &error);
      return 1;
    }
  };
  match global.to_value() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      print_error("global handle", &error);
      return 1;
    }
  }
  match global.delete() {
    Result::Ok(_) => {}
    Result::Err(error) => {
      print_error("global delete", &error);
      return 1;
    }
  }
  match global.to_value() {
    Result::Ok(_) => println!("error-handling: stale handle was not rejected"),
    Result::Err(error) => {
      print_error("stale global handle", &error);
      if error.kind() != ErrorKind::InvalidArgument {
        return 1;
      }
    }
  }

  let host = match Target::host() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("host target", &error);
      return 1;
    }
  };
  let triple = match host_triple() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("host triple", &error);
      return 1;
    }
  };
  let mut machine_options = match TargetMachineOptions::new() {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("target machine options", &error);
      return 1;
    }
  };
  match machine_options.set_optimization_level(CodeGenOptimizationLevel::None) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      print_error("optimization level", &error);
      return 1;
    }
  }
  let machine = match TargetMachine::new(host, triple.as_str(), &machine_options) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("target machine", &error);
      return 1;
    }
  };
  let recoverable = match Module::new(&context, "recoverable") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("recoverable module", &error);
      return 1;
    }
  };
  match machine.emit_object_to_memory_buffer(&recoverable) {
    Result::Ok(_) => println!("error-handling: unconfigured module was emitted"),
    Result::Err(error) => {
      print_error("unconfigured emission", &error);
      if error.kind() != ErrorKind::EmitFailed {
        return 1;
      }
    }
  }

  let mut repair = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("repair builder", &error);
      return 1;
    }
  };
  match repair.position_at_end(broken_entry) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      print_error("repair position", &error);
      return 1;
    }
  }
  let repair_value = match repair.int_constant(i32_type, 0) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("repair constant", &error);
      return 1;
    }
  };
  match repair.build_ret(repair_value) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      print_error("repair terminator", &error);
      return 1;
    }
  }
  drop(repair);

  let live = match module.add_function("live", function_type) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("live function", &error);
      return 1;
    }
  };
  let entry = match live.append_basic_block("entry") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("live entry", &error);
      return 1;
    }
  };
  let mut builder = match Builder::new(&module) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("builder", &error);
      return 1;
    }
  };
  match builder.position_at_end(entry) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      print_error("builder position", &error);
      return 1;
    }
  }
  let answer = match builder.int_constant(i32_type, 7) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      print_error("constant", &error);
      return 1;
    }
  };
  match builder.build_ret(answer) {
    Result::Ok(_) => {}
    Result::Err(error) => {
      print_error("term", &error);
      return 1;
    }
  }
  drop(builder);
  match module.verify() {
    Result::Ok(_) => println!("error-handling: recovered module still verifies"),
    Result::Err(error) => {
      print_error("recovery", &error);
      return 1;
    }
  }
  0
}
