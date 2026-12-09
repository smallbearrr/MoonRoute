// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/bit_range.cpp

///|
fn[T : BitRangeData] collect_bits(value : T) -> Array[Int32] {
  let iterator = make_bit_range(value).begin()
  let mut current = iterator
  let bits : Array[Int32] = []
  while !current.is_end() {
    bits.push(current.value())
    current = current.next()
  }
  bits
}

///|
test "unit_tests/util/bit_range.cpp::bit_range_test/bit_range_8bit_test" {
  let value_1 : Byte = 163
  let value_2 : Byte = 1
  let value_3 : Byte = 63
  let zero : Byte = 0
  assert_eq(collect_bits(value_1), [7, 5, 1, 0])
  assert_eq(collect_bits(value_2), [0])
  assert_eq(collect_bits(value_3), [5, 4, 3, 2, 1, 0])
  assert_eq(make_bit_range(value_3).size(), 6)
  assert_eq(make_bit_range(zero).size(), 0)
}

///|
test "unit_tests/util/bit_range.cpp::bit_range_test/bit_range_16bit_test" {
  let value_1 : UInt16 = 33283
  let value_2 : UInt16 = 1
  let value_3 : UInt16 = 63
  let zero : UInt16 = 0
  assert_eq(collect_bits(value_1), [15, 9, 1, 0])
  assert_eq(collect_bits(value_2), [0])
  assert_eq(collect_bits(value_3), [5, 4, 3, 2, 1, 0])
  assert_eq(make_bit_range(value_3).size(), 6)
  assert_eq(make_bit_range(zero).size(), 0)
}

///|
test "unit_tests/util/bit_range.cpp::bit_range_test/bit_range_32bit_test" {
  let value_1 : UInt32 = 2147614723U
  let value_2 : UInt32 = 1U
  let value_3 : UInt32 = 63U
  let zero : UInt32 = 0U
  assert_eq(collect_bits(value_1), [31, 17, 1, 0])
  assert_eq(collect_bits(value_2), [0])
  assert_eq(collect_bits(value_3), [5, 4, 3, 2, 1, 0])
  assert_eq(make_bit_range(value_3).size(), 6)
  assert_eq(make_bit_range(zero).size(), 0)
}

///|
test "unit_tests/util/bit_range.cpp::bit_range_test/bit_range_64bit_test" {
  let value_1 : UInt64 = 9223372045444710403UL
  let value_2 : UInt64 = 1UL
  let value_3 : UInt64 = 63UL
  let zero : UInt64 = 0UL
  assert_eq(collect_bits(value_1), [63, 33, 1, 0])
  assert_eq(collect_bits(value_2), [0])
  assert_eq(collect_bits(value_3), [5, 4, 3, 2, 1, 0])
  assert_eq(make_bit_range(value_3).size(), 6)
  assert_eq(make_bit_range(zero).size(), 0)
}
