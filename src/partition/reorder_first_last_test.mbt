// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/reorder_first_last.cpp

///|
test "unit_tests/partitioner/reorder_first_last.cpp::reorder_first_last/reordering_n_shuffles_n_smallest_to_front_n_largest_to_back" {
  let range = [9, 3, 8, 2]
  reorder_first_last(range, 2, (lhs, rhs) => lhs < rhs)
  assert_true(
    (range[0] == 2 && range[1] == 3) || (range[0] == 3 && range[1] == 2),
  )
  assert_true(
    (range[2] == 8 && range[3] == 9) || (range[2] == 9 && range[3] == 8),
  )
}

///|
test "unit_tests/partitioner/reorder_first_last.cpp::reorder_first_last/reordering_n_with_iterators" {
  let range = [9, 3, 8, 2]
  @partition.reorder_first_last_iterators(
    0,
    range.length(),
    1,
    index => range[index],
    (index, value) => range[index] = value,
    (lhs, rhs) => lhs < rhs,
  )
  assert_eq(range[0], 2)
  assert_eq(range[range.length() - 1], 9)
}

///|
test "unit_tests/partitioner/reorder_first_last.cpp::reorder_first_last/reordering_one_is_equivalent_to_min_and_max" {
  let range = [9, 0, 8, 1, 7, 2, 6, 3, 5, 4]
  reorder_first_last(range, 1, (lhs, rhs) => lhs < rhs)
  assert_eq(range[0], 0)
  assert_eq(range[range.length() - 1], 9)
  reorder_first_last(range, 1, (lhs, rhs) => lhs > rhs)
  assert_eq(range[0], 9)
  assert_eq(range[range.length() - 1], 0)
}

///|
test "reorder_first_last supports callback-backed iterator ranges" {
  let values = [100, 9, 3, 8, 2, 200]
  @partition.reorder_first_last_iterators(
    1,
    5,
    1,
    index => values[index],
    (index, value) => values[index] = value,
    (lhs, rhs) => lhs < rhs,
  )
  assert_eq(values[0], 100)
  assert_eq(values[1], 2)
  assert_eq(values[4], 9)
  assert_eq(values[5], 200)
}
