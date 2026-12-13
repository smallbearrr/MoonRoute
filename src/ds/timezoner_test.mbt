// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/updater/timezoner.cpp

///|
fn timezoner_raises(source : String) -> Bool {
  try {
    ignore(@ds.Timezoner::from_geojson(source, 1765324800))
    false
  } catch {
    @base.Exception::Exception(_) => true
  }
}

///|
test "time zone input validation rejects malformed feature data" {
  let bad = "\"type\" : \"FeatureCollection\", \"features\": [{\"type\":\"Feature\",\"properties\":{\"TZID\":\"Europe/Berlin\"},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8.28369,48.88277],[8.57757,48.88277],[8.57757,49.07206],[8.28369,49.07206],[8.28369,48.88277]]]}}]}"
  assert_true(timezoner_raises(bad))

  let missing_type = "{\"FeatureCollection\",\"features\":[{\"type\":\"Feature\",\"properties\":{\"TZID\":\"Europe/Berlin\"},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8.28369,48.88277],[8.57757,48.88277],[8.57757,49.07206],[8.28369,49.07206],[8.28369,48.88277]]]}}]}"
  assert_true(timezoner_raises(missing_type))

  let missing_featc = "{\"type\":\"Collection\",\"features\":[{\"type\":\"Feature\",\"properties\":{\"TZID\":\"Europe/Berlin\"},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8.28369,48.88277],[8.57757,48.88277],[8.57757,49.07206],[8.28369,49.07206],[8.28369,48.88277]]]}}]}"
  assert_true(timezoner_raises(missing_featc))

  let missing_tzid = "{\"type\":\"Feature\",\"properties\":{},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8.28369,48.88277],[8.57757,48.88277],[8.57757,49.07206],[8.28369,49.07206],[8.28369,48.88277]]]}}"
  assert_true(timezoner_raises(missing_tzid))

  let tzid_err = "{\"type\":\"Feature\",\"properties\":{\"TZID\":[]},\"geometry\":{\"type\":\"polygon\",\"coordinates\":[[[8.28369,48.88277],[8.57757,48.88277],[8.57757,49.07206],[8.28369,49.07206],[8.28369,48.88277]]]}}"
  assert_true(timezoner_raises(tzid_err))
}
