// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/group_by.hpp, unit_tests/util/group_by.cpp

///|
test "unit_tests/util/group_by.cpp::group_by_test/grouped_empty_test" {
  let mut count = 0
  group_by([], fn(_value : Int32) { true }, fn(_start, _end) { count += 1 })
  assert_eq(count, 0)
}

///|
test "unit_tests/util/group_by.cpp::group_by_test/grouped_all_match_range_test" {
  let mut count = 0
  group_by([1, 2, 3], fn(_value) { true }, fn(_start, _end) { count += 1 })
  assert_eq(count, 1)
}

///|
test "unit_tests/util/group_by.cpp::group_by_test/grouped_no_match_range_test" {
  let mut count = 0
  group_by([1, 2, 3], fn(_value) { false }, fn(_start, _end) { count += 1 })
  assert_eq(count, 1)
}

///|
test "unit_tests/util/group_by.cpp::group_by_test/grouped_alternating_matches_range_test" {
  let mut count = 0
  let mut state = true
  group_by(
    [1, 2, 3],
    fn(_value) {
      state = !state
      state
    },
    fn(_start, _end) { count += 1 },
  )
  assert_eq(count, 3)
}
