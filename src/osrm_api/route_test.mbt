// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/library/route.cpp

///|
fn route_json(
  params : @osrm_api.RouteParameters,
  json_only : Bool,
) -> @json.Object raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  if json_only {
    let (status, response) = engine.route(params)
    assert_true(status is @base.Ok)
    response
  } else {
    let result = new_json_result()
    let status = engine.route_with_status(params, result)
    assert_true(status is @base.Ok)
    json_payload(result.val)
  }
}

///|
fn reference_json(value : Json) -> @json.Value {
  match value {
    Null => Null(@json.Null::{ })
    True => True(@json.True::{ })
    False => False(@json.False::{ })
    Number(value, ..) => Number({ value, })
    String(value) => String({ value, })
    Array(items) => Array({ values: items.map(reference_json), })
    Object(fields) => {
      let values = Map([])
      for key, item in fields {
        values[key] = reference_json(item)
      }
      Object({ values, })
    }
  }
}

///|
fn test_route_same_coordinates_fixture(json_only : Bool) -> Unit raise {
  let params = repeated_route(2)
  params.steps = true
  let response = route_json(params, json_only)
  for waypoint in as_array(response.values["waypoints"]) {
    let object = as_object(waypoint)
    let distance = (as_number(object.values["distance"]) * 1000000.0).round()
    object.values["hint"] = String({ value: "", })
    object.values["distance"] = Number({ value: distance, })
  }
  let expected = @core_json.parse(
    (
      #| {
      #|   "code":"Ok",
      #|   "waypoints":[
      #|     {"name":"Boulevard du Larvotto","location":[7.437070,43.749248],"distance":137249,"hint":""},
      #|     {"name":"Boulevard du Larvotto","location":[7.437070,43.749248],"distance":137249,"hint":""}
      #|   ],
      #|   "routes":[{
      #|     "distance":0,"duration":0,"weight":0,"weight_name":"routability","geometry":"yw_jGupkl@??",
      #|     "legs":[{
      #|       "distance":0,"duration":0,"weight":0,"summary":"Boulevard du Larvotto",
      #|       "steps":[{
      #|         "duration":0,"distance":0,"weight":0,"geometry":"yw_jGupkl@??",
      #|         "name":"Boulevard du Larvotto","mode":"driving","driving_side":"right",
      #|         "maneuver":{"location":[7.437070,43.749248],"bearing_before":0,"bearing_after":238,"type":"depart"},
      #|         "intersections":[{"location":[7.437070,43.749248],"bearings":[238],"entry":[true],"out":0}]
      #|       },{
      #|         "duration":0,"distance":0,"weight":0,"geometry":"yw_jGupkl@",
      #|         "name":"Boulevard du Larvotto","mode":"driving","driving_side":"right",
      #|         "maneuver":{"location":[7.437070,43.749248],"bearing_before":238,"bearing_after":0,"type":"arrive"},
      #|         "intersections":[{"location":[7.437070,43.749248],"bearings":[58],"entry":[true],"in":0}]
      #|       }]
      #|     }]
      #|   }]
      #| }
    ),
  )
  let reason = @ref.Ref("")
  if !@json.compare(reference_json(expected), Object(response), reason) {
    fail(reason.val)
  }
}

///|
fn assert_zero_duration_distance(object : @json.Object) -> Unit raise {
  assert_eq(as_number(object.values["distance"]), 0.0)
  assert_eq(as_number(object.values["duration"]), 0.0)
}

///|
fn assert_zero_route_steps(legs : ArrayView[@json.Value]) -> Unit raise {
  for leg in legs {
    let leg = as_object(leg)
    assert_zero_duration_distance(leg)
    ignore(as_string(leg.values["summary"]))
    let steps = as_array(leg.values["steps"])
    assert_false(steps.is_empty())
    for index, step in steps {
      let step = as_object(step)
      assert_zero_duration_distance(step)
      assert_false(as_string(step.values["geometry"]).is_empty())
      assert_false(as_string(step.values["name"]).is_empty())
      let maneuver = as_object(step.values["maneuver"])
      assert_false(as_string(maneuver.values["type"]).is_empty())
      for intersection in as_array(step.values["intersections"]) {
        let intersection = as_object(intersection).values
        assert_json_coordinate_bounds(intersection["location"])
        let bearings = as_array(intersection["bearings"])
        assert_false(bearings.is_empty())
        assert_eq(bearings.length(), as_array(intersection["entry"]).length())
        for bearing in bearings {
          let bearing = as_number(bearing)
          assert_true(bearing >= 0.0 && bearing <= 360.0)
        }
        if index > 0 {
          assert_true(
            as_number(intersection["in"]) < bearings.length().to_double(),
          )
        }
        if index + 1 < steps.length() {
          assert_true(
            as_number(intersection["out"]) < bearings.length().to_double(),
          )
        }
      }
    }
  }
}

