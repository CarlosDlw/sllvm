// Integration tests run as a separate consumer package that depends on sllvm.
// They therefore prove that a consumer links libLLVM through sllvm's private
// FFI declaration with no extra linker flags and that only public API is used.

use sllvm::Error;
use sllvm::ErrorKind;
use sllvm::LlvmVersion;
use sllvm::initialize_targets;
use sllvm::is_supported_version;
use sllvm::llvm_version;
use sllvm::require_supported_version;
use sllvm::support::SUPPORTED_LLVM_MAJOR;
use sllvm::support::SUPPORTED_LLVM_MINOR;

@test
func runtime_llvm_version_links_and_matches_the_baseline() {
  let version = llvm_version();
  assert_eq!(version.major, SUPPORTED_LLVM_MAJOR);
  assert_eq!(version.minor, SUPPORTED_LLVM_MINOR);
  assert(is_supported_version(version));
  match require_supported_version(version) {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the runtime LLVM version must be supported"),
  }
  // A second call reports the same loaded library version.
  assert_eq!(llvm_version(), version);
}

@test
func version_formatting_is_stable() {
  let version = LlvmVersion { major: 23, minor: 1, patch: 5 };
  assert_eq!(format!("{}", version).as_str(), "23.1.5");
  assert_eq!(
    format!("{:?}", version).as_str(),
    "LlvmVersion { major: 23, minor: 1, patch: 5 }",
  );
}

@test
func unsupported_major_version_returns_unsupported_version() {
  let version = LlvmVersion { major: 22, minor: 1, patch: 9 };
  assert(!is_supported_version(version));
  match require_supported_version(version) {
    Result::Ok(_) => {
      panic("a different major version must be rejected");
    }
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::UnsupportedVersion);
      match error.message() {
        Option::Some(message) => {
          assert_eq!(
            message,
            "unsupported LLVM version 22.1.9; sllvm requires 23.1",
          );
        }
        Option::None => panic("the version error must carry a message"),
      }
    }
  }
}

@test
func unsupported_minor_version_returns_unsupported_version() {
  let version = LlvmVersion { major: 23, minor: 2, patch: 0 };
  assert(!is_supported_version(version));
  match require_supported_version(version) {
    Result::Ok(_) => {
      panic("a different minor version must be rejected");
    }
    Result::Err(error) => {
      let kind = error.kind();
      assert(kind == ErrorKind::UnsupportedVersion);
    }
  }
}

@test
func error_values_format_and_expose_kind_and_message() {
  let bare = Error::new(ErrorKind::NullHandle);
  let bare_kind = bare.kind();
  assert(bare_kind == ErrorKind::NullHandle);
  assert_eq!(format!("{}", bare).as_str(), "NullHandle");
  assert_eq!(
    format!("{:?}", bare).as_str(),
    "Error { kind: NullHandle, message: None }",
  );
  match bare.message() {
    Option::Some(_) => panic("a bare error has no message"),
    Option::None => {}
  }

  let detailed = Error::with_message(ErrorKind::InvalidArgument, "bad operand");
  let detailed_kind = detailed.kind();
  assert(detailed_kind == ErrorKind::InvalidArgument);
  assert_eq!(format!("{}", detailed).as_str(), "InvalidArgument: bad operand");
  assert_eq!(
    format!("{:?}", detailed).as_str(),
    "Error { kind: InvalidArgument, message: Some(\"bad operand\") }",
  );
  match detailed.message() {
    Option::Some(message) => assert_eq!(message, "bad operand"),
    Option::None => panic("the detailed error must carry its message"),
  }
}

@test
func target_initialization_is_idempotent() {
  match initialize_targets() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the first target initialization must succeed"),
  }
  match initialize_targets() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("repeated target initialization must succeed"),
  }
  // The module API exposes the same operation.
  match sllvm::targets::initialize() {
    Result::Ok(_) => {}
    Result::Err(_) => panic("the module target initialization must succeed"),
  }
}
