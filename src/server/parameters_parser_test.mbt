// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/server/parameters_parser.cpp

///|
fn[T : @server.Parameter] require_url(query : String) -> T raise {
  let parsed : T? = @server.parse_parameters(query)
  guard parsed is Some(parameters) else { fail("expected to parse: " + query) }
  parameters
}

///|
fn[T] assert_invalid_urls(
  parse : (BytesView, Ref[Int32]) -> T?,
  cases : ArrayView[(String, Int32)],
) -> Unit raise {
  for (query, expected_position) in cases {
    let position = Ref(0)
    assert_true(parse(@utf8.encode(query)[:], position) is None, msg=query)
    assert_eq(position.val, expected_position, msg=query)
  }
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/invalid_route_urls" {
  let parse : (BytesView, Ref[Int32]) -> @engine_api.RouteParameters? = @server.parse_parameters_at
  assert_invalid_urls(parse, [
    ("a;3,4", 0),
    ("120;3,4", 3),
    ("90000000,2;3,4", 0),
    ("1,2;3,4?overview=false&bla=foo", 22),
    ("1,2;3,4?overview=false&bearings=foo", 32),
    ("1,2;3,4?overview=false&continue_straight=foo", 41),
    ("1,2;3,4?overview=false&radiuses=foo", 32),
    ("1,2;3,4?overview=false&approaches=foo", 34),
    ("1,2;3,4?overview=false&hints=foo", 29),
    ("1,2;3,4?overview=false&hints=;;; ;", 32),
    ("1,2;3,4?generate_hints=notboolean", 23),
    ("1,2;3,4?overview=false&geometries=foo", 34),
    ("1,2;3,4?overview=false&overview=foo", 32),
    ("1,2;3,4?overview=false&alternatives=foo", 36),
    ("1,2;3,4?overview=false&alternatives=-1", 36),
    ("", 0),
    ("1,2;3.4.unsupported", 7),
    ("1,2;3,4.json?nooptions", 13),
    ("1,2;3,4..json?nooptions", 14),
    ("1,2;3,4.0.json?nooptions", 15),
    ("1,2;3,4\u0000.json", 7),
    ("1,2;3,\u0000", 6),
    ("1,2;3,4?annotations=distances", 28),
    ("1,2;3,4?annotations=", 20),
    ("1,2;3,4?annotations=true,false", 24),
    ("1,2;3,4?annotations=&overview=simplified", 20),
  ])
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/invalid_table_urls" {
  let parse : (BytesView, Ref[Int32]) -> @engine_api.TableParameters? = @server.parse_parameters_at
  assert_invalid_urls(parse, [
    ("1,2;3,4?sources=1&bla=foo", 17),
    ("1,2;3,4?destinations=1&bla=foo", 22),
    ("1,2;3,4?sources=1&destinations=1&bla=foo", 32),
    ("1,2;3,4?sources=foo", 16),
    ("1,2;3,4?destinations=foo", 21),
    ("1,2;3,4?sources=all&destinations=all&annotations=bla", 49),
    ("1,2;3,4?fallback_coordinate=asdf", 28),
    ("1,2;3,4?fallback_coordinate=10", 28),
    ("1,2;3,4?annotations=durations&scale_factor=-1", 28),
    ("1,2;3,4?annotations=durations&scale_factor=0", 28),
    ("1,2;3,4?annotations=durations&fallback_speed=0", 28),
    ("1,2;3,4?annotations=durations&fallback_speed=-1", 28),
    ("1,2;3,4?annotations=durations&fallback_speed=0", 28),
    ("1,2;3,4?annotations=durations&fallback_speed=-1", 28),
  ])
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/valid_route_segment_hint" {
  let reference = @engine_datafacade.SegmentHint::new(data_checksum=0x1337U)
  let decoded = @engine_datafacade.SegmentHint::from_base64(
    reference.to_base64(),
  )
  assert_eq(decoded.data_checksum, reference.data_checksum)
}

///|
fn url_coordinate(lon : Double, lat : Double) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(lon),
    @geo.FloatLatitude(lat),
  )
}

///|
fn assert_base_ranges(
  actual : @engine_api.BaseParameters,
  expected : @engine_api.BaseParameters,
) -> Unit raise {
  assert_eq(actual.bearings, expected.bearings)
  assert_eq(actual.radiuses, expected.radiuses)
  assert_eq(actual.approaches, expected.approaches)
  assert_eq(actual.coordinates, expected.coordinates)
}

