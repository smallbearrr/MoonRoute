// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/trip.cpp

///|
fn trip_json(
  engine : @osrm_api.OSRM,
  params : @osrm_api.TripParameters,
  json_only : Bool,
) -> (@base.Status, @json.Object) raise {
  if json_only {
    engine.trip(params)
  } else {
    let result = new_json_result()
    let status = engine.trip_with_status(params, result)
    (status, json_payload(result.val))
  }
}

///|
fn route_for(coordinates : Array[@geo.Coordinate]) -> @osrm_api.RouteParameters {
  @osrm_api.RouteParameters::new(
    base=@engine_api.BaseParameters::new(coordinates~),
  )
}

///|
fn mixed_components() -> Array[@geo.Coordinate] {
  let small = small_component()
  let big = big_component()
  [small[0], big[0], small[1], big[1]]
}

///|
fn assert_coordinate_bounds(lon : Double, lat : Double) -> Unit raise {
  assert_true(lon >= -180.0 && lon <= 180.0)
  assert_true(lat >= -90.0 && lat <= 90.0)
}

///|
fn assert_json_coordinate_bounds(location : @json.Value) -> Unit raise {
  let location = as_array(location)
  assert_coordinate_bounds(as_number(location[0]), as_number(location[1]))
}

///|
fn assert_fb_coordinate_bounds(
  table : @flatbuffers.Table,
  slot : Int32,
) -> Unit raise {
  let location = require_value(table.get_struct_bytes(slot, 8))
  let lon = Float::reinterpret_from_uint(location.unsafe_read_uint32_le(0)).to_double()
  let lat = Float::reinterpret_from_uint(location.unsafe_read_uint32_le(4)).to_double()
  assert_coordinate_bounds(lon, lat)
}

///|
fn assert_trip_json(
  params : @osrm_api.TripParameters,
  json_only : Bool,
) -> Unit raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  let (status, response) = trip_json(engine, params, json_only)
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  let waypoints = as_array(response.values["waypoints"])
  assert_eq(waypoints.length(), params.route.base.coordinates.length())
  let trips = as_array(response.values["trips"])
  assert_eq(trips.length(), 1)
  for waypoint in waypoints {
    let values = as_object(waypoint).values
    assert_json_coordinate_bounds(values["location"])
    let trip = as_number(values["trips_index"])
    let pos = as_number(values["waypoint_index"])
    assert_true(trip >= 0.0 && trip < trips.length().to_double())
    assert_true(pos >= 0.0 && pos < waypoints.length().to_double())
  }
}

///|
fn test_roundtrip_response_for_locations_in_small_component(
  json_only : Bool,
) -> Unit raise {
  assert_trip_json(
    @osrm_api.TripParameters::new(route=route_for(small_component())),
    json_only,
  )
}

///|
fn test_roundtrip_response_for_locations_in_small_component_skip_waypoints(
  json_only : Bool,
) -> Unit raise {
  let route = route_for(small_component())
  route.base.skip_waypoints = true
  let engine = make_osrm_fixture()
  defer engine.close()
  let (status, response) = trip_json(
    engine,
    @osrm_api.TripParameters::new(route~),
    json_only,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_false(response.values.contains("waypoints"))
}

///|
fn test_roundtrip_response_for_locations_in_big_component(
  json_only : Bool,
) -> Unit raise {
  assert_trip_json(
    @osrm_api.TripParameters::new(route=route_for(big_component())),
    json_only,
  )
}

///|
fn test_roundtrip_response_for_locations_across_components(
  json_only : Bool,
) -> Unit raise {
  assert_trip_json(
    @osrm_api.TripParameters::new(route=route_for(mixed_components())),
    json_only,
  )
}

///|
fn test_tfse_1(json_only : Bool) -> Unit raise {
  let params = @osrm_api.TripParameters::new(
    route=route_for(small_component()),
    source=First,
    destination=Last,
    roundtrip=false,
  )
  assert_trip_json(params, json_only)
}

///|
fn test_tfse_2(json_only : Bool) -> Unit raise {
  let big = big_component()
  let params = @osrm_api.TripParameters::new(
    route=route_for([big[0], big[2], big[1]]),
    source=First,
    destination=Last,
    roundtrip=false,
  )
  assert_trip_json(params, json_only)
}

///|
fn test_tfse_illegal_parameters(json_only : Bool) -> Unit raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  let route = route_for(big_component())
  let cases : Array[(@osrm_api.SourceType, @osrm_api.DestinationType, Bool)] = [
    (Any, Any, false),
    (Any, Any, false),
    (First, Any, true),
    (Any, Any, false),
    (Any, Last, true),
    (Any, Any, false),
    (Any, Last, true),
    (First, Any, true),
  ]
  for (source, destination, ok) in cases {
    let params = @osrm_api.TripParameters::new(
      route~,
      source~,
      destination~,
      roundtrip=false,
    )
    let (status, response) = trip_json(engine, params, json_only)
    if ok {
      assert_true(status is @base.Ok)
      assert_eq(as_string(response.values["code"]), "Ok")
    } else {
      assert_true(status is @base.Error)
      assert_eq(as_string(response.values["code"]), "NotImplemented")
    }
  }
}

