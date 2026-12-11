// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/base64.hpp

///|
pub fn encode_base64(input : Array[Byte]) -> String {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".to_array()
  let output = StringBuilder()
  let mut index = 0
  while index < input.length() {
    let remaining = input.length() - index
    let first = input[index].to_int()
    let second = if remaining > 1 { input[index + 1].to_int() } else { 0 }
    let third = if remaining > 2 { input[index + 2].to_int() } else { 0 }
    output.write_char(alphabet[first >> 2])
    output.write_char(alphabet[((first & 3) << 4) | (second >> 4)])
    if remaining > 1 {
      output.write_char(alphabet[((second & 15) << 2) | (third >> 6)])
    } else {
      output.write_char('=')
    }
    if remaining > 2 {
      output.write_char(alphabet[third & 63])
    } else {
      output.write_char('=')
    }
    index = index + 3
  }
  output.to_string()
}

///|
pub(open) trait Base64Bytewise {
  fn to_base64_bytes(Self) -> Array[Byte]
  fn from_base64_bytes(Array[Byte]) -> Self
}

///|
pub impl Base64Bytewise for Array[Byte] with fn to_base64_bytes(self) {
  self
}

///|
pub impl Base64Bytewise for Array[Byte] with fn from_base64_bytes(bytes) {
  bytes
}

///|
pub impl Base64Bytewise for UInt32 with fn to_base64_bytes(self) {
  [
    (self & 0xff).to_byte(),
    ((self >> 8) & 0xff).to_byte(),
    ((self >> 16) & 0xff).to_byte(),
    ((self >> 24) & 0xff).to_byte(),
  ]
}

///|
pub impl Base64Bytewise for UInt32 with fn from_base64_bytes(bytes) {
  bytes[0].to_uint() |
  (bytes[1].to_uint() << 8) |
  (bytes[2].to_uint() << 16) |
  (bytes[3].to_uint() << 24)
}

///|
pub fn[T : Base64Bytewise] encode_base64_bytewise(input : T) -> String {
  encode_base64(input.to_base64_bytes())
}

///|
pub fn decode_base64(encoded : String) -> Array[Byte] raise @base.Exception {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".to_array()
  let input = encoded.to_array()
  let output : Array[Byte] = []
  let mut index = 0
  while index < input.length() {
    let remaining = input.length() - index
    let values = [0, 0, 0, 0]
    let mut padding = 0
    let group_size = if remaining < 4 { remaining } else { 4 }
    for offset in 0..<group_size {
      let character = input[index + offset]
      if character == '=' {
        padding = padding + 1
      } else {
        let mut alphabet_index = 0
        while alphabet_index < alphabet.length() &&
              alphabet[alphabet_index] != character {
          alphabet_index = alphabet_index + 1
        }
        if alphabet_index == alphabet.length() {
          raise @base.exception("invalid base64 character")
        }
        values[offset] = alphabet_index
      }
    }
    if group_size == 1 {
      break
    }
    output.push(((values[0] << 2) | (values[1] >> 4)).to_byte())
    if group_size > 2 && padding < 2 {
      output.push((((values[1] & 15) << 4) | (values[2] >> 2)).to_byte())
    }
    if group_size > 3 && padding == 0 {
      output.push((((values[2] & 3) << 6) | values[3]).to_byte())
    }
    index = index + group_size
  }
  output
}

///|
pub fn[T : Base64Bytewise] decode_base64_bytewise(
  encoded : String,
) -> T raise @base.Exception {
  T::from_base64_bytes(decode_base64(encoded))
}
