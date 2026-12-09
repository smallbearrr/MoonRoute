// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/coordinate_literals.cpp

///|
test "unit_tests/util/coordinate_literals.cpp::coordinate_literals/lat_literal_type_and_value" {
  let fixed : FixedLatitude = FixedLatitude(52)
  let floating : FloatLatitude = FloatLatitude(52.125)
  assert_eq(fixed.0, 52)
  assert_eq(floating.0, 52.125)
}

///|
test "unit_tests/util/coordinate_literals.cpp::coordinate_literals/lon_literal_type_and_value" {
  let fixed : FixedLongitude = FixedLongitude(13)
  let floating : FloatLongitude = FloatLongitude(13.25)
  assert_eq(fixed.0, 13)
  assert_eq(floating.0, 13.25)
}
