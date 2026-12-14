// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/json_factory.cpp, include/engine/api/json_factory.hpp, src/engine/api/json_factory.cpp

///|
test "unit_tests/engine/json_factory.cpp::json_factory/instructionTypeToString_test_size" {
  assert_eq(@model.instructionTypeToString(@model.Sliproad), "invalid")
}

///|
test "polyline quantizes negative halves away from zero" {
  let coordinates = [
    @geo.Coordinate::new(@geo.FixedLongitude(5), @geo.FixedLatitude(-5)),
  ]
  assert_eq(@engine_api.make_polyline(coordinates[:]).value, "@A")
  assert_eq(
    @engine_api.make_polyline(coordinates[:], precision=1000000U).value,
    "HI",
  )
}

///|
fn sample_route_step() -> @engine_guidance.RouteStep {
  let maneuver = @engine_guidance.getInvalidStepManeuver()
  maneuver.waypoint_type = Depart
  {
    from_id: 0U,
    name_id: 0U,
    is_segregated: false,
    name: "",
    ref: "",
    pronunciation: "",
    destinations: "",
    exits: "",
    rotary_name: "",
    rotary_pronunciation: "",
    duration: 1.0,
    distance: 12.0,
    weight: 1.0,
    mode: @model.TRAVEL_MODE_DRIVING,
    maneuver,
    geometry_begin: 0,
    geometry_end: 2,
    intersections: [],
    is_left_hand_driving: false,
  }
}

///|
fn sample_line_string() -> @json.Object {
  let points = [
    @geo.Coordinate::new(@geo.FixedLongitude(0), @geo.FixedLatitude(0)),
    @geo.Coordinate::new(@geo.FixedLongitude(1), @geo.FixedLatitude(1)),
  ]
  @engine_api.make_geojson_geometry(points[:])
}

///|
fn append_line_string_point(geometry : @json.Object) -> Unit raise {
  guard geometry.values.get("coordinates") is Some(@json.Value::Array(points)) else {
    fail("expected GeoJSON coordinates")
  }
  points.values.push(points.values[0])
}

///|
fn assert_json_field(
  object : @json.Object,
  key : String,
  expected : @json.Value,
) -> Unit raise {
  guard object.values.get(key) is Some(actual) else {
    fail("missing JSON field: \{key}")
  }
  let reason = Ref("")
  if !@json.compare(expected, actual, reason) {
    fail("\{key}: \{reason.val}")
  }
}

///|
fn assert_route_step_class_order(
  class_names_by_bit : ArrayView[String],
  expected : ArrayView[String],
) -> Unit raise {
  let properties = @model.ProfileProperties::new()
  for index, name in class_names_by_bit {
    properties.set_class_name(index, name)
  }
  let mask = @model.getClassData(0) | @model.getClassData(1)
  let intersection = @engine_guidance.get_invalid_intersection()
  intersection.classes = @model.getClassIndexes(mask).map(index => {
    properties.get_class_name_for_index(index)
  })
  let step = sample_route_step()
  step.intersections = [intersection]
  let result = @engine_api.make_route_step(
    step,
    @json.Value::Object(sample_line_string()),
  )
  guard result.values.get("intersections")
    is Some(@json.Value::Array(intersections)) &&
    intersections.values is [@json.Value::Object(rendered)] else {
    fail("expected one route step intersection")
  }
  assert_json_field(
    rendered,
    "classes",
    @json.Value::Array({
      values: [
        for name in expected => @json.Value::String({ value: name, })
      ],
    }),
  )
}

///|
test "route step emits motorway before restricted when restricted is assigned first" {
  assert_route_step_class_order(
    ["restricted", "motorway", "toll", "ferry", "tunnel"],
    ["motorway", "restricted"],
  )
}

///|
test "route step emits toll before motorway when motorway is assigned first" {
  assert_route_step_class_order(
    ["motorway", "toll", "ferry", "restricted", "tunnel"],
    ["toll", "motorway"],
  )
}

///|
test "route step owns its geometry" {
  let geometry = sample_line_string()
  let step = @engine_api.make_route_step(
    sample_route_step(),
    @json.Value::Object(geometry),
  )
  geometry.values["type"] = @json.Value::String({ value: "Point", })
  append_line_string_point(geometry)
  assert_json_field(step, "geometry", @json.Value::Object(sample_line_string()))
}

///|
test "route owns its legs and geometry" {
  let geometry = sample_line_string()
  let leg_distance : @json.Number = { value: 12.0, }
  let leg : @json.Object = {
    values: { "distance": @json.Value::Number(leg_distance) },
  }
  let legs : @json.JsonArray = { values: [@json.Value::Object(leg)], }
  let route = @engine_api.make_route(
    { distance: 12.0, duration: 1.0, weight: 1.0, },
    legs,
    Some(@json.Value::Object(geometry)),
    "duration",
  )
  legs.values.push(@json.Value::Object(leg))
  leg_distance.value = 34.0
  append_line_string_point(geometry)
  let expected_leg : @json.Object = {
    values: { "distance": @json.Value::Number({ value: 12.0, }) },
  }
  assert_json_field(
    route,
    "legs",
    @json.Value::Array({ values: [@json.Value::Object(expected_leg)], }),
  )
  assert_json_field(
    route,
    "geometry",
    @json.Value::Object(sample_line_string()),
  )
}

///|
test "route legs own leg and step geometries and annotations" {
  let geometry = sample_line_string()
  let step_geometry = sample_line_string()
  let distances : @json.JsonArray = {
    values: [@json.Value::Number({ value: 12.0, })],
  }
  let annotation : @json.Object = {
    values: { "distance": @json.Value::Array(distances) },
  }
  let leg : @engine_guidance.RouteLeg = {
    distance: 12.0,
    duration: 1.0,
    weight: 1.0,
    summary: "",
    steps: [sample_route_step()],
  }
  let legs = @engine_api.make_route_legs(
    [leg],
    [@json.Value::Object(geometry)],
    [@json.Value::Object(step_geometry)],
    [annotation],
  )
  append_line_string_point(geometry)
  append_line_string_point(step_geometry)
  distances.values[0] = @json.Value::Number({ value: 34.0, })
  guard legs.values[0] is @json.Value::Object(result) else {
    fail("expected route leg")
  }
  assert_json_field(
    result,
    "geometry",
    @json.Value::Object(sample_line_string()),
  )
  assert_json_field(
    result,
    "annotation",
    @json.Value::Object({
      values: {
        "distance": @json.Value::Array({
          values: [@json.Value::Number({ value: 12.0, })],
        }),
      },
    }),
  )
  guard result.values.get("steps") is Some(@json.Value::Array(steps)) &&
    steps.values[0] is @json.Value::Object(step) else {
    fail("expected route step")
  }
  assert_json_field(step, "geometry", @json.Value::Object(sample_line_string()))
}
