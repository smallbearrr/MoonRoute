// MoonRoute infrastructure, no OSRM source.

///|
fn exact_number_oracle(value : Double) -> String {
  if !value.is_finite() {
    "null"
  } else if value >= 0.0 &&
    value <= 9_007_199_254_740_992.0 &&
    value.trunc() == value {
    value.to_uint64().to_string()
  } else {
    exact_general_10_oracle(value)
  }
}

///|
fn exact_general_10_oracle(value : Double) -> String {
  let (rounded, exponent) = exact_round_significant_10_oracle(value.abs())
  let digits = exact_trim_zeroes_oracle(rounded.to_string())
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

///|
fn exact_round_significant_10_oracle(magnitude : Double) -> (UInt64, Int32) {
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
fn exact_trim_zeroes_oracle(value : String) -> String {
  let mut end = value.length()
  while end > 0 && value[end - 1] == '0' {
    end -= 1
  }
  value[0:end].to_owned()
}

///|
fn assert_number_matches_oracle(value : Double) -> Unit raise {
  let output = StringBuilder()
  render_number(output, value)
  assert_eq(output.to_string(), exact_number_oracle(value))
}

///|
fn deterministic_ieee_bits(seed : UInt64) -> UInt64 {
  let mut value = seed
  value = value ^ (value << 13)
  value = value ^ (value >> 7)
  value = value ^ (value << 17)
  value
}

///|
test "renderer finite IEEE samples match exact oracle" {
  let mut state = 0xD1B5_4A32_D192_ED03UL
  let mut checked = 0
  let mut fast = 0
  let mut fallback = 0
  for _ in 0..<4096 {
    state = deterministic_ieee_bits(state)
    let value = state.reinterpret_as_double()
    if value.is_finite() && value != 0.0 {
      assert_number_matches_oracle(value)
      match format_shortest_general_10(value) {
        Some(_) => fast += 1
        None => fallback += 1
      }
      checked += 1
    }
  }
  assert_true(checked > 4000)
  println(
    "renderer IEEE coverage samples=\{checked} fast=\{fast} fallback=\{fallback}",
  )
}

///|
test "renderer dense route values match exact oracle" {
  let mut fast = 0
  let mut fallback = 0
  for index in 0..<640 {
    let longitude = -180.0 + index.to_double() * 0.5625 + 0.0000001
    let latitude = -90.0 + index.to_double() * 0.28125 + 0.0000003
    let distance = index.to_double() * 137.125 + 0.0000007
    let duration = index.to_double() * 0.625 + 0.0000009
    assert_number_matches_oracle(longitude)
    assert_number_matches_oracle(latitude)
    assert_number_matches_oracle(distance)
    assert_number_matches_oracle(duration)
    for value in [longitude, latitude, distance, duration] {
      match format_shortest_general_10(value) {
        Some(_) => fast += 1
        None => fallback += 1
      }
    }
  }
  println(
    "renderer route coverage samples=2560 fast=\{fast} fallback=\{fallback}",
  )
}

///|
test "renderer decimal midpoint neighbors match exact oracle" {
  for midpoint in [1_000_000_000.5, 1_000_000_001.5, 9_999_999_999.5] {
    let bits = midpoint.reinterpret_as_uint64()
    let adjacent_bits = [bits - 1UL, bits, bits + 1UL]
    for neighboring_bits in adjacent_bits {
      let value = neighboring_bits.reinterpret_as_double()
      assert_number_matches_oracle(value)
      let negative_bits = neighboring_bits | (1UL << 63)
      assert_number_matches_oracle(negative_bits.reinterpret_as_double())
    }
  }
}

///|
test "renderer format transitions and extreme values match exact oracle" {
  let values = [
    0.00009999999999999999,
    0.0001,
    0.00010000000000000002,
    9_999_999_999.0,
    10_000_000_000.0,
    99_999_999_999.0,
    100_000_000_000.0,
    0.12345678904,
    0.12345678905,
    0.12345678906,
    -0.0,
    1UL.reinterpret_as_double(),
    0x8000_0000_0000_0001UL.reinterpret_as_double(),
    @double.max_value,
    -@double.max_value,
    @double.infinity,
    -@double.infinity,
    0.0 / 0.0,
  ]
  for value in values {
    assert_number_matches_oracle(value)
  }
}

///|
test "complete nested rendering matches exact oracle bytes" {
  let values = [
    -122.4194155,
    37.7749295,
    12_345.6789,
    0.0001,
    10_000_000_000.0,
    0.0 / 0.0,
    @double.max_value,
  ]
  let array = JsonArray::{
    values: values.map(fn(value) { Value::Number(Number::{ value, }) }),
  }
  let object = Object::{ values: { "geometry": Value::Array(array) }, }
  let actual = StringBuilder()
  render(actual, object)
  let expected = StringBuilder()
  expected.write_string("{\"geometry\":[")
  for index, value in values {
    if index > 0 {
      expected.write_char(',')
    }
    expected.write_string(exact_number_oracle(value))
  }
  expected.write_string("]}")
  assert_eq(actual.to_string(), expected.to_string())
  let bytes = @buffer.Buffer()
  render_bytes(bytes, object)
  let expected_text = expected.to_string()
  let actual_bytes = bytes.view()
  assert_eq(actual_bytes.length(), expected_text.length())
  for index in 0..<actual_bytes.length() {
    assert_eq(actual_bytes[index], expected_text[index].to_int().to_byte())
  }
}

///|
fn renderer_workload_checksum(text : String) -> UInt64 {
  let mut checksum = 0UL
  for index in 0..<text.length() {
    checksum += text[index].to_int().to_uint64() * (index.to_uint64() + 1UL)
  }
  checksum
}

///|
test "renderer fixed numeric and nested workloads report three timings" {
  let numbers = Array::makei(2048, fn(index) {
    let position = (index % 512).to_double()
    match index % 4 {
      0 => -180.0 + position * 0.5625 + 0.0000001
      1 => -90.0 + position * 0.28125 + 0.0000003
      2 => position * 137.125 + 0.0000007
      _ => position * 0.625 + 0.0000009
    }
  })
  let values = numbers.map(fn(value) { Value::Number(Number::{ value, }) })
  let mut number_fast = 0
  let mut number_fallback = 0
  for value in numbers {
    match format_shortest_general_10(value) {
      Some(_) => number_fast += 1
      None => number_fallback += 1
    }
  }
  let mut nested_fast = number_fast
  let mut nested_fallback = number_fallback
  for value in [88_765.4321, 4321.125] {
    match format_shortest_general_10(value) {
      Some(_) => nested_fast += 1
      None => nested_fallback += 1
    }
  }
  let object = Object::{
    values: {
      "geometry": Value::Array(JsonArray::{ values, }),
      "distance": Value::Number(Number::{ value: 88_765.4321, }),
      "duration": Value::Number(Number::{ value: 4321.125, }),
    },
  }
  let mut expected_number_bytes = -1
  let mut expected_number_checksum = 0UL
  let mut expected_nested_bytes = -1
  let mut expected_nested_checksum = 0UL
  for round in 0..<3 {
    let number_output = StringBuilder()
    let cpu_before_numbers = @sys.spmd_cpu_time_microseconds()
    let number_start = @bench.monotonic_clock_start()
    for index, value in numbers {
      if index > 0 {
        number_output.write_char(',')
      }
      render_number(number_output, value)
    }
    let number_elapsed = @bench.monotonic_clock_end(number_start)
    let cpu_after_numbers = @sys.spmd_cpu_time_microseconds()
    let number_text = number_output.to_string()
    let number_checksum = renderer_workload_checksum(number_text)
    if round == 0 {
      expected_number_bytes = number_text.length()
      expected_number_checksum = number_checksum
    } else {
      assert_eq(number_text.length(), expected_number_bytes)
      assert_eq(number_checksum, expected_number_checksum)
    }

    let nested_output = StringBuilder()
    let cpu_before_nested = @sys.spmd_cpu_time_microseconds()
    let nested_start = @bench.monotonic_clock_start()
    render(nested_output, object)
    let nested_elapsed = @bench.monotonic_clock_end(nested_start)
    let cpu_after_nested = @sys.spmd_cpu_time_microseconds()
    let nested_text = nested_output.to_string()
    let nested_checksum = renderer_workload_checksum(nested_text)
    if round == 0 {
      expected_nested_bytes = nested_text.length()
      expected_nested_checksum = nested_checksum
    } else {
      assert_eq(nested_text.length(), expected_nested_bytes)
      assert_eq(nested_checksum, expected_nested_checksum)
    }

    let number_cpu = match (cpu_before_numbers, cpu_after_numbers) {
      (Some(before), Some(after)) => (after - before).to_string()
      _ => "unavailable"
    }
    let nested_cpu = match (cpu_before_nested, cpu_after_nested) {
      (Some(before), Some(after)) => (after - before).to_string()
      _ => "unavailable"
    }
    println(
      "renderer workload round=\{round + 1} number_us=\{number_elapsed} number_format_calls=\{numbers.length()} number_fast=\{number_fast} number_fallback=\{number_fallback} number_bytes=\{number_text.length()} number_checksum=\{number_checksum} number_cpu_us=\{number_cpu} nested_us=\{nested_elapsed} nested_format_calls=\{numbers.length() + 2} nested_fast=\{nested_fast} nested_fallback=\{nested_fallback} nested_bytes=\{nested_text.length()} nested_checksum=\{nested_checksum} nested_cpu_us=\{nested_cpu}",
    )
  }
}
