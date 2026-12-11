// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/json.cpp

///|
fn dummy_location() -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(7.437069),
    @geo.FloatLatitude(43.749249),
  )
}

///|
fn check_line_string(
  geometry : @json.Object,
  expected_size : Int32,
) -> Unit raise {
  match geometry.values.get("type") {
    Some(@json.Value::String(value)) => assert_eq(value.value, "LineString")
    _ => fail("geometry type must be a string")
  }
  match geometry.values.get("coordinates") {
    Some(@json.Value::Array(coordinates)) => {
      assert_eq(coordinates.values.length(), expected_size)
      for coordinate in coordinates.values {
        match coordinate {
          @json.Value::Array(location) => {
            assert_eq(location.values.length(), 2)
            assert_true(location.values[0] is @json.Value::Number(_))
            assert_true(location.values[1] is @json.Value::Number(_))
          }
          _ => fail("each location must be an array")
        }
      }
    }
    _ => fail("coordinates must be an array")
  }
}

///|
test "unit_tests/library/json.cpp::json/test_json_linestring" {
  let locations = [dummy_location(), dummy_location(), dummy_location()]
  let geometry = @engine_api.make_geojson_geometry(locations[:])
  check_line_string(geometry, 3)
}

///|
test "unit_tests/library/json.cpp::json/test_json_single_point" {
  let locations = [dummy_location()]
  let geometry = @engine_api.make_geojson_geometry(locations[:])
  check_line_string(geometry, 2)
}
