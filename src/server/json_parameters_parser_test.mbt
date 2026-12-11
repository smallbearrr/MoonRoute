// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/server/json_parameters_parser.cpp

///|
fn body_with(option : String) -> String {
  "{\"coordinates\": [[1,2],[3,4]], " + option + "}"
}

///|
fn[T] check_rejected(
  parse : (String, Ref[String]) -> T?,
  body : String,
) -> Unit raise {
  let error = Ref("")
  assert_true(
    parse(body, error) is None,
    msg="expected to be rejected: " + body,
  )
  assert_false(
    error.val.is_empty(),
    msg="expected an error message for: " + body,
  )
}

///|
fn[T] check_accepted(
  parse : (String, Ref[String]) -> T?,
  body : String,
  error~ : Ref[String] = Ref(""),
) -> T raise {
  guard parse(body, error) is Some(params) else {
    fail(error.val + " for: " + body)
  }
  params
}

///|
fn[T] check_url(
  rule : (BytesView, Ref[Int32], T) -> Bool raise @base.Exception,
  query : String,
  params : T,
) -> T raise {
  let input = @utf8.encode(query)
  let position = Ref(0)
  let matched = rule(input[:], position, params) catch {
    @base.Exception(message) => fail(message)
  }
  assert_true(matched)
  assert_eq(position.val, input.length())
  params
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/invalid_json_returns_error" {
  let error = Ref("")
  let result = @server.parse_json_route_parameters("{not valid json", error)
  assert_true(result is None)
  assert_false(error.val.is_empty())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/missing_coordinates_returns_error" {
  let error = Ref("")
  let result = @server.parse_json_route_parameters("{\"steps\": true}", error)
  assert_true(result is None)
  assert_false(error.val.is_empty())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/wrong_type_returns_error" {
  check_rejected(
    @server.parse_json_route_parameters,
    body_with("\"steps\": \"yes\""),
  )
  check_rejected(
    @server.parse_json_route_parameters, "{\"coordinates\": [[\"a\",\"b\"]]}",
  )
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/valid_route_json" {
  let params = check_accepted(
    @server.parse_json_route_parameters,
    (
      #|{"coordinates": [[1.1,2.2],[3.3,4.4]], "steps": true,
      #|"annotations": ["duration","distance"], "geometries": "geojson",
      #|"overview": "full", "alternatives": 2}
    ),
  )
  assert_eq(params.base.coordinates.length(), 2)
  assert_true(params.steps)
  assert_true(params.annotations)
  let expected : @engine_api.RouteAnnotationsType = Duration | Distance
  assert_true(params.annotations_type == expected)
  assert_true(params.geometries is GeoJSON)
  assert_true(params.overview is Full)
  assert_true(params.alternatives)
  assert_eq(params.number_of_alternatives, 2U)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/valid_table_json" {
  let params = check_accepted(
    @server.parse_json_table_parameters,
    (
      #|{"coordinates": [[1,2],[3,4],[5,6]], "sources": [0],
      #|"destinations": [1,2], "annotations": ["duration","distance"],
      #|"fallback_speed": 5.0, "fallback_coordinate": "snapped", "scale_factor": 2.0}
    ),
  )
  assert_eq(params.base.coordinates.length(), 3)
  assert_eq(params.sources.length(), 1)
  assert_eq(params.sources[0], 0)
  assert_eq(params.destinations.length(), 2)
  assert_eq(params.destinations[1], 2)
  assert_true(params.annotations is All)
  assert_eq(params.fallback_speed, 5.0)
  assert_true(params.fallback_coordinate_type is Snapped)
  assert_eq(params.scale_factor, 2.0)
  assert_true(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/valid_nearest_json" {
  let params = check_accepted(
    @server.parse_json_nearest_parameters, "{\"coordinates\": [[1.1,2.2],[3.3,4.4]], \"number\": 3}",
  )
  assert_eq(params.base.coordinates.length(), 2)
  assert_eq(params.number_of_results, 3U)
  assert_true(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/nearest_number_defaults_when_absent" {
  let json = check_accepted(
    @server.parse_json_nearest_parameters, "{\"coordinates\": [[1.1,2.2]]}",
  )
  let url = check_url(
    @server.nearest_root_rule,
    "1.1,2.2",
    @engine_api.NearestParameters::new(),
  )
  assert_eq(json.number_of_results, url.number_of_results)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/nearest_json_matches_url_parsing" {
  let url = check_url(
    @server.nearest_root_rule,
    "1.1,2.2;3.3,4.4?number=5",
    @engine_api.NearestParameters::new(),
  )
  let json = check_accepted(
    @server.parse_json_nearest_parameters, "{\"coordinates\": [[1.1,2.2],[3.3,4.4]], \"number\": 5}",
  )
  assert_true(json == url)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/nearest_single_coordinate_still_valid" {
  let params = check_accepted(
    @server.parse_json_nearest_parameters, "{\"coordinates\": [[1.1,2.2]], \"number\": 1}",
  )
  assert_eq(params.base.coordinates.length(), 1)
  assert_true(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/nearest_rejects_wrong_type" {
  for option in ["\"number\": \"three\"", "\"number\": -1", "\"number\": 1.5"] {
    check_rejected(@server.parse_json_nearest_parameters, body_with(option))
  }
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/nearest_rejects_malformed_bodies" {
  check_rejected(@server.parse_json_nearest_parameters, "{")
  check_rejected(@server.parse_json_nearest_parameters, "{\"coordinates\": 5}")
  check_rejected(
    @server.parse_json_nearest_parameters,
    body_with("\"bearings\": 5"),
  )
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/nearest_accepts_per_coordinate_options" {
  let params = check_accepted(
    @server.parse_json_nearest_parameters,
    body_with(
      "\"bearings\": [null,[10,20]], \"radiuses\": [null,\"unlimited\"], " +
      "\"approaches\": [null,\"curb\"], \"number\": 2",
    ),
  )
  assert_eq(params.base.bearings.length(), 2)
  assert_true(params.base.bearings[0] is None)
  guard params.base.bearings[1] is Some(bearing) else {
    fail("expected bearing")
  }
  assert_eq(bearing.bearing, 10)
  assert_eq(params.base.radiuses.length(), 2)
  assert_eq(params.base.radiuses[1], Some(@double.infinity))
  assert_eq(params.base.approaches.length(), 2)
  assert_true(params.base.approaches[1] is Some(CURB))
  assert_true(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/valid_match_json" {
  let params = check_accepted(
    @server.parse_json_match_parameters,
    (
      #|{"coordinates": [[1.1,2.2],[3.3,4.4],[5.5,6.6]],
      #|"timestamps": [1424684612,1424684616,1424684620], "gaps": "ignore",
      #|"tidy": true, "steps": true, "annotations": ["duration"]}
    ),
  )
  assert_eq(params.route.base.coordinates.length(), 3)
  assert_eq(params.timestamps.length(), 3)
  assert_eq(params.timestamps[0], 1424684612U)
  assert_eq(params.timestamps[2], 1424684620U)
  assert_true(params.gaps is Ignore)
  assert_true(params.tidy)
  assert_true(params.route.steps)
  assert_true(params.route.annotations_type is Duration)
  assert_true(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/match_json_defaults_match_url_defaults" {
  let json = check_accepted(
    @server.parse_json_match_parameters, "{\"coordinates\": [[1.1,2.2],[3.3,4.4]]}",
  )
  let url = check_url(
    @server.match_root_rule,
    "1.1,2.2;3.3,4.4",
    @engine_api.MatchParameters::new(),
  )
  assert_true(json == url)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/match_json_matches_url_parsing" {
  let url = check_url(
    @server.match_root_rule,
    "1.1,2.2;3.3,4.4?timestamps=1;2&gaps=ignore&tidy=true&overview=false",
    @engine_api.MatchParameters::new(),
  )
  let json = check_accepted(
    @server.parse_json_match_parameters,
    (
      #|{"coordinates": [[1.1,2.2],[3.3,4.4]], "timestamps": [1,2],
      #|"gaps": "ignore", "tidy": true, "overview": "false"}
    ),
  )
  assert_true(json == url)
  let different = @engine_api.MatchParameters::{ ..json, tidy: !json.tidy, }
  assert_true(different != url)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/invalid_match_values" {
  for
    option in [
      "\"gaps\": \"sometimes\"", "\"tidy\": \"yes\"", "\"timestamps\": [-1,2]", "\"timestamps\": 5",
    ] {
    check_rejected(@server.parse_json_match_parameters, body_with(option))
  }
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/match_timestamps_size_mismatch" {
  let params = check_accepted(
    @server.parse_json_match_parameters,
    body_with("\"timestamps\": [1,2,3]"),
  )
  assert_false(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/polyline_coordinates" {
  let polyline = "polyline(_ibE_seK_seK_seK)"
  let json = check_accepted(
    @server.parse_json_route_parameters,
    "{\"coordinates\": \"" + polyline + "\"}",
  )
  let url = check_url(
    @server.route_root_rule,
    polyline,
    @engine_api.RouteParameters::new(),
  )
  assert_true(json.base.coordinates == url.base.coordinates)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/json_matches_url_parsing" {
  let url = check_url(
    @server.route_root_rule,
    "1.1,2.2;3.3,4.4?steps=true&overview=false",
    @engine_api.RouteParameters::new(),
  )
  let json = check_accepted(
    @server.parse_json_route_parameters, "{\"coordinates\": [[1.1,2.2],[3.3,4.4]], \"steps\": true, \"overview\": \"false\"}",
  )
  assert_true(json == url)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/invalid_options_fail_validation" {
  let error = Ref("")
  let route = check_accepted(
    @server.parse_json_route_parameters,
    "{\"coordinates\": [[1,2]]}",
    error~,
  )
  assert_false(route.is_valid())
  let table = check_accepted(
    @server.parse_json_table_parameters,
    body_with("\"sources\": [5]"),
    error~,
  )
  assert_false(table.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/body_must_be_a_json_object" {
  check_rejected(@server.parse_json_route_parameters, "[[1,2],[3,4]]")
  check_rejected(@server.parse_json_route_parameters, "42")
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/coordinate_forms" {
  let polyline = "polyline6(_ibE_seK_seK_seK)"
  let json = check_accepted(
    @server.parse_json_route_parameters,
    "{\"coordinates\": \"" + polyline + "\"}",
  )
  let url = check_url(
    @server.route_root_rule,
    polyline,
    @engine_api.RouteParameters::new(),
  )
  assert_true(json.base.coordinates == url.base.coordinates)
  for
    body in [
      "{\"coordinates\": \"1,2;3,4\"}", "{\"coordinates\": 5}", "{\"coordinates\": [[1e18,1],[3,4]]}",
    ] {
    check_rejected(@server.parse_json_route_parameters, body)
  }
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/base_parameters_reject_wrong_types" {
  for
    option in [
      "\"bearings\": 5", "\"radiuses\": 5", "\"hints\": 5", "\"approaches\": 5",
      "\"exclude\": \"toll\"", "\"generate_hints\": \"yes\"", "\"skip_waypoints\": \"yes\"",
      "\"snapping\": 5", "\"format\": 5", "\"waypoints\": 5", "\"bearings\": [[10]]",
      "\"radiuses\": [\"far\"]", "\"hints\": [5]", "\"approaches\": [5]", "\"exclude\": [5]",
      "\"waypoints\": [-1]",
    ] {
    check_rejected(@server.parse_json_route_parameters, body_with(option))
  }
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/base_parameters_reject_unknown_enum_values" {
  for
    option in [
      "\"approaches\": [\"sideways\"]", "\"snapping\": \"sometimes\"", "\"format\": \"xml\"",
    ] {
    check_rejected(@server.parse_json_route_parameters, body_with(option))
  }
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/base_parameters_accept_per_coordinate_nulls" {
  let params = check_accepted(
    @server.parse_json_route_parameters,
    body_with(
      "\"bearings\": [null,[10,20]], \"radiuses\": [null,\"unlimited\"], " +
      "\"hints\": [null,\"\"], \"approaches\": [null,\"curb\"], \"exclude\": [\"toll\"], " +
      "\"generate_hints\": false, \"skip_waypoints\": true, \"snapping\": \"default\", \"format\": \"json\"",
    ),
  )
  let base = params.base
  assert_eq(base.bearings.length(), 2)
  assert_true(base.bearings[0] is None)
  guard base.bearings[1] is Some(bearing) else { fail("expected bearing") }
  assert_eq(bearing.bearing, 10)
  assert_eq(bearing.range, 20)
  assert_eq(base.radiuses.length(), 2)
  assert_true(base.radiuses[0] is None)
  assert_eq(base.radiuses[1], Some(@double.infinity))
  assert_eq(base.hints.length(), 2)
  assert_eq(base.approaches.length(), 2)
  assert_true(base.approaches[0] is None)
  assert_true(base.approaches[1] is Some(CURB))
  assert_eq(base.exclude.length(), 1)
  assert_eq(base.exclude[0], "toll")
  assert_false(base.generate_hints)
  assert_true(base.skip_waypoints)
  assert_true(base.snapping is Default)
  assert_true(base.format is Some(JSON))
  assert_true(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/route_options_reject_wrong_types_and_values" {
  for
    option in [
      "\"alternatives\": \"many\"", "\"continue_straight\": \"maybe\"", "\"geometries\": 5",
      "\"geometries\": \"wkt\"", "\"overview\": 5", "\"overview\": \"some\"", "\"annotations\": 5",
      "\"annotations\": [5]", "\"annotations\": [\"altitude\"]",
    ] {
    check_rejected(@server.parse_json_route_parameters, body_with(option))
  }
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/route_options_remaining_values" {
  let params = check_accepted(
    @server.parse_json_route_parameters,
    body_with(
      "\"continue_straight\": \"default\", \"overview\": \"by_legs\", " +
      "\"geometries\": \"polyline6\", \"annotations\": false, \"waypoints\": [0,1]",
    ),
  )
  assert_true(params.continue_straight is None)
  assert_true(params.overview is ByLegs)
  assert_true(params.geometries is Polyline6)
  assert_false(params.annotations)
  assert_true(params.annotations_type is None)
  assert_eq(params.waypoints.length(), 2)
  assert_eq(params.waypoints[0], 0)
  assert_eq(params.waypoints[1], 1)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/match_rejects_malformed_bodies" {
  check_rejected(@server.parse_json_match_parameters, "{")
  check_rejected(@server.parse_json_match_parameters, "{\"coordinates\": 5}")
  check_rejected(@server.parse_json_match_parameters, body_with("\"gaps\": 5"))
  let params = check_accepted(
    @server.parse_json_match_parameters,
    body_with("\"gaps\": \"split\""),
  )
  assert_true(params.gaps is Split)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/table_rejects_malformed_bodies" {
  check_rejected(@server.parse_json_table_parameters, "{")
  check_rejected(@server.parse_json_table_parameters, "{\"coordinates\": 5}")
  for
    option in [
      "\"sources\": 5", "\"destinations\": 5", "\"annotations\": 5", "\"annotations\": [5]",
      "\"annotations\": [\"speed\"]", "\"fallback_speed\": \"fast\"", "\"fallback_coordinate\": 5",
      "\"fallback_coordinate\": \"elsewhere\"", "\"scale_factor\": \"big\"",
    ] {
    check_rejected(@server.parse_json_table_parameters, body_with(option))
  }
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/table_boolean_annotations_and_fallback_coordinate" {
  let all = check_accepted(
    @server.parse_json_table_parameters,
    body_with("\"annotations\": true, \"fallback_coordinate\": \"input\""),
  )
  assert_true(all.annotations is All)
  assert_true(all.fallback_coordinate_type is Input)
  let none = check_accepted(
    @server.parse_json_table_parameters,
    body_with("\"annotations\": false"),
  )
  assert_true(none.annotations is None)
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/deeply_nested_json_does_not_overflow_the_stack" {
  for depth in [1000, 100000, 1000000] {
    check_rejected(
      @server.parse_json_route_parameters,
      "{\"coordinates\": " + "["[:].repeat(depth).to_owned() + "}",
    )
  }
  check_rejected(
    @server.parse_json_route_parameters,
    "{\"coordinates\": " +
    "["[:].repeat(100000).to_owned() +
    "]"[:].repeat(100000).to_owned() +
    "}",
  )
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/out_of_range_bearings_are_rejected_not_truncated" {
  for
    option in [
      "\"bearings\": [[65536,65536],[0,180]]", "\"bearings\": [[65890,65546],[0,180]]",
      "\"bearings\": [[-40000,0],[0,180]]",
    ] {
    check_rejected(@server.parse_json_route_parameters, body_with(option))
  }
  let params = check_accepted(
    @server.parse_json_route_parameters,
    body_with("\"bearings\": [[400,0],[0,180]]"),
  )
  assert_false(params.is_valid())
}

///|
test "unit_tests/server/json_parameters_parser.cpp::api_json_parameters_parser/requests_with_hints_compare_equal" {
  let hint = "A"[:]
    .repeat(@engine_datafacade.ENCODED_SEGMENT_HINT_SIZE)
    .to_owned()
  let query = "1,2;3,4?hints=" + hint + ";" + hint
  let lhs = check_url(
    @server.route_root_rule,
    query,
    @engine_api.RouteParameters::new(),
  )
  let rhs = check_url(
    @server.route_root_rule,
    query,
    @engine_api.RouteParameters::new(),
  )
  assert_eq(lhs.base.hints.length(), 2)
  assert_true(lhs == rhs)
}

///|
test "request parsing preserves field priority and exact tokens" {
  let error = Ref("previous error")
  let params = check_accepted(
    @server.parse_json_nearest_parameters,
    (
      #|{"coordinates": [], "\u006eumber": 4294967295, "number": 2}
    ),
    error~,
  )
  assert_eq(error.val, "previous error")
  assert_eq(params.number_of_results, 4294967295U)
  for
    (body, message) in [
      ("", "invalid JSON: The document is empty."),
      ("{not valid json", "invalid JSON: Missing a name for object member."),
      (
        "{\"coordinates\" []}", "invalid JSON: Missing a colon after a name of object member.",
      ),
      (
        "{\"coordinates\": []} false", "invalid JSON: The document root must not be followed by other values.",
      ),
      (body_with("\"number\": 1.0"), "number must be a non-negative integer"),
      (
        body_with("\"number\": 4294967296"),
        "number must be a non-negative integer",
      ),
      (
        body_with("\"format\": \"jsonx\", \"number\": false"),
        "invalid format value",
      ),
    ] {
    assert_true(@server.parse_json_nearest_parameters(body, error) is None)
    assert_eq(error.val, message)
  }
}

///|
test "JSON indices above Int32 are rejected by parameter validation" {
  let route = check_accepted(
    @server.parse_json_route_parameters,
    body_with("\"waypoints\": [0,2147483648]"),
  )
  assert_eq(route.waypoints, [0, 2147483647])
  assert_false(route.is_valid())

  for field in ["sources", "destinations"] {
    let table = check_accepted(
      @server.parse_json_table_parameters,
      body_with("\"\{field}\": [18446744073709551615]"),
    )
    let indices = if field == "sources" {
      table.sources
    } else {
      table.destinations
    }
    assert_eq(indices, [2147483647])
    assert_false(table.is_valid())
  }
}

///|
test "JSON indices above UInt64 are rejected by the parser" {
  let error = Ref("")
  let body = body_with("\"waypoints\": [18446744073709551616]")
  assert_true(@server.parse_json_route_parameters(body, error) is None)
  assert_eq(error.val, "waypoints entries must be non-negative integers")
}

///|
test "match and trip root rules compose the shared and service options" {
  let matched = check_url(
    @server.match_root_rule,
    "1,2;3,4.json?timestamps=9&timestamps=1;2&gaps=split&tidy=false&steps=true",
    @engine_api.MatchParameters::new(),
  )
  assert_eq(matched.timestamps, [1U, 2U])
  assert_true(matched.gaps is Split)
  assert_false(matched.tidy)
  assert_true(matched.route.steps)
  let trip = check_url(
    @server.trip_root_rule,
    "1,2;3,4.0.flatbuffers?roundtrip=false&source=first&destination=last&steps=true",
    @engine_api.TripParameters::new(),
  )
  assert_false(trip.roundtrip)
  assert_true(trip.source is First)
  assert_true(trip.destination is Last)
  assert_true(trip.route.steps)
  assert_true(trip.route.base.format is Some(FLATBUFFERS))
}
