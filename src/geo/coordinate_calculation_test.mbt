// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/coordinate_calculation.cpp

///|
fn fixed_coordinate(lon : Double, lat : Double) -> Coordinate {
  Coordinate::from_floating(FloatLongitude(lon), FloatLatitude(lat))
}

///|
test "great-circle distance for the Monaco waypoint" {
  let input = fixed_coordinate(7.437069, 43.749249)
  let snapped = fixed_coordinate(7.437070, 43.749248)
  let micrometers = (great_circle_distance(input, snapped) * 1000000.0).round()
  assert_eq(micrometers, 137249.0)
}

///|
fn assert_ruler_at_bucket_center(
  first_latitude : Double,
  second_latitude : Double,
  center : Double,
) -> Unit raise {
  let first = fixed_coordinate(0.0, first_latitude)
  let second = fixed_coordinate(1.0, second_latitude)
  let ruler = CheapRuler::new(center)
  let a = Point::new(0.0, first_latitude)
  let b = Point::new(1.0, second_latitude)
  assert_eq(great_circle_distance(first, second), ruler.distance(a, b))
  assert_eq(bearing(first, second), ruler.bearing(a, b))
}

///|
test "cheap ruler at the equator" {
  assert_ruler_at_bucket_center(0.0, 0.0, 0.025)
}

///|
test "cheap ruler on either side of a fixed latitude bucket boundary" {
  assert_ruler_at_bucket_center(45.05, 45.05, 45.025)
  assert_ruler_at_bucket_center(45.05, 45.050001, 45.025)
  assert_ruler_at_bucket_center(45.050001, 45.050001, 45.075)
}

///|
test "cheap ruler uses the magnitude of southern latitudes" {
  assert_ruler_at_bucket_center(-45.05, -45.050001, 45.025)
  assert_ruler_at_bucket_center(-45.050001, -45.050001, 45.075)
}

///|
fn legacy_point_distance(first : Coordinate, second : Coordinate) -> Double {
  let step = 90 * COORDINATE_PRECISION.to_int() / 1800
  let latitude = (first.lat.0 + second.lat.0) / 2
  let bin = (latitude.abs() - 1) / step
  let ruler = CheapRuler::new(
    step.to_double() * (bin.to_double() + 0.5) / COORDINATE_PRECISION,
  )
  ruler.distance(
    Point::new(
      to_floating_longitude(first.lon).0,
      to_floating_latitude(first.lat).0,
    ),
    Point::new(
      to_floating_longitude(second.lon).0,
      to_floating_latitude(second.lat).0,
    ),
  )
}

///|
test "scalar great-circle distance matches the point implementation at boundaries" {
  let cases = [
    (fixed_coordinate(179.999999, 0.0), fixed_coordinate(-180.0, 0.0)),
    (fixed_coordinate(180.0, 45.05), fixed_coordinate(-180.0, 45.050001)),
    (fixed_coordinate(-180.0, -45.050001), fixed_coordinate(180.0, -45.050001)),
    (fixed_coordinate(0.0, 89.999999), fixed_coordinate(180.0, -89.999999)),
  ]
  for (first, second) in cases {
    assert_eq(
      great_circle_distance(first, second),
      legacy_point_distance(first, second),
    )
  }
}

