//! Parser helpers for LLVM's printed debug metadata text.
//!
//! LLVM 23.1 has no C getters for many debug metadata fields. The public
//! `debug` module reads those fields from `Metadata::print_to_string()` using
//! this quote-aware, parenthesis-aware parser. All failures return typed
//! `ErrorKind::InvalidArgument` errors; malformed text is never ignored.

module debug;

use enums::DebugFlag;
use enums::DebugFlags;
use error::Error;
use error::ErrorKind;
use std::result::Result;
use std::str::from_utf8_checked;
use std::string::String;
use std::vec::Vec;

func debug_byte_is_space(value: u8) -> bool {
  value == 32u8 || value == 9u8 || value == 10u8 || value == 13u8
}

func debug_trim_bounds(
  bytes: *[u8],
  start: usize,
  end: usize,
) -> (usize, usize) {
  let mut left = start;
  let mut right = end;
  while left < right && debug_byte_is_space(bytes[left]) {
    left += 1usize;
  }
  while right > left && debug_byte_is_space(bytes[right - 1usize]) {
    right -= 1usize;
  }
  (left, right)
}

func debug_range_eq(
  bytes: *[u8],
  start: usize,
  end: usize,
  literal: *str,
) -> bool {
  if end < start {
    return false;
  }
  let expected = literal.as_bytes();
  if (end - start) != expected.len() {
    return false;
  }
  let mut index = 0usize;
  while index < expected.len() {
    if bytes[start + index] != expected[index] {
      return false;
    }
    index += 1usize;
  }
  true
}

func debug_range_string(
  bytes: *[u8],
  start: usize,
  end: usize,
) -> Result<String, Error> {
  if end < start {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata text range is invalid",
    ));
  }
  let mut output = match Vec::<u8>::try_with_capacity(end - start) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = start;
  while index < end {
    output.push(bytes[index]);
    index += 1usize;
  }
  let slice = output.as_slice();
  match from_utf8_checked(slice) {
    Result::Ok(text) => match String::from_str(text) {
      Result::Ok(copy) => Result::Ok(copy),
      Result::Err(_) => {
        Result::Err(Error::new(ErrorKind::AllocationFailed))
      }
    },
    Result::Err(_) => Result::Err(Error::with_message(
      ErrorKind::InvalidUtf8,
      "debug metadata text is not valid UTF-8",
    )),
  }
}

func debug_hex_digit(value: u8) -> Result<u8, Error> {
  if value >= 48u8 && value <= 57u8 {
    return Result::Ok(value - 48u8);
  }
  if value >= 65u8 && value <= 70u8 {
    return Result::Ok(value - 55u8);
  }
  if value >= 97u8 && value <= 102u8 {
    return Result::Ok(value - 87u8);
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "invalid escape in debug metadata text",
  ))
}

func debug_unescape_range(
  bytes: *[u8],
  start: usize,
  end: usize,
) -> Result<String, Error> {
  if end < start {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata string range is invalid",
    ));
  }
  let mut output = match Vec::<u8>::try_with_capacity(end - start) {
    Result::Ok(value) => value,
    Result::Err(_) => {
      return Result::Err(Error::new(ErrorKind::AllocationFailed));
    }
  };
  let mut index = start;
  while index < end {
    let byte = bytes[index];
    if byte != 92u8 {
      output.push(byte);
      index += 1usize;
    } else {
      if index + 1usize >= end {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "invalid escape in debug metadata text",
        ));
      }
      let next = bytes[index + 1usize];
      if next == 92u8 {
        output.push(92u8);
        index += 2usize;
      } else if next == 34u8 {
        output.push(34u8);
        index += 2usize;
      } else if next == 110u8 {
        output.push(10u8);
        index += 2usize;
      } else if next == 116u8 {
        output.push(9u8);
        index += 2usize;
      } else if next == 114u8 {
        output.push(13u8);
        index += 2usize;
      } else {
        if index + 2usize >= end {
          return Result::Err(Error::with_message(
            ErrorKind::InvalidArgument,
            "invalid escape in debug metadata text",
          ));
        }
        let high = match debug_hex_digit(next) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        let low = match debug_hex_digit(bytes[index + 2usize]) {
          Result::Ok(value) => value,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        output.push((high << 4u8) | low);
        index += 3usize;
      }
    }
  }
  let slice = output.as_slice();
  match from_utf8_checked(slice) {
    Result::Ok(text) => match String::from_str(text) {
      Result::Ok(copy) => Result::Ok(copy),
      Result::Err(_) => {
        Result::Err(Error::new(ErrorKind::AllocationFailed))
      }
    },
    Result::Err(_) => Result::Err(Error::with_message(
      ErrorKind::InvalidUtf8,
      "debug metadata string is not valid UTF-8",
    )),
  }
}

