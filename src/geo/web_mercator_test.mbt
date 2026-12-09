// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/util/web_mercator.cpp

///|
fn close_percent_web(a : Double, b : Double, percent : Double) -> Bool {
  let difference = if a < b { b - a } else { a - b }
  difference <= percent / 100.0 * (if a < 0.0 { -a } else { a }) &&
  difference <= percent / 100.0 * (if b < 0.0 { -b } else { b })
}

///|
test "unit_tests/util/web_mercator.cpp::web_mercator_tests/lon_to_pixel" {
  assert_true(close_percent_web(7.416042 * DEGREE_TO_PX, 825550.019142, 0.1))
  assert_true(close_percent_web(7.415892 * DEGREE_TO_PX, 825533.321218, 0.1))
  assert_true(close_percent_web(7.416016 * DEGREE_TO_PX, 825547.124835, 0.1))
  assert_true(close_percent_web(7.41577 * DEGREE_TO_PX, 825519.74024, 0.1))
  assert_true(close_percent_web(7.415808 * DEGREE_TO_PX, 825523.970381, 0.1))
}

///|
test "unit_tests/util/web_mercator.cpp::web_mercator_tests/lat_to_pixel" {
  assert_true(
    close_percent_web(
      lat_to_y(FloatLatitude(43.733947)) * DEGREE_TO_PX,
      5424361.75863,
      0.1,
    ),
  )
  assert_true(
    close_percent_web(
      lat_to_y(FloatLatitude(43.733799)) * DEGREE_TO_PX,
      5424338.95731,
      0.1,
    ),
  )
  assert_true(
    close_percent_web(
      lat_to_y(FloatLatitude(43.733922)) * DEGREE_TO_PX,
      5424357.90705,
      0.1,
    ),
  )
  assert_true(
    close_percent_web(
      lat_to_y(FloatLatitude(43.733697)) * DEGREE_TO_PX,
      5424323.24293,
      0.1,
    ),
  )
  assert_true(
    close_percent_web(
      lat_to_y(FloatLatitude(43.733729)) * DEGREE_TO_PX,
      5424328.17293,
      0.1,
    ),
  )
}

///|
test "unit_tests/util/web_mercator.cpp::web_mercator_tests/xyz_to_wgs84" {
  let (minx, miny, maxx, maxy) = xyz_to_wgs84(2, 2, 1)
  assert_true(close_percent_web(minx, 180.0, 0.0001))
  assert_true(close_percent_web(miny, -85.0511, 0.0001))
  assert_true(close_percent_web(maxx, 360.0, 0.0001))
  assert_true(close_percent_web(maxy, -85.0511, 0.0001))
  let (minx2, miny2, maxx2, maxy2) = xyz_to_wgs84(100, 0, 13)
  assert_true(close_percent_web(minx2, -175.6054, 0.0001))
  assert_true(close_percent_web(miny2, 85.0473, 0.0001))
  assert_true(close_percent_web(maxx2, -175.5615, 0.0001))
  assert_true(close_percent_web(maxy2, 85.0511, 0.0001))
}

///|
test "unit_tests/util/web_mercator.cpp::web_mercator_tests/xyz_to_mercator" {
  let (minx, miny, maxx, maxy) = xyz_to_mercator(100, 0, 13)
  assert_true(close_percent_web(minx, -19548311.361764118075, 0.0001))
  assert_true(close_percent_web(miny, 20032616.372979045, 0.0001))
  assert_true(close_percent_web(maxx, -19543419.391953866929, 0.0001))
  assert_true(close_percent_web(maxy, 20037508.342789277, 0.0001))
}
