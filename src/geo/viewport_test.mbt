// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/viewport.cpp

///|
test "unit_tests/util/viewport.cpp::viewport_test/zoom_level_test" {
  assert_eq(
    get_fitted_zoom(
      Coordinate::from_floating(
        FloatLongitude(5.668343999999995),
        FloatLatitude(45.111511000000014),
      ),
      Coordinate::from_floating(
        FloatLongitude(5.852471999999996),
        FloatLatitude(45.26800200000002),
      ),
    ),
    12U,
  )
}
