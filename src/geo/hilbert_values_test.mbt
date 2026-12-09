// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/hilbert_values.cpp

///|
test "unit_tests/util/hilbert_values.cpp::hilbert_values_test/hilbert_linearization_2bit_test" {
  let expected = [
    [5U, 6U, 9U, 10U],
    [4U, 7U, 8U, 11U],
    [3U, 2U, 13U, 12U],
    [0U, 1U, 14U, 15U],
  ]
  for x in 0..<4 {
    for y in 0..<4 {
      let expected_value = expected[3 - y][x].to_uint64()
      assert_eq(
        hilbert_to_linear(2, 8, (x << 6).to_uint(), (y << 6).to_uint()),
        expected_value,
      )
      assert_eq(
        hilbert_to_linear(2, 16, (x << 14).to_uint(), (y << 14).to_uint()),
        expected_value,
      )
      assert_eq(
        hilbert_to_linear(2, 32, (x << 30).to_uint(), (y << 30).to_uint()),
        expected_value,
      )
      assert_eq(
        hilbert_to_linear(32, 32, (x << 30).to_uint(), (y << 30).to_uint()) >>
        60,
        expected_value,
      )
    }
  }
}

///|
test "unit_tests/util/hilbert_values.cpp::hilbert_values_test/hilbert_linearization_3bit_test" {
  let expected = [
    [21U, 22U, 25U, 26U, 37U, 38U, 41U, 42U],
    [20U, 23U, 24U, 27U, 36U, 39U, 40U, 43U],
    [19U, 18U, 29U, 28U, 35U, 34U, 45U, 44U],
    [16U, 17U, 30U, 31U, 32U, 33U, 46U, 47U],
    [15U, 12U, 11U, 10U, 53U, 52U, 51U, 48U],
    [14U, 13U, 8U, 9U, 54U, 55U, 50U, 49U],
    [1U, 2U, 7U, 6U, 57U, 56U, 61U, 62U],
    [0U, 3U, 4U, 5U, 58U, 59U, 60U, 63U],
  ]
  for x in 0..<8 {
    for y in 0..<8 {
      let expected_value = expected[7 - y][x].to_uint64()
      assert_eq(
        hilbert_to_linear(3, 8, (x << 5).to_uint(), (y << 5).to_uint()),
        expected_value,
      )
      assert_eq(
        hilbert_to_linear(3, 16, (x << 13).to_uint(), (y << 13).to_uint()),
        expected_value,
      )
      assert_eq(
        hilbert_to_linear(3, 32, (x << 29).to_uint(), (y << 29).to_uint()),
        expected_value,
      )
      assert_eq(
        hilbert_to_linear(32, 32, (x << 29).to_uint(), (y << 29).to_uint()) >>
        58,
        expected_value,
      )
    }
  }
}

///|
test "unit_tests/util/hilbert_values.cpp::hilbert_values_test/hilbert_linearization_32bit_test" {
  let cases : Array[(UInt32, UInt32, UInt64)] = [
    (0x00000000U, 0x00000000U, 0x0000000000000000UL),
    (0x7fffffffU, 0x00000000U, 0x1555555555555555UL),
    (0x80000000U, 0x00000000U, 0xeaaaaaaaaaaaaaaaUL),
    (0xffffffffU, 0x00000000U, 0xffffffffffffffffUL),
    (0x00000000U, 0x7fffffffU, 0x3fffffffffffffffUL),
    (0x7fffffffU, 0x7fffffffU, 0x2aaaaaaaaaaaaaaaUL),
    (0x80000000U, 0x7fffffffU, 0xd555555555555555UL),
    (0xffffffffU, 0x7fffffffU, 0xc000000000000000UL),
    (0x00000000U, 0x80000000U, 0x4000000000000000UL),
    (0x7fffffffU, 0x80000000U, 0x7fffffffffffffffUL),
    (0x80000000U, 0x80000000U, 0x8000000000000000UL),
    (0xffffffffU, 0x80000000U, 0xbfffffffffffffffUL),
    (0x00000000U, 0xffffffffU, 0x5555555555555555UL),
    (0x7fffffffU, 0xffffffffU, 0x6aaaaaaaaaaaaaaaUL),
    (0x80000000U, 0xffffffffU, 0x9555555555555555UL),
    (0xffffffffU, 0xffffffffU, 0xaaaaaaaaaaaaaaaaUL),
  ]
  for (x, y, expected) in cases {
    assert_eq(hilbert_to_linear(32, 32, x, y), expected)
  }
}