/// Finds the parenthesized body of `!<keyword>(...)` in printed metadata
/// text and returns `(body_start, body_end)`.
func debug_find_body(
  text: *str,
  keyword: *str,
) -> Result<(usize, usize), Error> {
  let bytes = text.as_bytes();
  let wanted = keyword.as_bytes();
  let mut index = 0usize;
  while index < bytes.len() {
    if bytes[index] == 33u8 {
      let name_start = index + 1usize;
      let name_end = name_start + wanted.len();
      if name_end < bytes.len()
        && debug_range_eq(bytes, name_start, name_end, keyword)
        && bytes[name_end] == 40u8
      {
        let body_start = name_end + 1usize;
        let mut cursor = body_start;
        let mut depth = 1u32;
        let mut in_quotes = false;
        let mut escaped = false;
        while cursor < bytes.len() {
          let byte = bytes[cursor];
          if in_quotes {
            if escaped {
              escaped = false;
            } else if byte == 92u8 {
              escaped = true;
            } else if byte == 34u8 {
              in_quotes = false;
            }
          } else if byte == 34u8 {
            in_quotes = true;
          } else if byte == 40u8 {
            depth += 1u32;
          } else if byte == 41u8 {
            depth -= 1u32;
            if depth == 0u32 {
              return Result::Ok((body_start, cursor));
            }
          }
          cursor += 1usize;
        }
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "debug metadata text is malformed",
        ));
      }
    }
    index += 1usize;
  }
  Result::Err(Error::with_message(
    ErrorKind::InvalidArgument,
    "debug metadata text has an unexpected kind",
  ))
}

/// Returns the trimmed raw value of field `field` in `!<keyword>(...)`.
func debug_printed_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<Option<String>, Error> {
  let bounds = match debug_find_body(text, keyword) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let body_start = bounds.0;
  let body_end = bounds.1;
  let bytes = text.as_bytes();
  let mut index = body_start;
  while index < body_end {
    while index < body_end
      && (debug_byte_is_space(bytes[index]) || bytes[index] == 44u8)
    {
      index += 1usize;
    }
    if index >= body_end {
      break;
    }
    let name_start = index;
    while index < body_end && bytes[index] != 58u8 && bytes[index] != 44u8 {
      index += 1usize;
    }
    if index >= body_end || bytes[index] != 58u8 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug metadata field is malformed",
      ));
    }
    let name_bounds = debug_trim_bounds(bytes, name_start, index);
    let name_start_trim = name_bounds.0;
    let name_end_trim = name_bounds.1;
    index += 1usize; // skip ':'
    let value_start = index;
    let mut depth = 0u32;
    let mut in_quotes = false;
    let mut escaped = false;
    while index < body_end {
      let byte = bytes[index];
      if in_quotes {
        if escaped {
          escaped = false;
        } else if byte == 92u8 {
          escaped = true;
        } else if byte == 34u8 {
          in_quotes = false;
        }
        index += 1usize;
      } else if byte == 34u8 {
        in_quotes = true;
        index += 1usize;
      } else if byte == 40u8 {
        depth += 1u32;
        index += 1usize;
      } else if byte == 41u8 {
        if depth == 0u32 {
          break;
        }
        depth -= 1u32;
        index += 1usize;
      } else if byte == 44u8 && depth == 0u32 {
        break;
      } else {
        index += 1usize;
      }
    }
    let value_bounds = debug_trim_bounds(bytes, value_start, index);
    if debug_range_eq(bytes, name_start_trim, name_end_trim, field) {
      let value = match debug_range_string(
        bytes,
        value_bounds.0,
        value_bounds.1,
      ) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      return Result::Ok(Option::Some(value));
    }
  }
  Result::Ok(Option::None)
}

/// Parses a quoted string field.
func debug_string_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<Option<String>, Error> {
  let raw = match debug_printed_field(text, keyword, field) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw {
    Option::None => Result::Ok(Option::None),
    Option::Some(value) => {
      let bytes = value.as_bytes();
      if bytes.len() < 2usize
        || bytes[0] != 34u8
        || bytes[bytes.len() - 1usize] != 34u8
      {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "debug metadata string field is malformed",
        ));
      }
      let unescaped = match debug_unescape_range(
        bytes,
        1usize,
        bytes.len() - 1usize,
      ) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      Result::Ok(Option::Some(unescaped))
    }
  }
}