///|
fn test_tfse_legal_parameters(json_only : Bool) -> Unit raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  let route = route_for(big_component())
  let cases : Array[(@osrm_api.SourceType, @osrm_api.DestinationType, Bool)] = [
    (Any, Any, true),
    (Any, Any, true),
    (First, Any, true),
    (Any, Any, true),
    (Any, Any, true),
    (Any, Last, true),
    (Any, Last, true),
    (First, Any, true),
    (First, Any, true),
    (Any, Last, true),
    (First, Last, true),
    (Any, Any, true),
    (Any, Any, true),
    (Any, Any, true),
    (Any, Any, true),
    (First, Last, false),
    (Any, Last, true),
    (First, Any, true),
    (First, Last, true),
  ]
  for (source, destination, roundtrip) in cases {
    let params = @osrm_api.TripParameters::new(
      route~,
      source~,
      destination~,
      roundtrip~,
    )
    let (status, response) = trip_json(engine, params, json_only)
    assert_true(status is @base.Ok)
    assert_eq(as_string(response.values["code"]), "Ok")
  }
}

///|
fn trip_fb(route : @osrm_api.RouteParameters) -> @flatbuffers.Table raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  let result = new_fb_result()
  let status = engine.trip_with_status(
    @osrm_api.TripParameters::new(route~),
    result,
  )
  assert_true(status is @base.Ok)
  let fb = fb_payload(result.val)
  assert_false(fb.get_bool(0, false))
  fb
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_fb_serialization" {
  let fb = trip_fb(route_for(small_component()))
  assert_true(fb_has_field(fb, 3))
  let waypoints = fb.vector_tables(3)
  assert_eq(waypoints.length(), 3)
  assert_true(fb_has_field(fb, 4))
  let trips = fb.vector_tables(4)
  assert_eq(trips.length(), 1)
  for waypoint in waypoints {
    assert_fb_coordinate_bounds(waypoint, 3)
    assert_true(waypoint.get_u32(8, 0U) < trips.length().reinterpret_as_uint())
    assert_true(
      waypoint.get_u32(6, 0U) < waypoints.length().reinterpret_as_uint(),
    )
  }
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_fb_serialization_skip_waypoints" {
  let route = route_for(small_component())
  route.base.skip_waypoints = true
  assert_false(fb_has_field(trip_fb(route), 3))
}

///|
test "unit_tests/library/trip.cpp::trip/test_trip_fb_overview_by_legs" {
  let route = route_for(small_component())
  route.overview = ByLegs
  assert_fb_overview_by_legs(trip_fb(route))
}

///|
test "unit_tests/library/trip.cpp::trip/test_trip_json_overview_by_legs" {
  let route = route_for(small_component())
  route.overview = ByLegs
  let engine = make_osrm_fixture()
  defer engine.close()
  let (status, response) = trip_json(
    engine,
    @osrm_api.TripParameters::new(route~),
    true,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_json_overview_by_legs(as_array(response.values["trips"]))
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_in_small_component_old_api" {
  test_roundtrip_response_for_locations_in_small_component(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_in_small_component_new_api" {
  test_roundtrip_response_for_locations_in_small_component(false)
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_in_small_component_skip_waypoints_old_api" {
  test_roundtrip_response_for_locations_in_small_component_skip_waypoints(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_in_small_component_skip_waypoints_new_api" {
  test_roundtrip_response_for_locations_in_small_component_skip_waypoints(false)
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_in_big_component_old_api" {
  test_roundtrip_response_for_locations_in_big_component(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_in_big_component_new_api" {
  test_roundtrip_response_for_locations_in_big_component(false)
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_across_components_old_api" {
  test_roundtrip_response_for_locations_across_components(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_roundtrip_response_for_locations_across_components_new_api" {
  test_roundtrip_response_for_locations_across_components(false)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_1_old_api" {
  test_tfse_1(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_1_new_api" {
  test_tfse_1(false)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_2_old_api" {
  test_tfse_2(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_2_new_api" {
  test_tfse_2(false)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_illegal_parameters_old_api" {
  test_tfse_illegal_parameters(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_illegal_parameters_new_api" {
  test_tfse_illegal_parameters(false)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_legal_parameters_old_api" {
  test_tfse_legal_parameters(true)
}

///|
test "unit_tests/library/trip.cpp::trip/test_tfse_legal_parameters_new_api" {
  test_tfse_legal_parameters(false)
}
