// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/to_osm_link.hpp

///|
pub fn to_osm_link(coordinate : Coordinate) -> String {
  let floating = FloatCoordinate::from_coordinate(coordinate)
  to_osm_link_float(floating)
}

///|
pub fn to_osm_link_float(coordinate : FloatCoordinate) -> String {
  "http://www.openstreetmap.org/?zoom=18&mlat=" +
  format_general_10(coordinate.lat.0) +
  "&mlon=" +
  format_general_10(coordinate.lon.0)
}

///|
fn format_general_10(value : Double) -> String {
  if value != value {
    "nan"
  } else if !value.is_finite() {
    if value < 0.0 {
      "-inf"
    } else {
      "inf"
    }
  } else if value == 0.0 {
    if value.reinterpret_as_uint64() >> 63 == 1UL {
      "-0"
    } else {
      "0"
    }
  } else {
    let (rounded, exponent) = round_significant_10(value.abs())
    let digits = trim_trailing_zeroes(rounded.to_string())
    let sign = if value < 0.0 { "-" } else { "" }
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
}

///|
fn round_significant_10(magnitude : Double) -> (UInt64, Int32) {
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
