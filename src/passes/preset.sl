//! Standard optimization pipeline presets.

module passes;

/// Standard New Pass Manager optimization presets.
///
/// Each variant names the matching `default<...>` pipeline string in LLVM's
/// pass-pipeline syntax. `Os` and `Oz` remain first-class presets on LLVM 23:
/// the runner applies `optsize` or `minsize` to every defined function and
/// executes `default<O2>`, because LLVM 23 removed `default<Os>` and
/// `default<Oz>` as standalone pipeline tokens.
public enum PassPipelinePreset {
  /// Disable optimization (`default<O0>`).
  O0,
  /// Optimize for compile time and moderate speed (`default<O1>`).
  O1,
  /// Standard optimization pipeline (`default<O2>`).
  O2,
  /// Aggressive optimization pipeline (`default<O3>`).
  O3,
  /// Optimize for code size; applies `optsize` with `default<O2>`.
  Os,
  /// Minimize code size; applies `minsize` with `default<O2>`.
  Oz,
}

impl Copy for PassPipelinePreset {}

impl Clone for PassPipelinePreset {
  func clone(self: *PassPipelinePreset) -> PassPipelinePreset {
    *self
  }
}

impl PartialEq for PassPipelinePreset {
  func eq(
    self: *PassPipelinePreset,
    other: *PassPipelinePreset,
  ) -> bool {
    match *self {
      PassPipelinePreset::O0 => match *other {
        PassPipelinePreset::O0 => true,
        _ => false,
      },
      PassPipelinePreset::O1 => match *other {
        PassPipelinePreset::O1 => true,
        _ => false,
      },
      PassPipelinePreset::O2 => match *other {
        PassPipelinePreset::O2 => true,
        _ => false,
      },
      PassPipelinePreset::O3 => match *other {
        PassPipelinePreset::O3 => true,
        _ => false,
      },
      PassPipelinePreset::Os => match *other {
        PassPipelinePreset::Os => true,
        _ => false,
      },
      PassPipelinePreset::Oz => match *other {
        PassPipelinePreset::Oz => true,
        _ => false,
      },
    }
  }
}

impl Eq for PassPipelinePreset {}

impl PassPipelinePreset {
  /// Returns the canonical `default<...>` pipeline string for this preset.
  ///
  /// `Os` returns `default<Os>` and `Oz` returns `default<Oz>`. The runner
  /// recognizes those exact strings and executes them with LLVM 23's
  /// documented `optsize` or `minsize` attribute behavior.
  public func pipeline(self: *PassPipelinePreset) -> *str {
    match *self {
      PassPipelinePreset::O0 => "default<O0>",
      PassPipelinePreset::O1 => "default<O1>",
      PassPipelinePreset::O2 => "default<O2>",
      PassPipelinePreset::O3 => "default<O3>",
      PassPipelinePreset::Os => "default<Os>",
      PassPipelinePreset::Oz => "default<Oz>",
    }
  }

  /// Returns the stable short name of this preset.
  public func name(self: *PassPipelinePreset) -> *str {
    match *self {
      PassPipelinePreset::O0 => "O0",
      PassPipelinePreset::O1 => "O1",
      PassPipelinePreset::O2 => "O2",
      PassPipelinePreset::O3 => "O3",
      PassPipelinePreset::Os => "Os",
      PassPipelinePreset::Oz => "Oz",
    }
  }
}