///|
fn test_same_coordinates(json_only : Bool, skip_waypoints : Bool) -> Unit raise {
  let params = repeated_route(3, skip_waypoints~)
  params.steps = true
  let response = route_json(params, json_only)
  assert_eq(as_string(response.values["code"]), "Ok")
  if skip_waypoints {
    assert_false(response.values.contains("waypoints"))
  } else {
    let waypoints = as_array(response.values["waypoints"])
    assert_eq(waypoints.length(), 3)
    for waypoint in waypoints {
      let values = as_object(waypoint).values
      ignore(as_string(values["name"]))
      assert_json_coordinate_bounds(values["location"])
      assert_false(as_string(values["hint"]).is_empty())
    }
  }
  let routes = as_array(response.values["routes"])
  assert_false(routes.is_empty())
  for route in routes {
    let route = as_object(route)
    assert_zero_duration_distance(route)
    assert_false(as_string(route.values["geometry"]).is_empty())
    let legs = as_array(route.values["legs"])
    assert_false(legs.is_empty())
    if !skip_waypoints {
      assert_zero_route_steps(legs)
    }
  }
}

///|
fn test_route_same_coordinates(json_only : Bool) -> Unit raise {
  test_same_coordinates(json_only, false)
}

///|
fn test_route_same_coordinates_no_waypoints(json_only : Bool) -> Unit raise {
  test_same_coordinates(json_only, true)
}

///|
fn assert_component_route(
  coordinates : Array[@geo.Coordinate],
  json_only : Bool,
) -> Unit raise {
  let response = route_json(route_for(coordinates), json_only)
  assert_eq(as_string(response.values["code"]), "Ok")
  let waypoints = as_array(response.values["waypoints"])
  assert_eq(waypoints.length(), coordinates.length())
  for waypoint in waypoints {
    assert_json_coordinate_bounds(as_object(waypoint).values["location"])
  }
}

///|
fn test_route_response_for_locations_in_small_component(
  json_only : Bool,
) -> Unit raise {
  assert_component_route(small_component(), json_only)
}

///|
fn test_route_response_for_locations_in_big_component(
  json_only : Bool,
) -> Unit raise {
  assert_component_route(big_component(), json_only)
}

///|
fn test_route_response_for_locations_across_components(
  json_only : Bool,
) -> Unit raise {
  assert_component_route(mixed_components(), json_only)
}

///|
fn test_route_user_disables_generating_hints(json_only : Bool) -> Unit raise {
  let params = repeated_route(2)
  params.steps = true
  params.base.generate_hints = false
  let response = route_json(params, json_only)
  for waypoint in as_array(response.values["waypoints"]) {
    assert_false(as_object(waypoint).values.contains("hint"))
  }
}

///|
fn route_annotations(response : @json.Object) -> @json.Object raise {
  let routes = as_array(response.values["routes"])
  let legs = as_array(as_object(routes[0]).values["legs"])
  as_object(as_object(legs[0]).values["annotation"])
}

///|
fn speed_annotation_matches_duration_and_distance(
  json_only : Bool,
) -> Unit raise {
  let params = repeated_route(2)
  params.annotations_type = @engine_api.RouteAnnotationsType::Duration |
    @engine_api.RouteAnnotationsType::Distance |
    @engine_api.RouteAnnotationsType::Speed
  let annotations = route_annotations(route_json(params, json_only)).values
  let speeds = as_array(annotations["speed"])
  let durations = as_array(annotations["duration"])
  let distances = as_array(annotations["distance"])
  assert_eq(speeds.length(), 1)
  for index, value in speeds {
    let speed = as_number(value)
    let duration = as_number(durations[index])
    let distance = as_number(distances[index])
    let computed = (distance / duration * 10.0).round() / 10.0
    assert_eq(speed, if computed.is_nan() { 0.0 } else { computed })
    assert_eq(speed, 0.0)
    assert_eq(distance, 0.0)
    assert_eq(duration, 0.0)
  }
}