///|
fn assert_route_url(
  query : String,
  expected : @engine_api.RouteParameters,
) -> @engine_api.RouteParameters raise {
  let actual : @engine_api.RouteParameters = require_url(query)
  assert_eq(actual.steps, expected.steps, msg=query)
  assert_eq(actual.alternatives, expected.alternatives, msg=query)
  assert_true(actual.geometries == expected.geometries, msg=query)
  assert_eq(actual.annotations, expected.annotations, msg=query)
  assert_true(actual.overview == expected.overview, msg=query)
  assert_eq(actual.continue_straight, expected.continue_straight, msg=query)
  assert_base_ranges(actual.base, expected.base)
  assert_eq(actual.base.hints, expected.base.hints, msg=query)
  actual
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/valid_route_urls" {
  let coords_1 = [url_coordinate(1, 2), url_coordinate(3, 4)]
  let coords_2 = [
    url_coordinate(0, 1),
    url_coordinate(2, 3),
    url_coordinate(4, 5),
  ]
  let coords_3 = [
    url_coordinate(1, 2),
    url_coordinate(3, 4),
    url_coordinate(5, 6),
    url_coordinate(7, 8),
  ]
  let base = @engine_api.BaseParameters::new(coordinates=coords_1)
  let defaults = @engine_api.RouteParameters::new(base~)
  ignore(assert_route_url("1,2;3,4", defaults))

  let result_2 = assert_route_url(
    "1,2;3,4?steps=true&alternatives=true&geometries=polyline&overview=simplified&annotations=true",
    @engine_api.RouteParameters::new(
      base~,
      steps=true,
      alternatives=true,
      annotations=true,
    ),
  )
  assert_eq(result_2.number_of_alternatives, 1U)
  assert_true(result_2.annotations_type is All)

  let result_3 = assert_route_url(
    "1,2;3,4?steps=false&alternatives=false&geometries=geojson&overview=false&continue_straight=true",
    @engine_api.RouteParameters::new(
      base~,
      geometries=GeoJSON,
      overview=False,
      continue_straight=true,
    ),
  )
  assert_eq(result_3.number_of_alternatives, 0U)

  let segment = @engine_datafacade.SegmentHint::new(data_checksum=0x1337U)
  let hint = @engine_datafacade.Hint::new(segment_hints=[segment])
  let encoded = hint.to_base64()
  ignore(
    assert_route_url(
      "1,2;3,4?steps=false&hints=" + encoded + ";" + encoded,
      @engine_api.RouteParameters::new(base={
        ..base,
        hints: [Some(hint), Some(hint)],
      }),
    ),
  )
  ignore(
    assert_route_url(
      "1,2;3,4?steps=false&bearings=;200,10;100,5",
      @engine_api.RouteParameters::new(base={
        ..base,
        bearings: [
          None,
          Some({ bearing: 200, range: 10, }),
          Some({ bearing: 100, range: 5, }),
        ],
      }),
    ),
  )
  ignore(
    assert_route_url(
      "polyline(_ibE?_seK_seK_seK_seK)",
      @engine_api.RouteParameters::new(base={ ..base, coordinates: coords_2, }),
    ),
  )
  ignore(
    assert_route_url(
      "1,2;3,4?radiuses=;unlimited",
      @engine_api.RouteParameters::new(base={
        ..base,
        radiuses: [None, Some(@double.infinity)],
      }),
    ),
  )

  let result_8 : @engine_api.RouteParameters = require_url("1,2;3,4?radiuses=;")
  assert_eq(result_8.base.radiuses, [None, None])
  let result_9 : @engine_api.RouteParameters = require_url("1,2?radiuses=")
  assert_eq(result_9.base.radiuses, [None])

  ignore(
    assert_route_url(
      "1,2;3,4;5,6;7,8?steps=false&hints=" + encoded + ";;" + encoded + ";",
      @engine_api.RouteParameters::new(base={
        ..base,
        coordinates: coords_3,
        hints: [Some(hint), None, Some(hint), None],
      }),
    ),
  )

  for
    (query, generate_hints) in [
      ("1,2;3,4?generate_hints=false", false),
      ("1,2;3,4?generate_hints=true", true),
      ("1,2;3,4", true),
    ] {
    let parsed : @engine_api.RouteParameters = require_url(query)
    assert_eq(parsed.base.generate_hints, generate_hints, msg=query)
  }

  let result_14 : @engine_api.RouteParameters = require_url(
    "1,2;3,4?geometries=polyline",
  )
  assert_true(result_14.geometries is Polyline)
  assert_true(result_14.annotations_type is None)
  assert_false(result_14.annotations)

  let result_15 : @engine_api.RouteParameters = require_url(
    "1,2;3,4?geometries=polyline&overview=simplified&annotations=duration",
  )
  assert_true(result_15.geometries is Polyline)
  assert_true(result_15.annotations_type is Duration)
  assert_true(result_15.annotations)

  let result_speed : @engine_api.RouteParameters = require_url(
    "1,2;3,4?geometries=polyline&overview=simplified&annotations=duration,distance,speed",
  )
  assert_true(result_speed.geometries is Polyline)
  assert_true(result_speed.overview is Simplified)
  let duration = @engine_api.RouteAnnotationsType::Duration
  let distance = @engine_api.RouteAnnotationsType::Distance
  let speed = @engine_api.RouteAnnotationsType::Speed
  assert_true(result_speed.annotations_type == (duration | distance | speed))
  assert_true(result_speed.annotations)

  let result_16 : @engine_api.RouteParameters = require_url(
    "1,2;3,4?geometries=polyline&overview=simplified&annotations=duration,weight,nodes",
  )
  let weight = @engine_api.RouteAnnotationsType::Weight
  let nodes = @engine_api.RouteAnnotationsType::Nodes
  assert_true(result_16.geometries is Polyline)
  assert_true(result_16.annotations_type.intersects(weight | duration | nodes))
  assert_true(result_16.annotations)

  let result_17 : @engine_api.RouteParameters = require_url(
    "1,2;3,4?overview=simplified&annotations=duration,weight,nodes,datasources,distance",
  )
  assert_true(result_17.geometries is Polyline)
  assert_true(result_2.annotations_type is All)
  assert_true(result_17.annotations)

  ignore(
    assert_route_url(
      "1,2;3,4;5,6;7,8?steps=false&approaches=;curb;unrestricted;opposite",
      @engine_api.RouteParameters::new(base={
        ..base,
        coordinates: coords_3,
        approaches: [None, Some(CURB), Some(UNRESTRICTED), Some(OPPOSITE)],
      }),
    ),
  )

  let result_19 = assert_route_url(
    "1,2;3,4?alternatives=3",
    @engine_api.RouteParameters::new(base~, alternatives=true),
  )
  assert_eq(result_19.number_of_alternatives, 3U)
  let result_20 = assert_route_url("1,2;3,4?alternatives=0", defaults)
  assert_eq(result_20.number_of_alternatives, 0U)

  let result_21 = assert_route_url(
    "1,2;3,4?exclude=ferry,motorway",
    @engine_api.RouteParameters::new(base={
      ..base,
      exclude: ["ferry", "motorway"],
    }),
  )
  assert_eq(result_21.number_of_alternatives, 0U)
  assert_eq(result_21.base.exclude, ["ferry", "motorway"])
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/valid_table_urls" {
  let base = @engine_api.BaseParameters::new(coordinates=[
    url_coordinate(1, 2),
    url_coordinate(3, 4),
  ])
  for
    (query, sources, destinations) in [
      ("1,2;3,4", [], []),
      ("1,2;3,4?sources=1;2;3&destinations=4;5", [1, 2, 3], [4, 5]),
      ("1,2;3,4?sources=all&destinations=all", [], []),
      (
        "1,2;3,4?sources=all&destinations=all&annotations=duration&fallback_speed=1&fallback_coordinate=snapped&scale_factor=2",
        [],
        [],
      ),
    ] {
    let parsed : @engine_api.TableParameters = require_url(query)
    assert_eq(parsed.sources, sources, msg=query)
    assert_eq(parsed.destinations, destinations, msg=query)
    assert_base_ranges(parsed.base, base)
  }

  let cases : Array[(String, @engine_api.TableAnnotationsType)] = [
    ("1,2;3,4?sources=all&destinations=all&annotations=duration", All),
    ("1,2;3,4?sources=all&destinations=all&annotations=duration", Duration),
    ("1,2;3,4?sources=all&destinations=all&annotations=distance", Distance),
    ("1,2;3,4?annotations=distance", Distance),
    ("1,2;3,4?annotations=distance&fallback_speed=2.5", Distance),
    (
      "1,2;3,4?annotations=distance&fallback_speed=2.5&fallback_coordinate=input",
      Distance,
    ),
    (
      "1,2;3,4?annotations=distance&fallback_speed=20&fallback_coordinate=snapped",
      Distance,
    ),
  ]
  for (query, annotations) in cases {
    let parsed : @engine_api.TableParameters = require_url(query)
    assert_true(parsed.annotations.intersects(annotations), msg=query)
    assert_eq(parsed.sources, [], msg=query)
    assert_eq(parsed.destinations, [], msg=query)
  }
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/valid_match_urls" {
  let coords_1 = [url_coordinate(1, 2), url_coordinate(3, 4)]
  let coords_2 = [
    url_coordinate(1, 2),
    url_coordinate(3, 4),
    url_coordinate(5, 6),
  ]
  let cases : Array[
    (String, Array[@geo.Coordinate], Array[UInt32], Array[Int32]),
  ] = [
    ("1,2;3,4", coords_1, [], []),
    ("1,2;3,4?timestamps=5;6", coords_1, [5U, 6U], []),
    ("1,2;3,4;5,6?waypoints=0;2", coords_2, [], [0, 2]),
  ]
  for (query, coordinates, timestamps, waypoints) in cases {
    let parsed : @engine_api.MatchParameters = require_url(query)
    assert_eq(parsed.timestamps, timestamps, msg=query)
    assert_eq(parsed.route.waypoints, waypoints, msg=query)
    assert_base_ranges(
      parsed.route.base,
      @engine_api.BaseParameters::new(coordinates~),
    )
  }
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/invalid_match_urls" {
  let coordinates = [url_coordinate(1, 2), url_coordinate(3, 4)]
  let parsed : @engine_api.MatchParameters = require_url(
    "1,2;3,4?radiuses=unlimited;60",
  )
  assert_eq(parsed.timestamps, [])
  assert_eq(parsed.route.base.bearings, [])
  assert_true(parsed.route.base.radiuses != [])
  assert_eq(parsed.route.base.approaches, [])
  assert_eq(parsed.route.base.coordinates, coordinates)

  let parse : (BytesView, Ref[Int32]) -> @engine_api.MatchParameters? = @server.parse_parameters_at
  assert_invalid_urls(parse, [
    ("1,2;3,4?waypoints=0,4", 19),
    ("1,2;3,4?waypoints=x;4", 18),
    ("1,2;3,4?waypoints=0;3.5", 21),
  ])
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/valid_nearest_urls" {
  let coords_1 = [url_coordinate(1, 2)]
  let coords_2 = [
    url_coordinate(1, 2),
    url_coordinate(3, 4),
    url_coordinate(5, 6),
  ]
  let cases : Array[(String, Array[@geo.Coordinate], UInt32)] = [
    ("1,2", coords_1, 1U),
    ("1,2?number=42", coords_1, 42U),
    ("1,2;3,4;5,6", coords_2, 1U),
    ("1,2;3,4;5,6?number=5", coords_2, 5U),
  ]
  for (query, coordinates, number) in cases {
    let parsed : @engine_api.NearestParameters = require_url(query)
    assert_eq(parsed.number_of_results, number, msg=query)
    assert_base_ranges(
      parsed.base,
      @engine_api.BaseParameters::new(coordinates~),
    )
  }
  let parsed : @engine_api.NearestParameters = require_url(
    "1,2;3,4;5,6?bearings=;200,10;100,5&radiuses=;60;unlimited&approaches=;curb;unrestricted",
  )
  assert_base_ranges(
    parsed.base,
    @engine_api.BaseParameters::new(
      coordinates=coords_2,
      bearings=[
        None,
        Some({ bearing: 200, range: 10, }),
        Some({ bearing: 100, range: 5, }),
      ],
      radiuses=[None, Some(60.0), Some(@double.infinity)],
      approaches=[None, Some(CURB), Some(UNRESTRICTED)],
    ),
  )
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/invalid_nearest_urls" {
  let parse : (BytesView, Ref[Int32]) -> @engine_api.NearestParameters? = @server.parse_parameters_at
  assert_invalid_urls(parse, [
    ("1,2?number=foo", 11),
    ("1,2?number=-1", 11),
    ("1,2;3,4?bearings=foo", 17),
    ("1,2;3,4?radiuses=foo", 17),
    ("1,2;3,4?approaches=foo", 19),
  ])
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/invalid_tile_urls" {
  let parsed : @engine_api.TileParameters = require_url("tile(1,2,3).mvt")
  assert_false(parsed.is_valid())
  assert_eq(parsed.x, 1U)
  assert_eq(parsed.y, 2U)
  assert_eq(parsed.z, 3U)
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/valid_tile_urls" {
  let parsed : @engine_api.TileParameters = require_url("tile(1,2,12).mvt")
  assert_true(parsed.is_valid())
  assert_eq(parsed.x, 1U)
  assert_eq(parsed.y, 2U)
  assert_eq(parsed.z, 12U)
}

