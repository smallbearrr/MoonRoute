// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/limits.cpp

///|
fn make_limited_osrm(
  set_limit : (@osrm_api.EngineConfig) -> Unit,
) -> @osrm_api.OSRM raise {
  let config = fixture_config(CH, "ch")
  set_limit(config)
  @osrm_api.OSRM::new(config)
}

///|
fn zero_coordinate() -> @geo.Coordinate {
  @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0))
}

///|
fn assert_too_big(
  status : @base.Status,
  result : @engine_api.ResultT,
) -> Unit raise {
  assert_true(
    match status {
      @base.Error => true
      _ => false
    },
  )
  match result {
    @engine_api.JsonObject(object) =>
      assert_true(
        object.values["code"] is @json.Value::String({ value: "TooBig", }),
      )
    _ => fail("expected a JSON result")
  }
}

///|
test "unit_tests/library/limits.cpp::limits/test_trip_limits" {
  let osrm = make_limited_osrm(config => config.max_locations_trip = 2)
  defer osrm.close()
  let route = @engine_api.RouteParameters::new(
    base=@engine_api.BaseParameters::new(coordinates=[
      zero_coordinate(),
      zero_coordinate(),
      zero_coordinate(),
    ]),
  )
  let result = new_json_result()
  let status = osrm.trip_with_status(
    @engine_api.TripParameters::new(route~),
    result,
  )
  assert_too_big(status, result.val)
}

///|
test "unit_tests/library/limits.cpp::limits/test_route_limits" {
  let osrm = make_limited_osrm(config => config.max_locations_viaroute = 2)
  defer osrm.close()
  let params = @engine_api.RouteParameters::new(
    base=@engine_api.BaseParameters::new(coordinates=[
      zero_coordinate(),
      zero_coordinate(),
      zero_coordinate(),
    ]),
  )
  let result = new_json_result()
  let status = osrm.route_with_status(params, result)
  assert_too_big(status, result.val)
}

///|
test "unit_tests/library/limits.cpp::limits/test_table_limits" {
  let osrm = make_limited_osrm(config => config.max_locations_distance_table = 2)
  defer osrm.close()
  let params = @engine_api.TableParameters::new(
    base=@engine_api.BaseParameters::new(coordinates=[
      zero_coordinate(),
      zero_coordinate(),
      zero_coordinate(),
    ]),
  )
  let result = new_json_result()
  let status = osrm.table_with_status(params, result)
  assert_too_big(status, result.val)
}

///|
test "unit_tests/library/limits.cpp::limits/test_match_coordinate_limits" {
  let osrm = make_limited_osrm(config => config.max_locations_map_matching = 2)
  defer osrm.close()
  let route = @engine_api.RouteParameters::new(
    base=@engine_api.BaseParameters::new(coordinates=[
      zero_coordinate(),
      zero_coordinate(),
      zero_coordinate(),
    ]),
  )
  let result = new_json_result()
  let status = osrm.match_with_status(
    @engine_api.MatchParameters::new(route~),
    result,
  )
  assert_too_big(status, result.val)
}

///|
test "unit_tests/library/limits.cpp::limits/test_match_radiuses_limits" {
  let osrm = make_limited_osrm(config => config.max_radius_map_matching = 2.0)
  defer osrm.close()
  let coordinates = [
    @geo.Coordinate::new(
      @geo.to_fixed_longitude(@geo.FloatLongitude(7.41748809814453)),
      @geo.to_fixed_latitude(@geo.FloatLatitude(43.73558473009846)),
    ),
    @geo.Coordinate::new(
      @geo.to_fixed_longitude(@geo.FloatLongitude(7.417193055152893)),
      @geo.to_fixed_latitude(@geo.FloatLatitude(43.735162245104775)),
    ),
  ]
  let base = @engine_api.BaseParameters::new(coordinates~)
  base.radiuses = [Some(3.0), Some(2.0)]
  let route = @engine_api.RouteParameters::new(base~)
  let result = new_json_result()
  let status = osrm.match_with_status(
    @engine_api.MatchParameters::new(route~),
    result,
  )
  assert_too_big(status, result.val)
}

///|
test "unit_tests/library/limits.cpp::limits/test_nearest_limits" {
  let osrm = make_limited_osrm(config => config.max_results_nearest = 2)
  defer osrm.close()
  let base = @engine_api.BaseParameters::new(coordinates=[zero_coordinate()])
  let params = @engine_api.NearestParameters::new(
    base~,
    number_of_results=10000U,
  )
  let result = new_json_result()
  let status = osrm.nearest_with_status(params, result)
  assert_too_big(status, result.val)
}
