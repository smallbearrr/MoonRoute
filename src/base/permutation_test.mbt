// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/permutation.cpp

///|
test "unit_tests/util/permutation.cpp::permutation_test/basic_permuation" {
  let values : Array[UInt32] = [1U, 2U, 3U, 4U, 5U, 6U, 7U, 8U, 9U, 10U]
  let permutation : Array[Int32] = [3, 4, 1, 2, 8, 5, 9, 6, 0, 7]
  inplace_permutation(values, permutation[:])
  assert_eq(values, [9U, 3U, 4U, 1U, 2U, 6U, 8U, 10U, 5U, 7U])
}
