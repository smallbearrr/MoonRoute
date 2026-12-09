// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/bearing.cpp

///|
test "unit_tests/util/bearing.cpp::bearing_test/bearing_range_test" {
  assert_true(check_in_bounds(45, 45, 10))
  assert_true(check_in_bounds(35, 45, 10))
  assert_true(check_in_bounds(55, 45, 10))
  assert_false(check_in_bounds(34, 45, 10))
  assert_false(check_in_bounds(56, 45, 10))
  assert_false(check_in_bounds(34, 45, 10))
  assert_false(check_in_bounds(56, 45, 10))
  assert_true(check_in_bounds(359, 355, 10))
  assert_true(check_in_bounds(359, 5, 10))
  assert_false(check_in_bounds(354, 5, 10))
  assert_false(check_in_bounds(16, 5, 10))
  assert_true(check_in_bounds(359, -5, 10))
  assert_false(check_in_bounds(344, -5, 10))
  assert_false(check_in_bounds(6, -5, 10))
  assert_true(check_in_bounds(-1, 5, 10))
  assert_false(check_in_bounds(-6, 5, 10))
  assert_true(check_in_bounds(-721, 5, 10))
  assert_true(check_in_bounds(719, 5, 10))
  assert_false(check_in_bounds(1, 1, -1))
  assert_true(check_in_bounds(1, 1, 0))
}

///|
test "unit_tests/util/bearing.cpp::bearing_test/bearing_angle_test" {
  assert_eq(angle_between(257.78421507794314, 77.784215077943117), 0.0)
  assert_eq(angle_between(77.784215077943117, 257.78421507794314), 0.0)
  assert_eq(angle_between(45.0, 45.0), 180.0)
  assert_eq(angle_between(45.0, 315.0), 270.0)
  assert_eq(angle_between(45.0, 225.0), 0.0)
  assert_eq(angle_between(45.0, 135.0), 90.0)
  assert_eq(angle_between(45.0, 90.0), 135.0)
  assert_eq(angle_between(0.0, 360.0), 180.0)
  assert_eq(angle_between(360.0, 0.0), 180.0)
  assert_eq(angle_between(0.0, 0.0), 180.0)
  assert_eq(angle_between(360.0, 360.0), 180.0)
  assert_eq(angle_between(0.0, 180.0), 0.0)
  assert_eq(angle_between(360.0, 180.0), 0.0)
  assert_eq(angle_between(180.0, 0.0), 0.0)
  assert_eq(angle_between(180.0, 360.0), 0.0)
  assert_eq(angle_between(90.0, 270.01), 359.99)
  let result = angle_between(90.0, 269.99)
  let expected = 0.01
  let difference = (result - expected).abs()
  let tolerance = 0.0000000001 / 100.0
  assert_true(difference / expected <= tolerance)
}
