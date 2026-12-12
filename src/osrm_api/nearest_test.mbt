// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/nearest.cpp

///|
fn nearest_json(
  params : @osrm_api.NearestParameters,
  json_only : Bool,
) -> (@base.Status, @json.Object) raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  if json_only {
    engine.nearest(params)
  } else {
    let result = new_json_result()
    let status = engine.nearest_with_status(params, result)
    (status, json_payload(result.val))
  }
}

///|
fn assert_nearest_distances(waypoints : Array[@json.Value]) -> Unit raise {
  assert_false(waypoints.is_empty())
  for waypoint in waypoints {
    assert_true(as_number(as_object(waypoint).values["distance"]) >= 0.0)
  }
}

///|
fn test_nearest_response(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(coordinates=[dummy_location()])
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_nearest_distances(as_array(response.values["waypoints"]))
}

///|
fn test_nearest_response_skip_waypoints(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(coordinates=[dummy_location()])
  base.skip_waypoints = true
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_false(response.values.contains("waypoints"))
}

///|
fn test_nearest_response_no_coordinates(json_only : Bool) -> Unit raise {
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(),
    json_only,
  )
  assert_true(status is @base.Error)
  assert_eq(as_string(response.values["code"]), "InvalidOptions")
}

///|
fn test_nearest_response_multiple_coordinates(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(coordinates=[
    dummy_location(),
    dummy_location(),
  ])
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  let groups = as_array(response.values["waypoints"])
  assert_eq(groups.length(), 2)
  for group in groups {
    assert_nearest_distances(as_array(group))
  }
}

///|
fn test_nearest_response_all_unmatched_coordinates(
  json_only : Bool,
) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=[zero_coordinate(), zero_coordinate(), zero_coordinate()],
    radiuses=[Some(1.0), Some(1.0), Some(1.0)],
  )
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  let groups = as_array(response.values["waypoints"])
  assert_eq(groups.length(), 3)
  for group in groups {
    let slot = as_object(group)
    assert_eq(as_string(slot.values["code"]), "NoSegment")
    assert_eq(
      as_string(slot.values["message"]),
      "Could not find a matching segment for coordinate",
    )
  }
}

///|
fn test_nearest_response_one_unmatched_coordinate(
  json_only : Bool,
) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=[dummy_location(), zero_coordinate()],
    radiuses=[None, Some(1.0)],
  )
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  let groups = as_array(response.values["waypoints"])
  assert_eq(groups.length(), 2)
  assert_nearest_distances(as_array(groups[0]))
  assert_eq(as_string(as_object(groups[1]).values["code"]), "NoSegment")
}

///|
fn test_nearest_response_too_many_coordinates(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=Array::make(11, dummy_location()),
  )
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Error)
  assert_eq(as_string(response.values["code"]), "TooBig")
}

///|
fn test_nearest_response_per_coordinate_options(json_only : Bool) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=[dummy_location(), dummy_location()],
    bearings=[Some({ bearing: 0, range: 180, }), None],
    radiuses=[Some(100.0), None],
  )
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Ok)
  let groups = as_array(response.values["waypoints"])
  assert_eq(groups.length(), 2)
  for group in groups {
    assert_false(as_array(group).is_empty())
  }
}

///|
fn test_nearest_response_first_unmatched_coordinate(
  json_only : Bool,
) -> Unit raise {
  let base = @engine_api.BaseParameters::new(
    coordinates=[zero_coordinate(), dummy_location()],
    radiuses=[Some(1.0), None],
  )
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~),
    json_only,
  )
  assert_true(status is @base.Ok)
  let groups = as_array(response.values["waypoints"])
  assert_eq(groups.length(), 2)
  assert_eq(as_string(as_object(groups[0]).values["code"]), "NoSegment")
  assert_nearest_distances(as_array(groups[1]))
}

///|
fn test_nearest_response_for_location_in_small_component(
  json_only : Bool,
) -> Unit raise {
  let base = @engine_api.BaseParameters::new(coordinates=[small_component()[0]])
  let (status, response) = nearest_json(
    @osrm_api.NearestParameters::new(base~, number_of_results=3U),
    json_only,
  )
  assert_true(status is @base.Ok)
  assert_eq(as_string(response.values["code"]), "Ok")
  let waypoints = as_array(response.values["waypoints"])
  assert_false(waypoints.is_empty())
  for waypoint in waypoints {
    let values = as_object(waypoint).values
    assert_true(as_number(values["distance"]) < 20.0)
    let nodes = as_array(values["nodes"])
    assert_eq(nodes.length(), 2)
    assert_true(as_number(nodes[0]) != 0.0)
    assert_true(as_number(nodes[1]) != 0.0)
  }
}

