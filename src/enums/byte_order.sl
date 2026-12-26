//! LLVM data-layout byte ordering.

module enums;

/// Byte ordering of a target data layout, mirroring `LLVMByteOrdering`.
public enum ByteOrder {
  /// Most-significant byte first.
  BigEndian,
  /// Least-significant byte first.
  LittleEndian,
  /// A byte-order code not defined by this LLVM baseline.
  Unknown(u32),
}

impl Copy for ByteOrder {}

impl Clone for ByteOrder {
  func clone(self: *ByteOrder) -> ByteOrder {
    *self
  }
}

impl PartialEq for ByteOrder {
  func eq(self: *ByteOrder, other: *ByteOrder) -> bool {
    match *self {
      ByteOrder::Unknown(code) => match *other {
        ByteOrder::Unknown(other_code) => code == other_code,
        _ => false,
      },
      _ => match *other {
        ByteOrder::Unknown(_) => false,
        _ => (*self).code() == (*other).code(),
      },
    }
  }
}

impl Eq for ByteOrder {}

impl ByteOrder {
  /// Returns the numeric `LLVMByteOrdering` code.
  public func code(self: *ByteOrder) -> u32 {
    match *self {
      ByteOrder::BigEndian => 0u32,
      ByteOrder::LittleEndian => 1u32,
      ByteOrder::Unknown(code) => code,
    }
  }

  /// Returns the stable developer-facing name.
  public func name(self: *ByteOrder) -> *str {
    match *self {
      ByteOrder::BigEndian => "BigEndian",
      ByteOrder::LittleEndian => "LittleEndian",
      ByteOrder::Unknown(_) => "Unknown",
    }
  }
}
