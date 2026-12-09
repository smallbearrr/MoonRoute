// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/filtered_integer_range.hpp, unit_tests/util/filtered_integer_range.cpp

///|
test "unit_tests/util/filtered_integer_range.cpp::bit_range_test/filtered_irange_test" {
  let filter = [true, false, false, true, true, false]
  let accepts = fn(value) { filter[value] }
  assert_eq(filtered_irange(0, 2, accepts).collect(), [0])
  assert_eq(filtered_irange(1, 4, accepts).collect(), [3])
  assert_eq(filtered_irange(1, 5, accepts).collect(), [3, 4])
  assert_eq(filtered_irange(0, 6, accepts).collect(), [0, 3, 4])
  assert_eq(filtered_irange(1, 3, accepts).collect(), [])
  assert_eq(filtered_irange(3, 3, accepts).collect(), [])
  assert_eq(filtered_irange(4, 4, accepts).collect(), [])
  assert_eq(filtered_irange(5, 5, accepts).collect(), [])
}
