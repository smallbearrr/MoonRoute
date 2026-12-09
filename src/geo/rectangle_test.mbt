// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/rectangle.cpp

///|
fn close_percent(a : Double, b : Double, pct : Double) -> Bool {
  let tolerance = pct / 100.0
  let difference = absolute(a - b)
  difference <= tolerance * absolute(a) && difference <= tolerance * absolute(b)
}

///|
fn absolute(value : Double) -> Double {
  if value < 0.0 {
    -value
  } else {
    value
  }
}

///|
test "unit_tests/util/rectangle.cpp::rectangle_test/get_min_dist_test" {
  let ne = RectangleInt2D::from_floating(
    FloatLongitude(10.0),
    FloatLongitude(100.0),
    FloatLatitude(10.0),
    FloatLatitude(80.0),
  )
  let nw = RectangleInt2D::from_floating(
    FloatLongitude(-100.0),
    FloatLongitude(-10.0),
    FloatLatitude(10.0),
    FloatLatitude(80.0),
  )
  let se = RectangleInt2D::from_floating(
    FloatLongitude(10.0),
    FloatLongitude(100.0),
    FloatLatitude(-80.0),
    FloatLatitude(-10.0),
  )
  let sw = RectangleInt2D::from_floating(
    FloatLongitude(-100.0),
    FloatLongitude(-10.0),
    FloatLatitude(-80.0),
    FloatLatitude(-10.0),
  )
  let northwest_samples = [
    (FloatLongitude(-100.1), FloatLatitude(9.9), 0.02),
    (FloatLongitude(-9.9), FloatLatitude(9.9), 0.02),
    (FloatLongitude(-9.9), FloatLatitude(80.1), 0.02),
    (FloatLongitude(-100.1), FloatLatitude(80.1), 0.02),
    (FloatLongitude(-55.0), FloatLatitude(9.9), 0.01),
    (FloatLongitude(-9.9), FloatLatitude(45.0), 0.01),
    (FloatLongitude(-100.1), FloatLatitude(45.0), 0.01),
    (FloatLongitude(-55.0), FloatLatitude(80.1), 0.01),
  ]
  let northeast_samples = [
    (FloatLongitude(9.9), FloatLatitude(9.9), 0.02),
    (FloatLongitude(100.1), FloatLatitude(9.9), 0.02),
    (FloatLongitude(100.1), FloatLatitude(80.1), 0.02),
    (FloatLongitude(9.9), FloatLatitude(80.1), 0.02),
    (FloatLongitude(55.0), FloatLatitude(9.9), 0.01),
    (FloatLongitude(100.1), FloatLatitude(45.0), 0.01),
    (FloatLongitude(9.9), FloatLatitude(45.0), 0.01),
    (FloatLongitude(55.0), FloatLatitude(80.1), 0.01),
  ]
  let southeast_samples = [
    (FloatLongitude(9.9), FloatLatitude(-80.1), 0.02),
    (FloatLongitude(100.1), FloatLatitude(-80.1), 0.02),
    (FloatLongitude(100.1), FloatLatitude(-9.9), 0.02),
    (FloatLongitude(9.9), FloatLatitude(-9.9), 0.02),
    (FloatLongitude(55.0), FloatLatitude(-80.1), 0.01),
    (FloatLongitude(100.1), FloatLatitude(-45.0), 0.01),
    (FloatLongitude(9.9), FloatLatitude(-45.0), 0.01),
    (FloatLongitude(55.0), FloatLatitude(-9.9), 0.01),
  ]
  let southwest_samples = [
    (FloatLongitude(-9.9), FloatLatitude(-9.9), 0.02),
    (FloatLongitude(-100.1), FloatLatitude(-9.9), 0.02),
    (FloatLongitude(-100.1), FloatLatitude(-80.1), 0.02),
    (FloatLongitude(-9.9), FloatLatitude(-80.1), 0.02),
    (FloatLongitude(-55.0), FloatLatitude(-9.9), 0.01),
    (FloatLongitude(-100.1), FloatLatitude(-45.0), 0.01),
    (FloatLongitude(-9.9), FloatLatitude(-45.0), 0.01),
    (FloatLongitude(-55.0), FloatLatitude(-80.1), 0.01),
  ]
  let expected_scale = COORDINATE_PRECISION * COORDINATE_PRECISION
  for
    (rectangle, samples) in [
      (nw, northwest_samples),
      (ne, northeast_samples),
      (se, southeast_samples),
      (sw, southwest_samples),
    ] {
    for (lon, lat, expected_factor) in samples {
      let location = Coordinate::from_floating(lon, lat)
      let actual = rectangle.get_min_squared_dist(location).to_double()
      assert_true(close_percent(actual, expected_factor * expected_scale, 0.1))
    }
  }
}