///|
test "unit_tests/server/parameters_parser.cpp::api_parameters_parser/valid_trip_urls" {
  let coordinates = [url_coordinate(1, 2), url_coordinate(3, 4)]
  let defaults : @engine_api.TripParameters = require_url("1,2;3,4")
  assert_eq(defaults.route.base.radiuses, [])
  assert_eq(defaults.route.base.coordinates, coordinates)

  let endpoints : @engine_api.TripParameters = require_url(
    "1,2;3,4?source=first&destination=last",
  )
  assert_eq(endpoints.route.base.radiuses, [])
  assert_eq(endpoints.route.base.coordinates, coordinates)

  for
    query in [
      "1,2;3,4?source=first&destination=last&roundtrip=true", "1,2;3,4?source=first&destination=last&roundtrip=false",
      "1,2;3,4?source=first&roundtrip=true", "1,2;3,4?source=first&roundtrip=false",
      "1,2;3,4?destination=last&roundtrip=true", "1,2;3,4?destination=last&roundtrip=false",
      "1,2;3,4?roundtrip=true", "1,2;3,4?roundtrip=false",
    ] {
    let parsed : @engine_api.TripParameters = require_url(query)
    assert_true(parsed.is_valid(), msg=query)
  }

  let parse : (BytesView, Ref[Int32]) -> @engine_api.TripParameters? = @server.parse_parameters_at
  assert_invalid_urls(parse, [
    ("1,2;3,4?source=blubb&destination=random", 15),
    ("1,2;3,4?source=first&destination=nah", 33),
  ])
}

