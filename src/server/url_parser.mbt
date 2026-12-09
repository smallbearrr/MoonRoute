// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/server/api/url_parser.hpp, src/server/api/url_parser.cpp

///|
pub fn parseURL(url : String) -> ParsedURL? {
  parseURLWithPosition(url).0
}

///|
pub fn parseURLPrefix(url : String) -> ParsedURL? {
  parseURLPrefixWithPosition(url).0
}

///|
pub fn parseURLWithPosition(url : String) -> (ParsedURL?, Int32) {
  parse_url_bytes(@utf8.encode(url), false)
}

///|
pub fn parseURLPrefixWithPosition(url : String) -> (ParsedURL?, Int32) {
  parse_url_bytes(@utf8.encode(url), true)
}

///|
fn parse_url_bytes(bytes : Bytes, prefix_only : Bool) -> (ParsedURL?, Int32) {
  let length = bytes.length()
  let position = @ref.Ref::new(0)
  if !consume_byte(bytes, length, position, b'/') {
    return (None, position.val)
  }
  let service_start = position.val
  while position.val < length && is_identifier(bytes[position.val]) {
    position.val += 1
  }
  if position.val == service_start {
    return (None, position.val)
  }
  let service_end = position.val
  if !consume_byte(bytes, length, position, b'/') ||
    !consume_byte(bytes, length, position, b'v') {
    return (None, position.val)
  }
  let version_start = position.val
  let mut version : UInt32 = 0
  while position.val < length && is_digit(bytes[position.val]) {
    let digit = (bytes[position.val].to_int() - b'0'.to_int()).to_uint()
    if version > (4294967295 - digit) / 10 {
      return (None, position.val)
    }
    version = version * 10 + digit
    position.val += 1
  }
  if position.val == version_start {
    return (None, position.val)
  }
  if !consume_byte(bytes, length, position, b'/') {
    return (None, position.val)
  }
  let profile_start = position.val
  while position.val < length && is_identifier(bytes[position.val]) {
    position.val += 1
  }
  if position.val == profile_start {
    return (None, position.val)
  }
  let profile_end = position.val
  let prefix_length = 1 +
    (service_end - service_start) +
    2 +
    position_digits(version) +
    1 +
    (profile_end - profile_start) +
    1
  let mut query_start = position.val
  if prefix_only {
    if position.val < length && bytes[position.val] == b'/' {
      position.val += 1
    }
    if position.val != length {
      return (None, position.val)
    }
  } else {
    if !consume_byte(bytes, length, position, b'/') {
      return (None, position.val)
    }
    query_start = position.val
    if position.val == length {
      return (None, position.val)
    }
    while position.val < length {
      if is_polyline_char(bytes[position.val]) ||
        is_query_extra(bytes[position.val]) {
        position.val += 1
      } else if bytes[position.val] == b'%' {
        position.val += 1
        if position.val >= length || !is_hex(bytes[position.val]) {
          return (None, position.val)
        }
        position.val += 1
        if position.val >= length || !is_hex(bytes[position.val]) {
          return (None, position.val)
        }
        position.val += 1
      } else {
        return (None, position.val)
      }
    }
  }
  let parsed : ParsedURL = {
    service: decode_ascii_or_utf8(bytes[service_start:service_end]),
    version,
    profile: decode_ascii_or_utf8(bytes[profile_start:profile_end]),
    query: if prefix_only {
      ""
    } else {
      decode_query(bytes[query_start:position.val])
    },
    prefix_length,
  }
  (Some(parsed), position.val)
}

///|
fn consume_byte(
  bytes : Bytes,
  length : Int32,
  position : @ref.Ref[Int32],
  expected : Byte,
) -> Bool {
  if position.val < length && bytes[position.val] == expected {
    position.val = position.val + 1
    true
  } else {
    false
  }
}

///|
fn decode_ascii_or_utf8(bytes : BytesView) -> String {
  @utf8.decode_lossy(bytes)
}

///|
fn decode_query(bytes : BytesView) -> String {
  let output : Array[Byte] = []
  let mut index = 0
  while index < bytes.length() {
    if bytes[index] == b'%' {
      let high = hex_value(bytes[index + 1])
      let low = hex_value(bytes[index + 2])
      output.push((high * 16 + low).to_byte())
      index += 3
    } else {
      output.push(bytes[index])
      index += 1
    }
  }
  @utf8.decode_lossy(Bytes::from_array(output[:]))
}

///|
fn hex_value(byte : Byte) -> Int32 {
  if byte >= b'0' && byte <= b'9' {
    byte.to_int() - b'0'.to_int()
  } else if byte >= b'a' && byte <= b'f' {
    byte.to_int() - b'a'.to_int() + 10
  } else {
    byte.to_int() - b'A'.to_int() + 10
  }
}

///|
fn is_identifier(byte : Byte) -> Bool {
  is_letter(byte) ||
  is_digit(byte) ||
  byte == b'_' ||
  byte == b'.' ||
  byte == b'~' ||
  byte == b':' ||
  byte == b'-'
}

///|
fn is_letter(byte : Byte) -> Bool {
  (byte >= b'a' && byte <= b'z') || (byte >= b'A' && byte <= b'Z')
}

///|
fn is_digit(byte : Byte) -> Bool {
  byte >= b'0' && byte <= b'9'
}

///|
fn is_hex(byte : Byte) -> Bool {
  is_digit(byte) ||
  (byte >= b'a' && byte <= b'f') ||
  (byte >= b'A' && byte <= b'F')
}

///|
fn is_polyline_char(byte : Byte) -> Bool {
  is_letter(byte) ||
  is_digit(byte) ||
  byte == b'_' ||
  byte == b'[' ||
  byte == b']' ||
  byte == b'{' ||
  byte == b'}' ||
  byte == b'@' ||
  byte == b'?' ||
  byte == b'|' ||
  byte == b'\\' ||
  byte == b'~' ||
  byte == b'`' ||
  byte == b'^'
}

///|
fn is_query_extra(byte : Byte) -> Bool {
  byte == b'=' ||
  byte == b',' ||
  byte == b';' ||
  byte == b':' ||
  byte == b'&' ||
  byte == b'(' ||
  byte == b')' ||
  byte == b'.' ||
  byte == b'-'
}

///|
fn position_digits(value : UInt32) -> Int32 {
  let mut digits = 1
  let mut remaining = value
  while remaining >= 10 {
    remaining = remaining / 10
    digits += 1
  }
  digits
}
