// Ported from Lua 5.4.7 (MIT): lua/src/lobject.c
//
// Copyright (C) 1994-2024 Lua.org, PUC-Rio.
//
// Permission is hereby granted, free of charge, to any person obtaining
// a copy of this software and associated documentation files (the
// "Software"), to deal in the Software without restriction, including
// without limitation the rights to use, copy, modify, merge, publish,
// distribute, sublicense, and/or sell copies of the Software, and to
// permit persons to whom the Software is furnished to do so, subject to
// the following conditions:
//
// The above copyright notice and this permission notice shall be
// included in all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
// MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
// IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
// CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
// TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
// SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

///|
fn valid_decimal_number(source : StringView) -> Bool {
  let length = source.length()
  let mut index = 0
  if index < length && (source[index] == '+' || source[index] == '-') {
    index += 1
  }
  let mut digits = 0
  while index < length && source[index] >= '0' && source[index] <= '9' {
    digits += 1
    index += 1
  }
  if index < length && source[index] == '.' {
    index += 1
    while index < length && source[index] >= '0' && source[index] <= '9' {
      digits += 1
      index += 1
    }
  }
  if digits == 0 {
    return false
  }
  if index < length && (source[index] == 'e' || source[index] == 'E') {
    index += 1
    if index < length && (source[index] == '+' || source[index] == '-') {
      index += 1
    }
    let exponent_start = index
    while index < length && source[index] >= '0' && source[index] <= '9' {
      index += 1
    }
    if index == exponent_start {
      return false
    }
  }
  index == length
}

///|
pub fn parse_number(text : Bytes) -> Number? {
  let mut start = 0
  let mut end = text.length()
  while start < end && is_lua_space(text[start].to_int()) {
    start += 1
  }
  while start < end && is_lua_space(text[end - 1].to_int()) {
    end -= 1
  }
  if start == end {
    return None
  }
  let negative = text[start] == b'-'
  let signed = negative || text[start] == b'+'
  let digits = if signed { start + 1 } else { start }
  if digits + 2 <= end &&
    text[digits] == b'0' &&
    (text[digits + 1].to_int() | 32) == 120 {
    return parse_hex_number(text[digits + 2:end], negative)
  }
  let source = @utf8.decode(text[start:end]) catch { _ => return None }
  if !valid_decimal_number(source[:]) {
    return None
  }
  let integral = !source.contains(".") &&
    !source.contains("e") &&
    !source.contains("E")
  if integral {
    match (Some(@string.parse_int64(source, radix=10)) catch { _ => None }) {
      Some(integer) => return Some(Int(integer))
      None => ()
    }
  }
  let value = @string.parse_double(source) catch { _ => @double.infinity }
  Some(
    Float(if negative && value == @double.infinity { -value } else { value }),
  )
}

///|
fn parse_hex_number(source : BytesView, negative : Bool) -> Number? {
  let length = source.length()
  let mut index = 0
  let mut integer = 0UL
  while index < length && hex_value(source[index].to_int()) >= 0 {
    integer = (integer << 4) | hex_value(source[index].to_int()).to_uint64()
    index += 1
  }
  if index == length {
    if index == 0 {
      return None
    }
    return Some(
      Int(
        (if negative { 0UL - integer } else { integer }).reinterpret_as_int64(),
      ),
    )
  }
  let result = parse_hex_fraction(source, index)
  result.map(fn(value) { Number::Float(if negative { -value } else { value }) })
}

///|
fn parse_hex_fraction(source : BytesView, point : Int32) -> Double? {
  let mut index = 0
  let mut digits = 0
  let mut exponent = 0L
  let mut leading_bits = 0UL
  let mut bit_count = 0
  let mut sticky = false
  while index < source.length() {
    let byte = source[index].to_int()
    if index == point && byte == 46 {
      index += 1
      continue
    }
    if index == point && (byte | 32) == 112 {
      break
    }
    let digit = hex_value(byte)
    if digit < 0 {
      break
    }
    if bit_count == 0 && digit != 0 {
      let highest = if digit >= 8 {
        3
      } else if digit >= 4 {
        2
      } else if digit >= 2 {
        1
      } else {
        0
      }
      let digit_position = index.to_int64()
      exponent = if digit_position < point.to_int64() {
        (point.to_int64() - digit_position - 1L) * 4L + highest.to_int64()
      } else {
        -(digit_position - point.to_int64()) * 4L + highest.to_int64()
      }
    }
    for bit = 3; bit >= 0; bit = bit - 1 {
      let set = (digit >> bit) & 1
      if bit_count < 54 {
        if bit_count > 0 || set != 0 {
          leading_bits = (leading_bits << 1) | set.to_uint64()
          bit_count += 1
        }
      } else if set != 0 {
        sticky = true
      }
    }
    digits += 1
    index += 1
  }
  if digits == 0 {
    return None
  }
  if index < source.length() {
    if (source[index].to_int() | 32) != 112 {
      return None
    }
    index += 1
    let mut negative_exponent = false
    if source.get(index) is Some(b'-' | b'+') {
      negative_exponent = source[index] == b'-'
      index += 1
    }
    let start = index
    let mut explicit_exponent = 0L
    while index < source.length() && is_digit(source[index].to_int()) {
      explicit_exponent = (explicit_exponent * 10L +
      (source[index].to_int() - 48).to_int64()).min(10000000000L)
      index += 1
    }
    if index == start || index != source.length() {
      return None
    }
    exponent += if negative_exponent {
      -explicit_exponent
    } else {
      explicit_exponent
    }
  }
  if bit_count == 0 || exponent < -1075L {
    return Some(0.0)
  }
  if exponent > 1023L {
    return Some(@double.infinity)
  }
  // Round once at the destination precision, including subnormal values.
  let significand = leading_bits << (54 - bit_count)
  let precision = (exponent + 1075L).min(53L).to_int()
  let discarded = 54 - precision
  let mut rounded = significand >> discarded
  let halfway = 1UL << (discarded - 1)
  let tail = significand & ((1UL << discarded) - 1UL)
  if tail > halfway || (tail == halfway && (sticky || (rounded & 1UL) != 0UL)) {
    rounded += 1UL
  }
  Some(@math.scalbn(rounded.to_double(), exponent.to_int() + 1 - precision))
}
