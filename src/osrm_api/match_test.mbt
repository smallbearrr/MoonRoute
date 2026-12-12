// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/match.cpp

///|
fn match_json(
  params : @osrm_api.MatchParameters,
  json_only : Bool,
) -> (@base.Status, @json.Object) raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  if json_only {
    engine.match_request(params)
  } else {
    let result = new_json_result()
    let status = engine.match_with_status(params, result)
    (status, json_payload(result.val))
  }
}

///|
fn repeated_route(
  count : Int32,
  skip_waypoints~ : Bool = false,
) -> @osrm_api.RouteParameters {
  let base = @engine_api.BaseParameters::new(
    coordinates=Array::make(count, dummy_location()),
  )
  base.skip_waypoints = skip_waypoints
  @osrm_api.RouteParameters::new(base~)
}

///|
fn test_match(json_only : Bool) -> Unit raise {
  let route = repeated_route(3)
  let (status, response) = match_json(
    @osrm_api.MatchParameters::new(route~),
    json_only,
  )
  assert_true(status is @base.Ok || status is @base.Error)
  assert_eq(as_string(response.values["code"]), "Ok")
  let tracepoints = as_array(response.values["tracepoints"])
  assert_eq(tracepoints.length(), 3)
  let matchings = as_array(response.values["matchings"])
  for waypoint in tracepoints {
    match waypoint {
      Object(object) => {
        assert_valid_waypoints([waypoint])
        let matching_index = as_number(object.values["matchings_index"]).to_int()
        let waypoint_index = as_number(object.values["waypoint_index"])
        assert_true(matching_index < matchings.length())
        let legs = as_array(as_object(matchings[matching_index]).values["legs"])
        assert_true(waypoint_index < (legs.length() + 1).to_double())
      }
      _ => assert_true(waypoint is @json.Value::Null(_))
    }
  }
}

///|
fn test_match_skip_waypoints(json_only : Bool) -> Unit raise {
  let route = repeated_route(3, skip_waypoints=true)
  let (status, response) = match_json(
    @osrm_api.MatchParameters::new(route~),
    json_only,
  )
  assert_true(status is @base.Ok || status is @base.Error)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_false(response.values.contains("tracepoints"))
}

///|
fn test_match_split(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(coordinates=[
    coordinate(7.420202, 43.732274),
    coordinate(7.422369, 43.732282),
    coordinate(7.421511, 43.734181),
    coordinate(7.421489, 43.736553),
  ])
  let route = @osrm_api.RouteParameters::new(base~)
  let params = @osrm_api.MatchParameters::new(route~, timestamps=[
    1U, 2U, 1700U, 1800U,
  ])
  let (status, response) = match_json(params, json_only)
  assert_true(status is @base.Ok || status is @base.Error)
  assert_eq(as_string(response.values["code"]), "Ok")
  let tracepoints = as_array(response.values["tracepoints"])
  assert_eq(tracepoints.length(), 4)
  let matchings = as_array(response.values["matchings"])
  assert_eq(matchings.length(), 2)
  let mut current_matching = 0.0
  let mut expected_waypoint = 0
  for waypoint in tracepoints {
    match waypoint {
      Object(object) => {
        assert_valid_waypoints([waypoint])
        let matching_index = as_number(object.values["matchings_index"])
        let waypoint_index = as_number(object.values["waypoint_index"])
        assert_true(matching_index < matchings.length().to_double())
        if current_matching != matching_index {
          expected_waypoint = 0
        }
        assert_eq(waypoint_index, expected_waypoint.to_double())
        current_matching = matching_index
        expected_waypoint += 1
      }
      _ => assert_true(waypoint is @json.Value::Null(_))
    }
  }
}

///|
fn match_fb(route : @osrm_api.RouteParameters) -> @flatbuffers.Table raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  let result = new_fb_result()
  let status = engine.match_with_status(
    @osrm_api.MatchParameters::new(route~),
    result,
  )
  assert_true(status is @base.Ok)
  let fb = fb_payload(result.val)
  assert_false(fb.get_bool(0, false))
  fb
}

///|
test "unit_tests/library/match.cpp::match/test_match_fb_serialization" {
  let fb = match_fb(repeated_route(3))
  assert_true(fb_has_field(fb, 3))
  let waypoints = fb.vector_tables(3)
  assert_eq(waypoints.length(), 3)
  assert_true(fb_has_field(fb, 4))
  let matchings = fb.vector_tables(4)
  assert_fb_waypoints(waypoints)
  for waypoint in waypoints {
    let matching_index = waypoint.get_u32(5, 0U).reinterpret_as_int()
    let waypoint_index = waypoint.get_u32(6, 0U).reinterpret_as_int()
    assert_true(matching_index < matchings.length())
    assert_true(waypoint_index < matchings[matching_index].vector_len(7) + 1)
  }
}

///|
test "unit_tests/library/match.cpp::match/test_match_fb_serialization_skip_waypoints" {
  let fb = match_fb(repeated_route(3, skip_waypoints=true))
  assert_false(fb_has_field(fb, 3))
}

///|
fn assert_fb_overview_by_legs(fb : @flatbuffers.Table) -> Unit raise {
  assert_true(fb_has_field(fb, 4))
  let routes = fb.vector_tables(4)
  assert_false(routes.is_empty())
  for route in routes {
    assert_false(fb_has_field(route, 5))
    assert_false(fb_has_field(route, 6))
    let legs = route.vector_tables(7)
    assert_false(legs.is_empty())
    for leg in legs {
      let polyline = leg.get_string(6)
      assert_true(
        (polyline is Some(line) && !line.is_empty()) || leg.vector_len(7) > 0,
      )
    }
  }
}

///|
test "unit_tests/library/match.cpp::match/test_match_fb_overview_by_legs" {
  let route = repeated_route(3)
  route.overview = ByLegs
  assert_fb_overview_by_legs(match_fb(route))
}

///|
fn assert_json_overview_by_legs(routes : ArrayView[@json.Value]) -> Unit raise {
  assert_true(routes.length() > 0)
  for route in routes {
    let route = as_object(route)
    assert_false(route.values.contains("geometry"))
    let legs = as_array(route.values["legs"])
    assert_false(legs.is_empty())
    for leg in legs {
      let leg = as_object(leg)
      assert_true(leg.values.contains("geometry"))
      assert_false(as_string(leg.values["geometry"]).is_empty())
    }
  }
}

///|
test "unit_tests/library/match.cpp::match/test_match_json_overview_by_legs" {
  let route = repeated_route(3)
  route.overview = ByLegs
  let (status, response) = match_json(
    @osrm_api.MatchParameters::new(route~),
    false,
  )
  assert_true(status is @base.Ok || status is @base.Error)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_json_overview_by_legs(as_array(response.values["matchings"]))
}

///|
test "unit_tests/library/match.cpp::match/test_match_old_api" {
  test_match(true)
}

///|
test "unit_tests/library/match.cpp::match/test_match_new_api" {
  test_match(false)
}

///|
test "unit_tests/library/match.cpp::match/test_match_skip_waypoints_old_api" {
  test_match_skip_waypoints(true)
}

///|
test "unit_tests/library/match.cpp::match/test_match_skip_waypoints_new_api" {
  test_match_skip_waypoints(false)
}

///|
test "unit_tests/library/match.cpp::match/test_match_split_old_api" {
  test_match_split(true)
}

///|
test "unit_tests/library/match.cpp::match/test_match_split_new_api" {
  test_match_split(false)
}