///|
test "tile syntax reports the byte position of a failed expectation" {
  let parse : (BytesView, Ref[Int32]) -> @engine_api.TileParameters? = @server.parse_parameters_at
  assert_invalid_urls(parse, [
    ("til(1,2,12).mvt", 0),
    ("tile(+1,2,12).mvt", 5),
    ("tile(4294967296,2,12).mvt", 5),
    ("tile(1;2,12).mvt", 6),
    ("tile(1,2,12).json", 11),
    ("tile(1,2,12).mvt?", 16),
  ])
}

///|
test "parameter parsing starts at the cursor and ends at the view boundary" {
  let input = b"prefix:1,2;3,4suffix"
  let position = Ref(7)
  let parsed : @engine_api.RouteParameters? = @server.parse_parameters_at(
    input[:14],
    position,
  )
  assert_true(parsed is Some(_))
  assert_eq(position.val, 14)

  position.val = 7
  let parsed : @engine_api.RouteParameters? = @server.parse_parameters_at(
    input[:],
    position,
  )
  assert_true(parsed is None)
  assert_eq(position.val, 14)
}

///|
test "URL indices in the native unsigned range reach coordinate validation" {
  let route : @engine_api.RouteParameters = require_url(
    "1,2;3,4?waypoints=0;2147483648",
  )
  assert_false(route.is_valid())

  let table : @engine_api.TableParameters = require_url(
    "1,2;3,4?sources=18446744073709551615&destinations=18446744073709551615",
  )
  assert_false(table.is_valid())

  let parse : (BytesView, Ref[Int32]) -> @engine_api.TableParameters? = @server.parse_parameters_at
  assert_invalid_urls(parse, [("1,2;3,4?sources=18446744073709551616", 16)])
}
