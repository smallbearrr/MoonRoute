// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/json_renderer.hpp

///|
/// Renders JSON values. Object member order is unspecified.
pub struct Renderer {
  priv output : &Logger
}

///|
pub fn Renderer::new(output : &Logger) -> Renderer {
  { output, }
}

///|
priv struct ByteOutput(@buffer.Buffer)

///|
impl Logger for ByteOutput with fn write_view(self, text) {
  self.0.write_string_utf8(text)
}

///|
pub fn Renderer::new_bytes(output : @buffer.Buffer) -> Renderer {
  Renderer::new(ByteOutput(output))
}

///|
pub fn Renderer::render(self : Renderer, value : Value) -> Unit {
  render_value(self.output, value)
}

///|
/// Appends a JSON object. Object member order is unspecified.
pub fn render(output : &Logger, object : Object) -> Unit {
  render_value(output, Value::Object(object))
}

///|
/// Appends a JSON object as UTF-8. Object member order is unspecified.
pub fn render_bytes(output : @buffer.Buffer, object : Object) -> Unit {
  Renderer::new_bytes(output).render(Value::Object(object))
}

///|
fn render_value(output : &Logger, value : Value) -> Unit {
  match value {
    Value::String(string) => {
      output.write_char('"')
      if @base.requires_json_string_escaping(string.value) {
        let escaped = StringBuilder()
        @base.escape_json_string(string.value, escaped)
        output.write_string(escaped.to_string())
      } else {
        output.write_string(string.value)
      }
      output.write_char('"')
    }
    Value::Number(number) => render_number(output, number.value)
    Value::Object(object) => {
      output.write_char('{')
      let mut first = true
      for key, item in object.values {
        if !first {
          output.write_char(',')
        }
        first = false
        output.write_char('"')
        output.write_string(key)
        output.write_string("\":")
        render_value(output, item)
      }
      output.write_char('}')
    }
    Value::Array(array) => {
      output.write_char('[')
      for index, item in array.values {
        if index > 0 {
          output.write_char(',')
        }
        render_value(output, item)
      }
      output.write_char(']')
    }
    Value::True(_) => output.write_string("true")
    Value::False(_) => output.write_string("false")
    Value::Null(_) => output.write_string("null")
  }
}

///|
fn render_number(output : &Logger, value : Double) -> Unit {
  if !value.is_finite() {
    output.write_string("null")
  } else if value >= 0.0 &&
    value <= 9_007_199_254_740_992.0 &&
    value.trunc() == value {
    output.write_string(value.to_uint64().to_string())
  } else {
    output.write_string(format_general_10(value))
  }
}

///|
fn format_general_10(value : Double) -> String {
  match format_shortest_general_10(value) {
    Some(shortest) => return shortest
    None => ()
  }
  format_general_10_exact(value)
}

///|
/// A shortest round-trip decimal with at most ten significant digits is
/// already the correctly rounded ten-digit representation.  Reusing it avoids
/// constructing the arbitrary-precision quotient for the common case.
fn format_shortest_general_10(value : Double) -> String? {
  // Subnormal values do not have the normal relative ulp bound.  Their
  // shortest decimal can be too short for a correctly rounded ten-digit form.
  let exponent_bits = (value.abs().reinterpret_as_uint64() >> 52) & 0x7ffUL
  if exponent_bits == 0UL {
    return None
  }
  let text = value.to_string()
  let mut start = 0
  let negative = text.length() > 0 && text[0] == '-'
  if negative {
    start = 1
  }
  let mut exponent = 0
  let mut exponent_at = text.length()
  for index = start; index < text.length(); index = index + 1 {
    if text[index] == 'e' || text[index] == 'E' {
      exponent_at = index
      break
    }
  }
  if exponent_at < text.length() {
    let mut index = exponent_at + 1
    let mut sign = 1
    if text[index] == '-' {
      sign = -1
      index += 1
    } else if text[index] == '+' {
      index += 1
    }
    while index < text.length() {
      exponent = exponent * 10 + (text[index].to_int() - '0'.to_int())
      index += 1
    }
    exponent *= sign
  }
  let mantissa_end = exponent_at
  let mut decimal_point = mantissa_end - start
  let mut digits = ""
  for index = start; index < mantissa_end; index = index + 1 {
    if text[index] == '.' {
      decimal_point = index - start
    } else {
      digits += text[index:index + 1].to_owned()
    }
  }
  let mut first = 0
  while first < digits.length() && digits[first] == '0' {
    first += 1
  }
  if first == digits.length() {
    return Some("0")
  }
  let mut last = digits.length()
  while last > first && digits[last - 1] == '0' {
    last -= 1
  }
  let significant = digits[first:last].to_owned()
  if significant.length() > 10 {
    return None
  }
  let decimal_exponent = decimal_point + exponent - first - 1
  let sign = if negative { "-" } else { "" }
  Some(format_decimal_digits(sign, significant, decimal_exponent))
}

