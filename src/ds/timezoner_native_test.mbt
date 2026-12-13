// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/updater/timezoner.cpp

///|
test "unit_tests/updater/timezoner.cpp::timezoner/timezoner_test" {
  let berlin = match @sys.local_time("Europe/Berlin", 1765324800) {
    Some(value) => value
    None => fail("timezone conversion failed")
  }
  assert_eq(berlin.year, 2025)
  assert_eq(berlin.month, 12)
  assert_eq(berlin.day, 10)
  assert_eq(berlin.hour, 1)
  assert_eq(berlin.utc_offset_seconds, 3600)

  let valid = "{\"type\":\"FeatureCollection\",\"features\":[{\"type\":\"Feature\",\"properties\":{\"TZID\":\"Europe/Berlin\"},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8.28369,48.88277],[8.57757,48.88277],[8.57757,49.07206],[8.28369,49.07206],[8.28369,48.88277]]]}}]}"
  ignore(@ds.Timezoner::from_geojson(valid, 1765324800))
  ignore(@ds.Timezoner::from_file("src/ds/testdata/test.geojson", 1765324800))
}
