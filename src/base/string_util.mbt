// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/string_util.hpp

///|
pub fn requires_json_string_escaping(input : String) -> Bool {
  for character in input {
    if character == '"' || character == '\\' || character.to_int() < 32 {
      return true
    }
  }
  false
}

///|
pub fn escape_json_string(input : String, output : StringBuilder) -> Unit {
  for character in input {
    match character {
      '\\' => output.write_string("\\\\")
      '"' => output.write_string("\\\"")
      '/' => output.write_string("\\/")
      '\b' => output.write_string("\\b")
      '\f' => output.write_string("\\f")
      '\n' => output.write_string("\\n")
      '\r' => output.write_string("\\r")
      '\t' => output.write_string("\\t")
      _ => output.write_char(character)
    }
  }
}

///|
pub fn uri_decode(input : String) -> String {
  let bytes = @utf8.encode(input)
  let output : Array[Byte] = []
  let mut index = 0
  while index < bytes.length() {
    if bytes[index] == b'%' && index + 2 < bytes.length() {
      match (hex_value(bytes[index + 1]), hex_value(bytes[index + 2])) {
        (Some(high), Some(low)) => {
          output.push((high * 16 + low).to_byte())
          index += 3
        }
        _ => {
          output.push(bytes[index])
          index += 1
        }
      }
    } else {
      output.push(bytes[index])
      index += 1
    }
  }
  @utf8.decode_lossy(Bytes::from_array(output[:]))
}

///|
pub fn uri_decode_in_place(uri : Ref[String]) -> Int32 {
  uri.val = uri_decode(uri.val)
  @utf8.encode(uri.val).length()
}

///|
fn hex_value(byte : Byte) -> Int32? {
  if byte >= b'0' && byte <= b'9' {
    Some(byte.to_int() - b'0'.to_int())
  } else if byte >= b'a' && byte <= b'f' {
    Some(byte.to_int() - b'a'.to_int() + 10)
  } else if byte >= b'A' && byte <= b'F' {
    Some(byte.to_int() - b'A'.to_int() + 10)
  } else {
    None
  }
}