func debug_parse_u64(raw: *str) -> Result<u64, Error> {
  let bytes = raw.as_bytes();
  if bytes.len() == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata number field is malformed",
    ));
  }
  let mut value = 0u64;
  let mut index = 0usize;
  while index < bytes.len() {
    let byte = bytes[index];
    if byte < 48u8 || byte > 57u8 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug metadata number field is malformed",
      ));
    }
    if value > 1844674407370955161u64 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug metadata number field overflows u64",
      ));
    }
    let digit = (byte - 48u8) as u64;
    if value * 10u64 > 18446744073709551615u64 - digit {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug metadata number field overflows u64",
      ));
    }
    value = value * 10u64 + digit;
    index += 1usize;
  }
  Result::Ok(value)
}

func debug_parse_i64(raw: *str) -> Result<i64, Error> {
  let bytes = raw.as_bytes();
  if bytes.len() == 0usize {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata number field is malformed",
    ));
  }
  let negative = bytes[0] == 45u8;
  let start = if negative { 1usize } else { 0usize };
  if start >= bytes.len() {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata number field is malformed",
    ));
  }
  let body = match debug_range_string(bytes, start, bytes.len()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let magnitude = match debug_parse_u64(body.as_str()) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  if negative {
    if magnitude > 9223372036854775808u64 {
      return Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug metadata number field overflows i64",
      ));
    }
    if magnitude == 9223372036854775808u64 {
      return Result::Ok(-9223372036854775808i64);
    }
    return Result::Ok(-(magnitude as i64));
  }
  if magnitude > 9223372036854775807u64 {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata number field overflows i64",
    ));
  }
  Result::Ok(magnitude as i64)
}

/// Parses a signed integer field, accepting an `i64 `-style constant prefix.
func debug_i64_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<Option<i64>, Error> {
  let raw = match debug_printed_field(text, keyword, field) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw {
    Option::None => Result::Ok(Option::None),
    Option::Some(value) => {
      if debug_range_eq(
        value.as_bytes(),
        0usize,
        value.as_bytes().len(),
        "null",
      ) {
        return Result::Ok(Option::None);
      }
      let bytes = value.as_bytes();
      let mut start = 0usize;
      if bytes.len() > 2usize && bytes[0] == 105u8 {
        let mut space = 0usize;
        while space < bytes.len() && bytes[space] != 32u8 {
          space += 1usize;
        }
        if space < bytes.len() {
          start = space + 1usize;
          while start < bytes.len() && bytes[start] == 32u8 {
            start += 1usize;
          }
        }
      }
      if start == 0usize {
        let parsed = match debug_parse_i64(value.as_str()) {
          Result::Ok(item) => item,
          Result::Err(error) => {
            return Result::Err(error);
          }
        };
        return Result::Ok(Option::Some(parsed));
      }
      let body = match debug_range_string(bytes, start, bytes.len()) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let parsed = match debug_parse_i64(body.as_str()) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      Result::Ok(Option::Some(parsed))
    }
  }
}

/// Parses a constant integer value such as `i32 5` or `i64 -7`.
func debug_parse_constant_i64(raw: *str) -> Result<i64, Error> {
  let bytes = raw.as_bytes();
  let bounds = debug_trim_bounds(bytes, 0usize, bytes.len());
  let mut start = bounds.0;
  let end = bounds.1;
  if end > start + 2usize && bytes[start] == 105u8 {
    let mut space = start;
    while space < end && bytes[space] != 32u8 {
      space += 1usize;
    }
    if space < end {
      start = space + 1usize;
      while start < end && bytes[start] == 32u8 {
        start += 1usize;
      }
    }
  }
  if start >= end {
    return Result::Err(Error::with_message(
      ErrorKind::InvalidArgument,
      "debug metadata number field is malformed",
    ));
  }
  let body = match debug_range_string(bytes, start, end) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  debug_parse_i64(body.as_str())
}

/// Parses an unsigned integer field.
func debug_u64_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<Option<u64>, Error> {
  let raw = match debug_printed_field(text, keyword, field) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw {
    Option::None => Result::Ok(Option::None),
    Option::Some(value) => {
      let parsed = match debug_parse_u64(value.as_str()) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      Result::Ok(Option::Some(parsed))
    }
  }
}

/// Parses a u32 field, rejecting values that do not fit.
func debug_u32_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<Option<u32>, Error> {
  let raw = match debug_u64_field(text, keyword, field) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw {
    Option::None => Result::Ok(Option::None),
    Option::Some(value) => {
      if value > 4294967295u64 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "debug metadata number field overflows u32",
        ));
      }
      Result::Ok(Option::Some(value as u32))
    }
  }
}

