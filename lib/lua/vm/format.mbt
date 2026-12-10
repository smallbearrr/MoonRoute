// MoonRoute infrastructure, no OSRM source.

///|
/// Returns the exact decimal digits and the position of the decimal point.
fn decimal_digits(bits : UInt64) -> (String, Int32) {
  let fraction = bits & 0x000fffffffffffffUL
  let exponent = ((bits >> 52) & 2047UL).to_int()
  let (significand, power) = if exponent == 0 {
    (fraction, -1074)
  } else {
    (fraction | 0x0010000000000000UL, exponent - 1075)
  }
  if significand == 0UL {
    return ("0", 1)
  }
  let integer = @bigint.BigInt::from_uint64(significand)
  if power >= 0 {
    let digits = (integer << power).to_string()
    (digits, digits.length())
  } else {
    let five = @bigint.BigInt::from_int(5)
    let digits = (integer * five.pow(@bigint.BigInt::from_int(-power))).to_string()
    (digits, digits.length() + power)
  }
}

///|
fn decimal_round(digits : String, kept : Int32) -> String {
  if kept < 0 {
    return "0"
  }
  if kept >= digits.length() {
    return digits + "0".repeat(kept - digits.length())
  }
  let next = digits[kept]
  let mut round_up = next > '5'
  if next == '5' {
    round_up = kept > 0 && (digits[kept - 1].to_int() & 1) != 0
    for at = kept + 1; at < digits.length() && !round_up; at = at + 1 {
      round_up = digits[at] != '0'
    }
  }
  let prefix = if kept == 0 { "0" } else { digits[:kept].to_owned() }
  if round_up {
    ((@string.parse_bigint(prefix) catch {
      _ => abort("invalid decimal digits")
    }) +
    @bigint.BigInt::from_int(1)).to_string()
  } else {
    prefix
  }
}

///|
fn decimal_trim(digits : String) -> String {
  let mut end = digits.length()
  while end > 0 && digits[end - 1] == '0' {
    end -= 1
  }
  digits[:end].to_owned()
}

///|
fn fixed_digits(
  digits : String,
  point : Int32,
  trim : Bool,
  alternate : Bool,
) -> String {
  let (whole, fraction) = if point <= 0 {
    ("0", "0".repeat(-point) + digits)
  } else if point >= digits.length() {
    (digits + "0".repeat(point - digits.length()), "")
  } else {
    (digits[:point].to_owned(), digits[point:].to_owned())
  }
  let tail = if trim { decimal_trim(fraction) } else { fraction }
  if tail == "" && !alternate {
    whole
  } else {
    whole + "." + tail
  }
}

///|
pub fn format_double(
  value : Double,
  conv : Char,
  precision : Int32,
  alternate : Bool,
) -> String {
  let bits = value.reinterpret_as_uint64()
  let sign = if bits >> 63 == 0UL { "" } else { "-" }
  let upper = conv == 'E' || conv == 'G'
  if value.is_nan() {
    return sign + (if upper { "NAN" } else { "nan" })
  }
  if value.is_inf() {
    return sign + (if upper { "INF" } else { "inf" })
  }
  let precision = if precision < 0 { 6 } else { precision }
  let (digits, point) = decimal_digits(bits)
  if conv == 'f' {
    let rounded = decimal_round(digits, point + precision)
    return sign +
      fixed_digits(rounded, rounded.length() - precision, false, alternate)
  }
  let general = conv == 'g' || conv == 'G'
  let significant = if general { precision.max(1) } else { precision + 1 }
  let rounded = decimal_round(digits, significant)
  let carry = rounded.length() - significant
  let point = point + carry
  let digits = rounded[:significant].to_owned()
  let exponent = point - 1
  let trim = general && !alternate
  if general && exponent >= -4 && exponent < significant {
    return sign + fixed_digits(digits, point, trim, alternate)
  }
  let marker = if upper { "E" } else { "e" }
  let direction = if exponent < 0 { "-" } else { "+" }
  let padding = if exponent.abs() < 10 { "0" } else { "" }
  sign +
  fixed_digits(digits, 1, trim, alternate) +
  marker +
  direction +
  padding +
  exponent.abs().to_string()
}

///|
fn number_text(value : Double) -> String {
  let text = format_double(value, 'g', 14, false)
  if !value.is_inf() &&
    !value.is_nan() &&
    !text.contains(".") &&
    !text.contains("e") {
    text + ".0"
  } else {
    text
  }
}
