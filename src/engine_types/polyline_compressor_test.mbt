// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/geometry_string.cpp, unit_tests/engine/polyline_compressor.cpp

///|
fn polyline_coordinate(lon : Double, lat : Double) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(lon),
    @geo.FloatLatitude(lat),
  )
}

///|
fn same_coordinates(
  lhs : ArrayView[@geo.Coordinate],
  rhs : ArrayView[@geo.Coordinate],
) -> Bool {
  if lhs.length() != rhs.length() {
    return false
  }
  for i in 0..<lhs.length() {
    if lhs[i] != rhs[i] {
      return false
    }
  }
  true
}

///|
fn close_percent(a : Double, b : Double, percent : Double) -> Bool {
  (a - b).abs() <= percent / 100.0 * a.abs() &&
  (a - b).abs() <= percent / 100.0 * b.abs()
}

///|
test "unit_tests/engine/geometry_string.cpp::polyline/decode" {
  let result = decodePolyline("_c`|@_c`|@o}@_pRo}@_pRo}@_pRo}@_pR")
  let expected = [
    polyline_coordinate(10.0, 10.0),
    polyline_coordinate(10.1, 10.01),
    polyline_coordinate(10.2, 10.02),
    polyline_coordinate(10.3, 10.03),
    polyline_coordinate(10.4, 10.04),
  ]
  assert_eq(result.length(), expected.length())
  for i in 0..<result.length() {
    assert_true(
      close_percent(
        @geo.to_floating_latitude(result[i].lat).0,
        @geo.to_floating_latitude(expected[i].lat).0,
        0.0001,
      ),
    )
    assert_true(
      close_percent(
        @geo.to_floating_longitude(result[i].lon).0,
        @geo.to_floating_longitude(expected[i].lon).0,
        0.0001,
      ),
    )
  }
}

///|
test "unit_tests/engine/geometry_string.cpp::polyline/encode" {
  let coords = [
    for i in 0..<5 => {
      polyline_coordinate(
        10.0 + i.to_double() * 0.1,
        10.0 + i.to_double() * 0.01,
      )
    }
  ]
  assert_eq(encodePolyline(coords), "_c`|@_c`|@o}@_pRo}@_pRo}@_pRo}@_pR")
}

///|
test "unit_tests/engine/geometry_string.cpp::polyline/encode6" {
  let coords = [
    for i in 0..<5 => {
      polyline_coordinate(
        10.0 + i.to_double() * 0.1,
        10.0 + i.to_double() * 0.01,
      )
    }
  ]
  assert_eq(
    encodePolyline(coords, precision=1000000U),
    "_gjaR_gjaR_pR_ibE_pR_ibE_pR_ibE_pR_ibE",
  )
}

///|
test "unit_tests/engine/geometry_string.cpp::polyline/incorrect_polylines" {
  for encoded in ["?", "_", "?_", "?_______"] {
    let result = decodePolyline(encoded)
    assert_eq(result.length(), 1)
    assert_eq(result[0], polyline_coordinate(0.0, 0.0))
  }
}

///|
test "unit_tests/engine/geometry_string.cpp::polyline/polyline_short_strings" {
  let coords = [
    polyline_coordinate(13.32476, 52.52632),
    polyline_coordinate(13.30179, 52.59155),
    polyline_coordinate(13.30179, 52.60391),
  ]
  let encoded = encodePolyline(coords)
  assert_true(encoded[encoded.length() - 1] == '?')
  let decoded = decodePolyline(encoded[0:encoded.length() - 1].to_owned())
  assert_eq(coords.length(), decoded.length())
  for i in 0..<decoded.length() {
    assert_eq(coords[i], decoded[i])
  }
}

///|
test "unit_tests/engine/geometry_string.cpp::polyline/polyline_sign_check" {
  let coords = [
    polyline_coordinate(0.0, 0.0),
    polyline_coordinate(-0.00001, 0.0),
    polyline_coordinate(0.0, -0.00001),
  ]
  assert_true(same_coordinates(coords, decodePolyline(encodePolyline(coords))))
}

///|
test "unit_tests/engine/polyline_compressor.cpp::polyline_compression/polyline5_test_case" {
  let coords = [
    polyline_coordinate(-73.990171, 40.714701),
    polyline_coordinate(-73.991801, 40.717571),
    polyline_coordinate(-73.985751, 40.715651),
  ]
  let truncated = [
    polyline_coordinate(-73.990170, 40.714700),
    polyline_coordinate(-73.991800, 40.717570),
    polyline_coordinate(-73.985750, 40.715650),
  ]
  let encoded = encodePolyline(coords)
  assert_eq(encoded, "{aowFperbM}PdI~Jyd@")
  assert_true(same_coordinates(truncated, decodePolyline(encoded)))
}

///|
test "unit_tests/engine/polyline_compressor.cpp::polyline_compression/polyline6_test_case" {
  let coords = [
    polyline_coordinate(-73.990171, 40.714701),
    polyline_coordinate(-73.991801, 40.717571),
    polyline_coordinate(-73.985751, 40.715651),
  ]
  let encoded = encodePolyline(coords, precision=1000000U)
  assert_eq(encoded, "y{_tlAt`_clCkrDzdB~vBcyJ")
  assert_true(
    same_coordinates(coords, decodePolyline(encoded, precision=1000000U)),
  )
}

///|
test "unit_tests/engine/polyline_compressor.cpp::polyline_compression/empty_polyline_test" {
  let coords : Array[@geo.Coordinate] = []
  assert_eq(encodePolyline(coords), "")
  assert_true(decodePolyline("").is_empty())
}

///|
test "unit_tests/engine/polyline_compressor.cpp::polyline_compression/polyline_single_point_test" {
  let coords = [polyline_coordinate(-122.414, 37.776)]
  let encoded = encodePolyline(coords)
  assert_eq(encoded, "_cqeFn~cjV")
  let decoded = decodePolyline(encoded)
  assert_eq(decoded.length(), 1)
  assert_eq(decoded[0].lon, coords[0].lon)
  assert_eq(decoded[0].lat, coords[0].lat)
}

///|
test "unit_tests/engine/polyline_compressor.cpp::polyline_compression/polyline_multiple_points_test" {
  let coords = [
    polyline_coordinate(-122.414, 37.776),
    polyline_coordinate(-122.420, 37.779),
    polyline_coordinate(-122.421, 37.780),
  ]
  let encoded = encodePolyline(coords)
  assert_eq(encoded, "_cqeFn~cjVwQnd@gEfE")
  assert_true(same_coordinates(coords, decodePolyline(encoded)))
}

///|
test "unit_tests/engine/polyline_compressor.cpp::polyline_compression/polyline_large_coordinate_difference_test" {
  let coords = [
    polyline_coordinate(-179.0, -89.0),
    polyline_coordinate(179.0, 89.0),
  ]
  let encoded = encodePolyline(coords)
  assert_eq(encoded, "~xe~O~|oca@_sl}`@_{`hcA")
  assert_true(same_coordinates(coords, decodePolyline(encoded)))
}

///|
test "unit_tests/engine/polyline_compressor.cpp::polyline_compression/roundtrip" {
  for
    encoded in [
      "_chxEn`zvN\\\\]]", "gcneIpgxzRcDnBoBlEHzKjBbHlG`@`IkDxIiKhKoMaLwTwHeIqHuAyGXeB~Ew@fFjAtIzExF",
      "_p~iF~ps|U_ulLnnqC_mqNvxq`@",
    ] {
    assert_eq(encodePolyline(decodePolyline(encoded)), encoded)
  }
}