///|
fn nearest_fb(
  params : @osrm_api.NearestParameters,
) -> (@base.Status, @flatbuffers.Table) raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  let result = new_fb_result()
  let status = engine.nearest_with_status(params, result)
  (status, fb_payload(result.val))
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_fb_serialization_multiple_coordinates" {
  let base = @engine_api.BaseParameters::new(
    coordinates=[dummy_location(), zero_coordinate()],
    radiuses=[None, Some(1.0)],
  )
  let (status, fb) = nearest_fb(@osrm_api.NearestParameters::new(base~))
  assert_true(status is @base.Ok)
  assert_false(fb.get_bool(0, false))
  assert_false(fb_has_field(fb, 3))
  assert_true(fb_has_field(fb, 6))
  let groups = fb.vector_tables(6)
  assert_eq(groups.length(), 2)
  assert_true(groups[0].get_bool(0, false))
  assert_true(groups[0].vector_len(1) > 0)
  assert_false(groups[1].get_bool(0, false))
  let error = require_value(groups[1].get_table(2))
  assert_eq(require_value(error.get_string(0)), "NoSegment")
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_fb_serialization_multiple_coordinates_skip_waypoints" {
  let base = @engine_api.BaseParameters::new(coordinates=[
    dummy_location(),
    dummy_location(),
  ])
  base.skip_waypoints = true
  let (status, fb) = nearest_fb(@osrm_api.NearestParameters::new(base~))
  assert_true(status is @base.Ok)
  assert_false(fb.get_bool(0, false))
  assert_false(fb_has_field(fb, 3))
  assert_false(fb_has_field(fb, 6))
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_fb_serialization" {
  let base = @engine_api.BaseParameters::new(coordinates=[dummy_location()])
  let (status, fb) = nearest_fb(@osrm_api.NearestParameters::new(base~))
  assert_true(status is @base.Ok)
  assert_false(fb.get_bool(0, false))
  assert_true(fb_has_field(fb, 3))
  let waypoints = fb.vector_tables(3)
  assert_false(waypoints.is_empty())
  for waypoint in waypoints {
    assert_true(waypoint.get_f32(1, 0.0) >= 0.0)
    let nodes = require_value(waypoint.get_struct_bytes(4, 16))
    assert_true(nodes.unsafe_read_uint64_le(0) != 0UL)
    assert_true(nodes.unsafe_read_uint64_le(8) != 0UL)
  }
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_fb_serialization_skip_waypoints" {
  let base = @engine_api.BaseParameters::new(coordinates=[dummy_location()])
  base.skip_waypoints = true
  let (status, fb) = nearest_fb(@osrm_api.NearestParameters::new(base~))
  assert_true(status is @base.Ok)
  assert_false(fb.get_bool(0, false))
  assert_false(fb_has_field(fb, 3))
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_fb_error" {
  let (status, fb) = nearest_fb(@osrm_api.NearestParameters::new())
  assert_true(status is @base.Error)
  assert_true(fb.get_bool(0, false))
  let error = require_value(fb.get_table(1))
  assert_eq(require_value(error.get_string(0)), "InvalidOptions")
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_old_api" {
  test_nearest_response(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_new_api" {
  test_nearest_response(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_skip_waypoints_old_api" {
  test_nearest_response_skip_waypoints(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_skip_waypoints_new_api" {
  test_nearest_response_skip_waypoints(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_no_coordinates_old_api" {
  test_nearest_response_no_coordinates(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_no_coordinates_new_api" {
  test_nearest_response_no_coordinates(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_multiple_coordinates_old_api" {
  test_nearest_response_multiple_coordinates(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_multiple_coordinates_new_api" {
  test_nearest_response_multiple_coordinates(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_all_unmatched_coordinates_old_api" {
  test_nearest_response_all_unmatched_coordinates(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_all_unmatched_coordinates_new_api" {
  test_nearest_response_all_unmatched_coordinates(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_one_unmatched_coordinate_old_api" {
  test_nearest_response_one_unmatched_coordinate(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_one_unmatched_coordinate_new_api" {
  test_nearest_response_one_unmatched_coordinate(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_too_many_coordinates_old_api" {
  test_nearest_response_too_many_coordinates(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_too_many_coordinates_new_api" {
  test_nearest_response_too_many_coordinates(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_per_coordinate_options_old_api" {
  test_nearest_response_per_coordinate_options(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_per_coordinate_options_new_api" {
  test_nearest_response_per_coordinate_options(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_first_unmatched_coordinate_old_api" {
  test_nearest_response_first_unmatched_coordinate(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_first_unmatched_coordinate_new_api" {
  test_nearest_response_first_unmatched_coordinate(false)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_for_location_in_small_component_old_api" {
  test_nearest_response_for_location_in_small_component(true)
}

///|
test "unit_tests/library/nearest.cpp::nearest/test_nearest_response_for_location_in_small_component_new_api" {
  test_nearest_response_for_location_in_small_component(false)
}