///|
fn test_manual_setting_of_annotations_property(json_only : Bool) -> Unit raise {
  let params = repeated_route(2)
  params.annotations = true
  let response = route_json(params, json_only)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_eq(route_annotations(response).values.length(), 7)
}

///|
fn route_fb(params : @osrm_api.RouteParameters) -> @flatbuffers.Table raise {
  let engine = make_osrm_fixture()
  defer engine.close()
  let result = new_fb_result()
  let status = engine.route_with_status(params, result)
  assert_true(status is @base.Ok)
  let fb = fb_payload(result.val)
  assert_false(fb.get_bool(0, false))
  fb
}

///|
fn assert_route_fb_steps(legs : ArrayView[@flatbuffers.Table]) -> Unit raise {
  for leg in legs {
    assert_eq(leg.get_f64(0, 0.0), 0.0)
    assert_eq(leg.get_f64(1, 0.0), 0.0)
    assert_true(fb_has_field(leg, 5))
    let steps = leg.vector_tables(5)
    assert_false(steps.is_empty())
    for index, step in steps {
      assert_eq(step.get_f32(0, 0.0), 0.0)
      assert_eq(step.get_f32(1, 0.0), 0.0)
      assert_true(step.get_table(11) is Some(_))
      assert_true(fb_has_field(step, 12))
      for intersection in step.vector_tables(12) {
        assert_fb_coordinate_bounds(intersection, 0)
        assert_true(fb_has_field(intersection, 1))
        let bearings = intersection.vector_i16(1)
        assert_false(bearings.is_empty())
        for bearing in bearings {
          assert_true(bearing >= 0 && bearing <= 360)
        }
        if index > 0 {
          assert_true(
            intersection.get_u32(4, 0U) <
            bearings.length().reinterpret_as_uint(),
          )
        }
        if index + 1 < steps.length() {
          assert_true(
            intersection.get_u32(5, 0U) <
            bearings.length().reinterpret_as_uint(),
          )
        }
      }
    }
  }
}

///|
fn test_route_fb_response(skip_waypoints : Bool) -> Unit raise {
  let params = repeated_route(3, skip_waypoints~)
  params.steps = true
  let fb = route_fb(params)
  if skip_waypoints {
    assert_false(fb_has_field(fb, 3))
  } else {
    assert_true(fb_has_field(fb, 3))
    let waypoints = fb.vector_tables(3)
    assert_eq(waypoints.length(), 3)
    for waypoint in waypoints {
      assert_fb_coordinate_bounds(waypoint, 3)
      assert_false(require_value(waypoint.get_string(0)).is_empty())
    }
  }
  assert_true(fb_has_field(fb, 4))
  let routes = fb.vector_tables(4)
  assert_false(routes.is_empty())
  for route in routes {
    assert_eq(route.get_f32(0, 0.0), 0.0)
    assert_eq(route.get_f32(1, 0.0), 0.0)
    let legs = route.vector_tables(7)
    assert_false(legs.is_empty())
    if !skip_waypoints {
      assert_route_fb_steps(legs)
    }
  }
}

