// Acceptance tests for the standalone example packages under examples/.
// Each example is built and run in release mode through `seal run -p <name>`;
// the suite checks both the exit status and a marker in captured stdout.

use std::process::Command;

func contains_bytes(haystack: *[u8], needle: *str) -> bool {
  let pattern = needle.as_bytes();
  if pattern.len() == 0usize {
    return true;
  }
  if haystack.len() < pattern.len() {
    return false;
  }
  let limit = haystack.len() - pattern.len();
  let mut start = 0usize;
  while start <= limit {
    let mut offset = 0usize;
    let mut matched = true;
    while offset < pattern.len() {
      if haystack[start + offset] != pattern[offset] {
        matched = false;
        break;
      }
      offset += 1usize;
    }
    if matched {
      return true;
    }
    start += 1usize;
  }
  false
}

func run_example(package: *str, marker: *str) {
  let mut command = Command::new("seal");
  command = command
    .arg("run")
    .arg("-p")
    .arg(package)
    .arg("--release")
    .arg("--offline")
    .arg("--color=never");
  let output = match command.output() {
    Result::Ok(value) => value,
    Result::Err(_) => panic("the seal command must start for example acceptance"),
  };
  match output.status().code() {
    Option::Some(code) => {
      if code.value() != 0 {
        panic(
          format!(
            "example {} exited with status {}",
            package,
            code.value(),
          )
          .as_str(),
        );
      }
    }
    Option::None => panic("the seal command must exit normally"),
  }
  if !contains_bytes(output.stdout(), marker) {
    panic(
      format!(
        "example {} stdout is missing the expected marker: {}",
        package,
        marker,
      )
      .as_str(),
    );
  }
}

@test
func examples_acceptance_minimal_ir() {
  run_example("minimal-ir", "minimal-ir: answer returns i32 42");
}

@test
func examples_acceptance_kaleidoscope() {
  run_example(
    "kaleidoscope",
    "kaleidoscope: emitted native object to /tmp/sllvm-example-kaleidoscope.o",
  );
}

@test
func examples_acceptance_debug_info() {
  run_example(
    "debug-info",
    "debug-info: attached DWARF compile unit and subprogram",
  );
}

@test
func examples_acceptance_target_layout() {
  run_example(
    "target-layout",
    "target-layout: default intptr type is i64",
  );
}

@test
func examples_acceptance_pass_pipeline() {
  run_example(
    "pass-pipeline",
    "pass-pipeline: O2 kept a valid fold_me function",
  );
}

@test
func examples_acceptance_error_handling() {
  run_example(
    "error-handling",
    "error-handling: recovered module still verifies",
  );
}

@test
func examples_acceptance_jit_repl() {
  run_example(
    "jit-repl",
    "jit-repl: executed 3 expression(s) with LLJIT",
  );
}