///|
fn close_percent_calc(a : Double, b : Double, percent : Double) -> Bool {
  let difference = if a < b { b - a } else { a - b }
  difference <= percent / 100.0 * (if a < 0.0 { -a } else { a }) &&
  difference <= percent / 100.0 * (if b < 0.0 { -b } else { b })
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/circleCenter" {
  let result = circle_center(
    fixed_coordinate(-100.0, 10.0),
    fixed_coordinate(-100.002, 10.001),
    fixed_coordinate(-100.001, 10.002),
  )
  assert_eq(result, Some(fixed_coordinate(-100.0008333, 10.0008333)))
  let collinear_longitude_center = circle_center(
    fixed_coordinate(-100.0, 10.0),
    fixed_coordinate(-100.001, 10.001),
    fixed_coordinate(-100.001, 10.002),
  )
  assert_eq(
    collinear_longitude_center,
    Some(fixed_coordinate(-99.9995, 10.0015)),
  )
  assert_true(
    circle_center(
      fixed_coordinate(-100.001, 10.0),
      fixed_coordinate(-100.001, 10.001),
      fixed_coordinate(-100.001, 10.002),
    )
    is None,
  )
  assert_eq(
    circle_center(
      fixed_coordinate(-112.096234, 41.147101),
      fixed_coordinate(-112.096606, 41.147101),
      fixed_coordinate(-112.096419, 41.147259),
    ),
    Some(fixed_coordinate(-112.09642, 41.1470705)),
  )
  assert_eq(
    circle_center(
      fixed_coordinate(-112.096234, 41.147101),
      fixed_coordinate(-112.096606, 41.147259),
      fixed_coordinate(-112.096419, 41.147259),
    ),
    Some(fixed_coordinate(-112.0965125, 41.1469622)),
  )
  assert_true(
    circle_center(
      fixed_coordinate(-112.096234, 41.147259),
      fixed_coordinate(-112.096606, 41.147259),
      fixed_coordinate(-112.096419, 41.147259),
    )
    is None,
  )
  assert_true(
    circle_center(
      fixed_coordinate(-112.096234, 41.147258),
      fixed_coordinate(-112.106606, 41.147259),
      fixed_coordinate(-113.096419, 41.147258),
    )
    is None,
  )
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/computeArea" {
  let polygon = [
    fixed_coordinate(0.0, 0.0),
    fixed_coordinate(0.01, 0.01),
    fixed_coordinate(0.02, 0.0),
    fixed_coordinate(0.01, -0.01),
    fixed_coordinate(0.0, 0.0),
  ]
  assert_true(
    close_percent_calc(
      2.0 * 1109.462 * 1109.462,
      compute_area(polygon[:]),
      0.001,
    ),
  )
  let self_intersection = [
    fixed_coordinate(0.0, 0.0),
    fixed_coordinate(0.0, 0.02),
    fixed_coordinate(0.01, 0.01),
    fixed_coordinate(0.02, 0.0),
    fixed_coordinate(0.02, 0.02),
    fixed_coordinate(0.01, 0.01),
    fixed_coordinate(0.0, 0.0),
  ]
  assert_true(compute_area(self_intersection[:]) < 0.001)
  assert_eq(compute_area([][:]), 0.0)
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/compute_angle" {
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, -1.0),
      fixed_coordinate(1.0, 0.0),
      fixed_coordinate(1.0, 1.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(0.0, 1.0),
      fixed_coordinate(0.0, 2.0),
    ),
    90.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(0.0, 1.0),
      fixed_coordinate(0.0, 0.0),
    ),
    270.0,
  )
  assert_true(
    close_percent_calc(
      compute_angle(
        fixed_coordinate(-1.0, -1.0),
        fixed_coordinate(0.0, 1.0),
        fixed_coordinate(1.0, -1.0),
      ),
      53.1,
      0.2,
    ),
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 0.0),
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(1.0, 0.0),
    ),
    0.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 0.0),
      fixed_coordinate(2.0, 0.0),
      fixed_coordinate(3.0, 0.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 0.0),
      fixed_coordinate(2.0, 0.0),
      fixed_coordinate(1.0, 0.0),
    ),
    0.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(-1.0, -1.0),
      fixed_coordinate(-1.0, -1.0),
      fixed_coordinate(-1.0, -1.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(-1.0, -1.0),
      fixed_coordinate(-1.0, -1.0),
      fixed_coordinate(1.0, 1.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(2.0, 1.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(1.0, 2.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(-1.0, -1.0),
      fixed_coordinate(-1.0, -1.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(1.0, 1.0),
      fixed_coordinate(-1.0, -1.0),
      fixed_coordinate(1.0, 1.0),
    ),
    0.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(180.0, 90.0),
      fixed_coordinate(180.0, 0.0),
      fixed_coordinate(180.0, -90.0),
    ),
    180.0,
  )
  assert_eq(
    compute_angle(
      fixed_coordinate(0.0, 0.0),
      fixed_coordinate(1.0, 0.0),
      fixed_coordinate(1.0 + 2.220446049250313e-16, 0.0),
    ),
    180.0,
  )
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/consistent_invalid_bearing_result" {
  let pos1 = fixed_coordinate(0.0, 0.0)
  let pos2 = fixed_coordinate(5.0, 5.0)
  let pos3 = fixed_coordinate(-5.0, -5.0)
  assert_eq(bearing(pos1, pos1), 0.0)
  assert_eq(bearing(pos2, pos2), 0.0)
  assert_eq(bearing(pos3, pos3), 0.0)
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/invalid_values" {
  try {
    Coordinate::from_unsafe(UnsafeFloatLongitude(0.0), UnsafeFloatLatitude(0.0))
    |> ignore
    Coordinate::from_unsafe(UnsafeFloatLongitude(1.0), UnsafeFloatLatitude(0.0))
    |> ignore
    Coordinate::from_unsafe(
      UnsafeFloatLongitude(1.7976931348623157e308),
      UnsafeFloatLatitude(0.0),
    )
    |> ignore
    fail("overflow expected")
  } catch {
    @base.Exception::Exception(_) => ()
    _ => fail("unexpected error")
  }
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/parallel_lines_slight_offset" {
  let lhs = Array::makei(100, fn(i) {
    fixed_coordinate(
      (50 - i % 101).to_double() / 100000.0,
      i.to_double() / 100000.0,
    )
  })
  let rhs = Array::makei(100, fn(i) {
    fixed_coordinate(
      (150 - i % 101).to_double() / 100000.0,
      i.to_double() / 100000.0,
    )
  })
  assert_true(are_parallel(lhs[:], rhs[:]))
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/point_on_segment" {
  let (ratio1, point1) = project_point_on_segment(
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(0.0)),
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(2.0)),
    FloatCoordinate::new(FloatLongitude(2.0), FloatLatitude(1.0)),
  )
  assert_eq(ratio1, 0.5)
  assert_eq(point1.lon.0, 0.0)
  assert_eq(point1.lat.0, 1.0)
  let (ratio2, point2) = project_point_on_segment(
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(0.0)),
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(2.0)),
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(3.0)),
  )
  assert_eq(ratio2, 1.0)
  assert_eq(point2.lat.0, 2.0)
  let (ratio3, point3) = project_point_on_segment(
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(0.0)),
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(2.0)),
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(-1.0)),
  )
  assert_eq(ratio3, 0.0)
  assert_eq(point3.lat.0, 0.0)
  let (ratio4, point4) = project_point_on_segment(
    FloatCoordinate::new(FloatLongitude(0.0), FloatLatitude(0.0)),
    FloatCoordinate::new(FloatLongitude(1.0), FloatLatitude(1.0)),
    FloatCoordinate::new(FloatLongitude(0.6), FloatLatitude(0.4)),
  )
  assert_eq(ratio4, 0.5)
  assert_eq(point4.lon.0, 0.5)
  assert_eq(point4.lat.0, 0.5)
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/regression_point_on_segment" {
  let start = FloatCoordinate::new(
    FloatLongitude(74.140427),
    FloatLatitude(-180.0),
  )
  let target = FloatCoordinate::new(
    FloatLongitude(53.041084),
    FloatLatitude(77.21011),
  )
  let input = FloatCoordinate::new(
    FloatLongitude(55.995715),
    FloatLatitude(48.332711),
  )
  let (ratio, nearest) = project_point_on_segment(start, target, input)
  let expected_lon = start.lon.0 + ratio * (target.lon.0 - start.lon.0)
  let expected_lat = start.lat.0 + ratio * (target.lat.0 - start.lat.0)
  assert_true(close_percent_calc(expected_lon, nearest.lon.0, 0.1))
  assert_true(close_percent_calc(expected_lat, nearest.lat.0, 0.1))
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/regression_test_1347" {
  let u = fixed_coordinate(-100.0, 10.0)
  let v = fixed_coordinate(-100.002, 10.001)
  let q = fixed_coordinate(-100.001, 10.002)
  let d1 = perpendicular_distance(u, v, q)
  let (d2, _, _) = perpendicular_distance_with_nearest(u, v, q)
  assert_true((if d1 < d2 { d2 - d1 } else { d1 - d2 }) <= 0.01)
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/regression_test_3516" {
  let u = fixed_coordinate(-73.989687, 40.752288)
  let v = fixed_coordinate(-73.990134, 40.751658)
  let q = fixed_coordinate(-73.99039, 40.75171)
  assert_eq(
    Coordinate::from_float_coordinate(
      to_wgs84(from_wgs84(FloatCoordinate::from_coordinate(u))),
    ),
    u,
  )
  assert_eq(
    Coordinate::from_float_coordinate(
      to_wgs84(from_wgs84(FloatCoordinate::from_coordinate(v))),
    ),
    v,
  )
  let (_, nearest, ratio) = perpendicular_distance_with_nearest(u, v, q)
  assert_eq(ratio, 1.0)
  assert_eq(nearest, v)
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/sinus_curve" {
  let coords = Array::makei(360, fn(i) {
    fixed_coordinate(
      i.to_double() / 360.0,
      @math.sin(deg_to_rad(i.to_double() / 360.0)),
    )
  })
  let (first, last) = least_square_regression(coords[:])
  assert_true(angular_deviation(bearing(first, last), 90.0) < 2.0)
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/squaredEuclideanDistance" {
  let lhs = fixed_coordinate(-180.0, -90.0)
  let rhs = fixed_coordinate(180.0, 90.0)
  let expected : UInt64 = 162000000000000000
  assert_eq(squared_euclidean_distance(lhs, rhs), expected)
}

///|
test "unit_tests/util/coordinate_calculation.cpp::coordinate_calculation_tests/vertical_regression" {
  let coords = Array::makei(100, fn(i) {
    fixed_coordinate(0.0, i.to_double() / 100.0)
  })
  let (first, last) = least_square_regression(coords[:])
  assert_true(angular_deviation(bearing(first, last), 0.0) < 2.0)
}