/// Parses a boolean field.
func debug_bool_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<Option<bool>, Error> {
  let raw = match debug_printed_field(text, keyword, field) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw {
    Option::None => Result::Ok(Option::None),
    Option::Some(value) => {
      let bytes = value.as_bytes();
      if debug_range_eq(bytes, 0usize, bytes.len(), "true") {
        return Result::Ok(Option::Some(true));
      }
      if debug_range_eq(bytes, 0usize, bytes.len(), "false") {
        return Result::Ok(Option::Some(false));
      }
      Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        "debug metadata boolean field is malformed",
      ))
    }
  }
}

/// Parses a `DIFlag... | DIFlag...` flags field; an absent field is empty.
func debug_flags_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<DebugFlags, Error> {
  let raw = match debug_printed_field(text, keyword, field) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let value = match raw {
    Option::None => { return Result::Ok(DebugFlags::none()); },
    Option::Some(item) => item,
  };
  let bytes = value.as_bytes();
  let mut flags = DebugFlags::none();
  let mut start = 0usize;
  let mut index = 0usize;
  while index <= bytes.len() {
    if index == bytes.len() || bytes[index] == 124u8 {
      let bounds = debug_trim_bounds(bytes, start, index);
      if bounds.0 == bounds.1 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "debug metadata flags field is malformed",
        ));
      }
      let token = match debug_range_string(bytes, bounds.0, bounds.1) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      let flag = match DebugFlag::from_ir_name(token.as_str()) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      flags = flags.with(flag);
      start = index + 1usize;
    }
    index += 1usize;
  }
  Result::Ok(flags)
}

/// Reports whether a pipe-separated token list contains `token`.
func debug_token_present(raw: *str, token: *str) -> bool {
  let bytes = raw.as_bytes();
  let mut start = 0usize;
  let mut index = 0usize;
  while index <= bytes.len() {
    if index == bytes.len() || bytes[index] == 124u8 {
      let bounds = debug_trim_bounds(bytes, start, index);
      if debug_range_eq(bytes, bounds.0, bounds.1, token) {
        return true;
      }
      start = index + 1usize;
    }
    index += 1usize;
  }
  false
}

/// Returns the comma-separated elements of a printed `!DIExpression(...)`.
func debug_expression_elements(text: *str) -> Result<Vec<String>, Error> {
  let bounds = match debug_find_body(text, "DIExpression") {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  let body_start = bounds.0;
  let body_end = bounds.1;
  let bytes = text.as_bytes();
  let mut output = Vec::<String>::new();
  let bounds_trim = debug_trim_bounds(bytes, body_start, body_end);
  if bounds_trim.0 == bounds_trim.1 {
    return Result::Ok(output);
  }
  let mut index = body_start;
  let mut start = body_start;
  let mut depth = 0u32;
  let mut in_quotes = false;
  let mut escaped = false;
  while index <= body_end {
    let at_end = index == body_end;
    let byte = if at_end { 0u8 } else { bytes[index] };
    if !at_end && in_quotes {
      if escaped {
        escaped = false;
      } else if byte == 92u8 {
        escaped = true;
      } else if byte == 34u8 {
        in_quotes = false;
      }
      index += 1usize;
    } else if !at_end && byte == 34u8 {
      in_quotes = true;
      index += 1usize;
    } else if !at_end && byte == 40u8 {
      depth += 1u32;
      index += 1usize;
    } else if !at_end && byte == 41u8 {
      depth -= 1u32;
      index += 1usize;
    } else if at_end || (byte == 44u8 && depth == 0u32) {
      let token_bounds = debug_trim_bounds(bytes, start, index);
      if token_bounds.0 == token_bounds.1 {
        return Result::Err(Error::with_message(
          ErrorKind::InvalidArgument,
          "debug expression has an empty element",
        ));
      }
      let element = match debug_range_string(
        bytes,
        token_bounds.0,
        token_bounds.1,
      ) {
        Result::Ok(item) => item,
        Result::Err(error) => {
          return Result::Err(error);
        }
      };
      output.push(element);
      start = index + 1usize;
      index += 1usize;
    } else {
      index += 1usize;
    }
  }
  Result::Ok(output)
}

/// Requires a field to be present, returning its raw value.
func debug_required_field(
  text: *str,
  keyword: *str,
  field: *str,
) -> Result<String, Error> {
  let raw = match debug_printed_field(text, keyword, field) {
    Result::Ok(value) => value,
    Result::Err(error) => {
      return Result::Err(error);
    }
  };
  match raw {
    Option::Some(value) => Result::Ok(value),
    Option::None => {
      let message = format!("debug metadata is missing field {}", field);
      Result::Err(Error::with_message(
        ErrorKind::InvalidArgument,
        message.as_str(),
      ))
    }
  }
}
