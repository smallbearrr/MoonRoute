// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/douglas_peucker.cpp

///|
fn test_coordinate(lon : Double, lat : Double) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(lon),
    @geo.FloatLatitude(lat),
  )
}

///|
test "unit_tests/engine/douglas_peucker.cpp::douglas_peucker_simplification/calibrate_thresholds" {
  assert_eq(generateThreshold(5.0, 19U).length(), 19)
}

///|
test "unit_tests/engine/douglas_peucker.cpp::douglas_peucker_simplification/remove_second_node_test" {
  for zoom in 1..<DOUGLAS_PEUCKER_THRESHOLDS_SIZE {
    let delta = 2.0 * 180.0 / ((1U << zoom).to_double() * 128.0)
    let input = [
      test_coordinate(5.0, 5.0),
      test_coordinate(5.0 + delta, 5.0),
      test_coordinate(10.0, 10.0),
      test_coordinate(5.0, 15.0),
      test_coordinate(5.0, 15.0 + delta),
    ]
    let result = douglasPeucker(input, zoom.reinterpret_as_uint())
    assert_eq(result.length(), 3)
    assert_eq(result[0], input[0])
    assert_eq(result[1], input[2])
    assert_eq(result[2], input[4])
  }
}

///|
test "unit_tests/engine/douglas_peucker.cpp::douglas_peucker_simplification/removed_middle_test" {
  let input = [
    test_coordinate(5.0, 5.0),
    test_coordinate(12.5, 12.6096298302),
    test_coordinate(20.0, 20.0),
    test_coordinate(25.0, 5.0),
  ]
  for zoom in 0..<DOUGLAS_PEUCKER_THRESHOLDS_SIZE {
    let result = douglasPeucker(input, zoom.reinterpret_as_uint())
    assert_eq(result.length(), 3)
    assert_eq(result[0], input[0])
    assert_eq(result[1], input[2])
    assert_eq(result[2], input[3])
  }
}

///|
test "unit_tests/engine/douglas_peucker.cpp::douglas_peucker_simplification/removed_middle_test_zoom_sensitive" {
  let input = [
    test_coordinate(5.0, 5.0),
    test_coordinate(6.0, 6.0),
    test_coordinate(20.0, 20.0),
    test_coordinate(25.0, 5.0),
  ]
  for zoom in 0..<9 {
    assert_eq(douglasPeucker(input, zoom.reinterpret_as_uint()).length(), 3)
  }
  for zoom in 9..<DOUGLAS_PEUCKER_THRESHOLDS_SIZE {
    assert_eq(douglasPeucker(input, zoom.reinterpret_as_uint()).length(), 4)
  }
}
