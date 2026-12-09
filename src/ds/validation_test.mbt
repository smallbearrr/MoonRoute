// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/updater/validation.cpp

///|
fn parse_validation_json(source : String) -> Json {
  @json.parse(source) catch {
    _ => @json.Json::null()
  }
}

///|
fn coordinate_raises(value : Json) -> Bool {
  try {
    @ds.validate_coordinate(value)
    false
  } catch {
    @base.Exception::Exception(_) => true
  }
}

///|
fn feature_raises(value : Json) -> Bool {
  try {
    @ds.validate_feature(value)
    false
  } catch {
    @base.Exception::Exception(_) => true
  }
}

///|
test "unit_tests/updater/validation.cpp::geojson_validation/timezone_coordinate_validation_test" {
  let valid_coord = parse_validation_json("[8.28369,48.88277]")
  @ds.validate_coordinate(valid_coord)

  let non_array = parse_validation_json("{\"x\":48.88277}")
  assert_true(coordinate_raises(non_array))

  let too_many = parse_validation_json("[8.28369,48.88277,8.2806]")
  assert_true(coordinate_raises(too_many))

  let malformed_number = parse_validation_json("[8.28369, y]")
  assert_true(coordinate_raises(malformed_number))
}

///|
test "unit_tests/updater/validation.cpp::geojson_validation/timezone_validation_test" {
  let valid = parse_validation_json(
    "{\"type\":\"Feature\",\"properties\":{\"TZID\":\"Europe/Berlin\"},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8.28369,48.88277],[8.57757,48.88277],[8.57757,49.07206],[8.28369,49.07206],[8.28369,48.88277]]]}}",
  )
  @ds.validate_feature(valid)

  let invalid_features = [
    "{\"properties\":{},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8,48]]]}}",
    "{\"type\":\"Feature\",\"props\":{},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8,48]]]}}",
    "{\"type\":\"Feature\",\"properties\":[\"TZID\",\"Europe/Berlin\"],\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8,48]]]}}",
    "{\"type\":\"Feature\",\"properties\":{},\"geometries\":{\"type\":\"polygon\",\"coordinates\":[[[8,48]]]}}",
    "{\"type\":\"Feature\",\"properties\":{},\"geometry\":[\"type\",\"polygon\",\"coordinates\",[[[8,48]]]]}",
    "{\"type\":\"Feature\",\"properties\":{},\"geometry\":{\"no_type\":\"polygon\",\"coordinates\":[[[8,48]]]}}",
    "{\"type\":\"Feature\",\"properties\":{},\"geometry\":{\"type\":[\"polygon\"],\"coordinates\":[[[8,48]]]}}",
    "{\"type\":\"Feature\",\"properties\":{},\"geometry\":{\"type\":\"polygon\",\"coords\":[[[8,48]]]}}",
    "{\"type\":\"Feature\",\"properties\":{},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[8,48]]}}",
  ]
  for source in invalid_features {
    assert_true(feature_raises(parse_validation_json(source)))
  }
}