///|
fn format_decimal_digits(
  sign : String,
  digits : String,
  exponent : Int32,
) -> String {
  if exponent < -4 || exponent >= 10 {
    let mantissa = if digits.length() == 1 {
      digits
    } else {
      digits[0:1].to_owned() + "." + digits[1:].to_owned()
    }
    let exponent_sign = if exponent < 0 { "-" } else { "+" }
    let exponent_digits = exponent.abs().to_string()
    let padded_exponent = if exponent_digits.length() < 2 {
      "0" + exponent_digits
    } else {
      exponent_digits
    }
    sign + mantissa + "e" + exponent_sign + padded_exponent
  } else {
    let point = exponent + 1
    if point <= 0 {
      sign + "0." + "0".repeat(-point) + digits
    } else if point >= digits.length() {
      sign + digits + "0".repeat(point - digits.length())
    } else {
      sign + digits[:point].to_owned() + "." + digits[point:].to_owned()
    }
  }
}

///|
fn format_general_10_exact(value : Double) -> String {
  let (rounded, exponent) = round_significant_10(value.abs())
  let digits = rounded.to_string()
  let digits = trim_trailing_zeroes(digits)
  let sign = if value < 0.0 { "-" } else { "" }
  format_decimal_digits(sign, digits, exponent)
}

///|
fn round_significant_10(magnitude : Double) -> (UInt64, Int32) {
  // Recover the exact binary value before doing the decimal rounding.
  let bits = magnitude.reinterpret_as_uint64()
  let exponent_bits = (bits >> 52).to_int()
  let fraction = bits & 0x000F_FFFF_FFFF_FFFFUL
  let (significand, binary_exponent) = if exponent_bits == 0 {
    (fraction, -1074)
  } else {
    (fraction | (1UL << 52), exponent_bits - 1075)
  }
  let significand = @bigint.BigInt::from_uint64(significand)
  let estimate = @math.log10(magnitude).floor().to_int()
  let scale = 9 - estimate
  let power = 10N.pow(@bigint.BigInt::from_int(scale.abs()))
  let (numerator, denominator) = if scale >= 0 {
    (significand * power, 1N)
  } else {
    (significand, power)
  }
  let (numerator, denominator) = if binary_exponent >= 0 {
    (numerator << binary_exponent, denominator)
  } else {
    (numerator, denominator << -binary_exponent)
  }
  // Correct the logarithm estimate by comparing the exact scaled value.
  for n = numerator, d = denominator, exponent = estimate {
    let digits = (n / d).to_uint64()
    if digits < 1_000_000_000UL {
      continue n * 10N, d, exponent - 1
    }
    if digits >= 10_000_000_000UL {
      continue n, d * 10N, exponent + 1
    }
    let twice_remainder = (n - d * @bigint.BigInt::from_uint64(digits)) << 1
    let rounded = if twice_remainder > d ||
      (twice_remainder == d && digits % 2UL == 1UL) {
      digits + 1UL
    } else {
      digits
    }
    if rounded == 10_000_000_000UL {
      break (1_000_000_000UL, exponent + 1)
    }
    break (rounded, exponent)
  }
}

///|
fn trim_trailing_zeroes(value : String) -> String {
  let mut end = value.length()
  while end > 0 && value[end - 1] == '0' {
    end -= 1
  }
  value[0:end].to_owned()
}