///|
test "unit_tests/library/route.cpp::route/test_route_serialize_fb" {
  test_route_fb_response(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_serialize_fb_skip_waypoints" {
  test_route_fb_response(true)
}

///|
test "successful FlatBuffers route retains fields from nested tables" {
  let params = repeated_route(2)
  params.steps = true
  params.annotations = true
  let response = route_fb(params)
  assert_eq(response.vector_tables(3).length(), 2)
  let routes = response.vector_tables(4)
  assert_eq(routes.length(), 1)
  let legs = routes[0].vector_tables(7)
  assert_eq(legs.length(), 1)
  let annotations = require_value(legs[0].get_table(4))
  assert_false(annotations.vector_u32(2).is_empty())
  let metadata = require_value(annotations.get_table(6))
  assert_false(metadata.vector_strings(0).is_empty())
  assert_route_fb_steps(legs)
}

///|
test "unit_tests/library/route.cpp::route/test_route_fb_overview_by_legs" {
  let params = repeated_route(3)
  params.overview = ByLegs
  assert_fb_overview_by_legs(route_fb(params))
}

///|
test "unit_tests/library/route.cpp::route/test_route_fb_overview_full_no_leg_geometry" {
  let params = repeated_route(3)
  params.overview = Full
  let fb = route_fb(params)
  assert_true(fb_has_field(fb, 4))
  let routes = fb.vector_tables(4)
  assert_false(routes.is_empty())
  for route in routes {
    let polyline = route.get_string(5)
    assert_true(
      (polyline is Some(line) && !line.is_empty()) || route.vector_len(6) > 0,
    )
    let legs = route.vector_tables(7)
    assert_false(legs.is_empty())
    for leg in legs {
      assert_false(fb_has_field(leg, 6))
      assert_false(fb_has_field(leg, 7))
    }
  }
}

///|
fn test_route_json_overview_by_legs(json_only : Bool) -> Unit raise {
  let params = repeated_route(3)
  params.overview = ByLegs
  let response = route_json(params, json_only)
  assert_eq(as_string(response.values["code"]), "Ok")
  assert_json_overview_by_legs(as_array(response.values["routes"]))
}

///|
test "unit_tests/library/route.cpp::route/test_route_json_overview_full_no_leg_geometry" {
  let params = repeated_route(3)
  params.overview = Full
  let response = route_json(params, false)
  assert_eq(as_string(response.values["code"]), "Ok")
  let routes = as_array(response.values["routes"])
  assert_false(routes.is_empty())
  for route in routes {
    let values = as_object(route).values
    assert_true(values.contains("geometry"))
    assert_false(as_string(values["geometry"]).is_empty())
    let legs = as_array(values["legs"])
    assert_false(legs.is_empty())
    for leg in legs {
      assert_false(as_object(leg).values.contains("geometry"))
    }
  }
}

///|
test "unit_tests/library/route.cpp::route/test_route_same_coordinates_fixture_old_api" {
  test_route_same_coordinates_fixture(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_same_coordinates_fixture_new_api" {
  test_route_same_coordinates_fixture(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_same_coordinates_old_api" {
  test_route_same_coordinates(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_same_coordinates_new_api" {
  test_route_same_coordinates(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_same_coordinates_no_waypoints_old_api" {
  test_route_same_coordinates_no_waypoints(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_same_coordinates_no_waypoints_new_api" {
  test_route_same_coordinates_no_waypoints(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_response_for_locations_in_small_component_old_api" {
  test_route_response_for_locations_in_small_component(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_response_for_locations_in_small_component_new_api" {
  test_route_response_for_locations_in_small_component(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_response_for_locations_in_big_component_old_api" {
  test_route_response_for_locations_in_big_component(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_response_for_locations_in_big_component_new_api" {
  test_route_response_for_locations_in_big_component(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_response_for_locations_across_components_old_api" {
  test_route_response_for_locations_across_components(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_response_for_locations_across_components_new_api" {
  test_route_response_for_locations_across_components(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_user_disables_generating_hints_old_api" {
  test_route_user_disables_generating_hints(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_user_disables_generating_hints_new_api" {
  test_route_user_disables_generating_hints(false)
}

///|
test "unit_tests/library/route.cpp::route/speed_annotation_matches_duration_and_distance_old_api" {
  speed_annotation_matches_duration_and_distance(true)
}

///|
test "unit_tests/library/route.cpp::route/speed_annotation_matches_duration_and_distance_new_api" {
  speed_annotation_matches_duration_and_distance(false)
}

///|
test "unit_tests/library/route.cpp::route/test_manual_setting_of_annotations_property_old_api" {
  test_manual_setting_of_annotations_property(true)
}

///|
test "unit_tests/library/route.cpp::route/test_manual_setting_of_annotations_property_new_api" {
  test_manual_setting_of_annotations_property(false)
}

///|
test "unit_tests/library/route.cpp::route/test_route_json_overview_by_legs_old_api" {
  test_route_json_overview_by_legs(true)
}

///|
test "unit_tests/library/route.cpp::route/test_route_json_overview_by_legs_new_api" {
  test_route_json_overview_by_legs(false)
}
