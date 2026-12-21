// MoonRoute infrastructure, no OSRM source.

///|
fn endpoint(lon : Int32, lat : Int32) -> @engine_types.PhantomNode {
  let point = @engine_types.PhantomNode::new()
  point.location = @geo.Coordinate::new(
    @geo.FixedLongitude(lon),
    @geo.FixedLatitude(lat),
  )
  point.input_location = point.location
  point.forward_segment_id = @base.SegmentID::new(0, true)
  point.reverse_segment_id = @base.SegmentID::new(0, true)
  point.forward_weight = @base.to_alias(0)
  point.forward_duration = @base.to_alias(0)
  point.fwd_segment_position = 0
  point
}

///|
fn at_node(node : @base.NodeID) -> @engine_types.PathData {
  @engine_types.PathData::new(
    0,
    node,
    @base.to_alias(0),
    @base.to_alias(0),
    @base.to_alias(0),
    @base.to_alias(0),
    0,
    None,
  )
}

///|
fn geometry_route() -> @engine_types.InternalRouteResult {
  let start = endpoint(-1005, -205)
  let via = endpoint(1000, 2000)
  via.forward_duration = @base.to_alias(40)
  via.forward_weight = @base.to_alias(50)
  via.reverse_duration = @base.to_alias(20)
  via.reverse_weight = @base.to_alias(30)
  let end = endpoint(0, 0)
  end.reverse_duration = @base.to_alias(80)
  end.reverse_weight = @base.to_alias(100)
  let turn = @engine_types.PathData::new(
    0,
    2,
    @base.to_alias(50),
    @base.to_alias(5),
    @base.to_alias(100),
    @base.to_alias(10),
    0,
    Some(0),
  )
  // Keep a repeated coordinate with a new node, then a turn at that same node.
  let shifted = at_node(2)
  shifted.coordinate = @geo.Coordinate::new(
    @geo.FixedLongitude(505),
    @geo.FixedLatitude(-35),
  )
  {
    unpacked_path_segments: [
      [at_node(1), at_node(1), at_node(2), turn, shifted],
      [],
    ],
    leg_endpoints: [
      { source_phantom: start, target_phantom: via, },
      { source_phantom: via, target_phantom: end, },
    ],
    source_traversed_in_reverse: [false, true],
    target_traversed_in_reverse: [false, true],
    shortest_path_weight: @base.to_alias(170),
  }
}

///|
fn route_objects(value : @json.Value) -> Array[@json.Object] raise {
  guard value is @json.Value::Array(array) else { fail("expected array") }
  array.values.map(item => {
    guard item is @json.Value::Object(obj) else { fail("expected object") }
    obj
  })
}

///|
fn check_geometry_fields(
  table : @flatbuffers.Table,
  slot : Int32,
  geometry : @json.Value?,
  format : GeometriesType,
  arrival~ : Bool = false,
) -> Unit raise {
  let line = table.get_string(slot)
  let positions = table.vector_struct_bytes(slot + 1, 8)
  match geometry {
    None => {
      assert_true(line is None)
      assert_true(table.get_struct_bytes(slot + 1, 0) is None)
    }
    Some(@json.Value::String(encoded)) => {
      assert_true(format != GeoJSON)
      assert_eq(line, Some(encoded.value))
      assert_true(table.get_struct_bytes(slot + 1, 0) is None)
    }
    Some(@json.Value::Object(obj)) => {
      assert_true(format == GeoJSON)
      assert_true(line is None)
      guard obj.values["coordinates"] is @json.Value::Array(coords) else {
        fail("expected coordinates")
      }
      // Only the JSON LineString duplicates a one-point arrival.
      if arrival {
        assert_eq(coords.values.length(), 2)
        assert_eq(positions.length(), 1)
      } else {
        assert_eq(positions.length(), coords.values.length())
      }
      for i, position in positions {
        guard coords.values[i]
          is @json.Value::Array({ values: [Number(lon), Number(lat)], }) else {
          fail("expected coordinate pair")
        }
        assert_eq(
          Float::reinterpret_from_uint(position.unsafe_read_uint32_le(0)),
          Float::from_double(lon.value),
        )
        assert_eq(
          Float::reinterpret_from_uint(position.unsafe_read_uint32_le(4)),
          Float::from_double(lat.value),
        )
      }
    }
    _ => fail("unexpected geometry")
  }
}

///|
test "route, leg and step geometry use the requested precision and scope" {
  let json_cases = @buffer.Buffer()
  let fb_cases = @buffer.Buffer()
  let facade = RouteFacade::new()
  let raw = geometry_route()
  let routes = @engine_types.InternalManyRoutesResult::from_route(raw)
  let overviews : Array[OverviewType] = [False, ByLegs, Full, Simplified]
  let formats : Array[GeometriesType] = [Polyline, Polyline6, GeoJSON]
  let masks : Array[RouteAnnotationsType] = [None, Nodes | Duration, All]
  for overview in overviews {
    for geometries in formats {
      for steps in [false, true] {
        for annotations_type in masks {
          let params = RouteParameters::new(
            overview~,
            geometries~,
            steps~,
            annotations_type~,
          )
          params.base.skip_waypoints = true
          let api = RouteAPI::new(facade, params)
          let response : @json.Object = { values: Map([]), }
          facade.coordinate_reads = 0
          api.make_response_json(routes, [], response)
          let json_coordinate_reads = facade.coordinate_reads
          assert_true(json_coordinate_reads > 0)
          let json = route_objects(response.values["routes"])[0]
          let builder = @flatbuffers.Builder::new()
          facade.coordinate_reads = 0
          api.make_response_flatbuffers(routes, [], builder)
          let rendered = @buffer.Buffer()
          @json.render_bytes(rendered, response)
          for
            (cases, bytes) in [
              (json_cases, rendered.to_bytes()),
              (fb_cases, builder.finished_bytes()),
            ] {
            cases.write_int_le(bytes.length())
            cases.write_bytesview(bytes[:])
          }
          assert_eq(facade.coordinate_reads, json_coordinate_reads)
          let root = @flatbuffers.root_table(builder.finished_bytes()[:])
          let route = root.vector_tables(4)[0]
          assert_eq(
            json.values.contains("geometry"),
            overview == Full || overview == Simplified,
          )
          check_geometry_fields(
            route,
            5,
            json.values.get("geometry"),
            geometries,
          )
          let json_legs = route_objects(json.values["legs"])
          assert_eq(json_legs.length(), 2)
          let legs = route.vector_tables(7)
          assert_eq(legs.length(), 2)
          assert_eq(legs[0].get_f64(1, 0.0), 14.0)
          assert_eq(legs[1].get_f64(1, 0.0), 6.0)
          assert_eq(legs[1].get_f64(2, 0.0), 7.0)
          for i, leg in legs {
            let fields = json_legs[i].values
            assert_eq(fields.contains("geometry"), overview == ByLegs)
            check_geometry_fields(leg, 6, fields.get("geometry"), geometries)
            assert_eq(fields.contains("annotation"), params.annotations)
            assert_eq(leg.get_table(4) is Some(_), params.annotations)
            let fb_steps = leg.vector_tables(5)
            let json_steps = route_objects(fields["steps"])
            assert_eq(!json_steps.is_empty(), steps)
            assert_eq(fb_steps.length(), json_steps.length())
            for j, step in fb_steps {
              check_geometry_fields(
                step,
                2,
                Some(json_steps[j].values["geometry"]),
                geometries,
                arrival=j + 1 == fb_steps.length(),
              )
            }
          }
        }
      }
    }
  }
  assert_response_snapshot(json_cases.to_bytes()[:], frozen_json_snapshot())
  assert_response_snapshot(fb_cases.to_bytes()[:], frozen_fb_snapshot())
}

///|
fn assert_response_snapshot(
  actual : BytesView,
  expected_base64 : String,
) -> Unit raise {
  let expected = @zlib.decompress(@base64.decode(expected_base64)[:])
  assert_eq(actual, expected)
}

///|
fn frozen_json_snapshot() -> String {
  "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" +
  "QmsB0UK0iooWPa4Rt7sDAFRtQQ=="
}

///|
fn frozen_fb_snapshot() -> String {
  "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"
}

///|
fn synthetic_route(count : Int32) -> @engine_types.InternalManyRoutesResult {
  let raw = geometry_route()
  raw.unpacked_path_segments[0] = Array::makei(count, i => {
    at_node((i + 3).reinterpret_as_uint())
  })
  @engine_types.InternalManyRoutesResult::from_route(raw)
}

///|
test "short and long route response geometry" {
  let facade = RouteFacade::new()
  for count in [8, 512] {
    let routes = synthetic_route(count)
    let cases : Array[(OverviewType, GeometriesType)] = [
      (False, Polyline),
      (Full, Polyline),
      (Full, GeoJSON),
    ]
    for (overview, geometries) in cases {
      let params = RouteParameters::new(overview~, geometries~)
      params.base.skip_waypoints = true
      let api = RouteAPI::new(facade, params)
      let builder = @flatbuffers.Builder::new()
      facade.coordinate_reads = 0
      api.make_response_flatbuffers(routes, [], builder)
      let reads = facade.coordinate_reads
      assert_eq(reads, if overview == False { count } else { count * 2 })
      let root = @flatbuffers.root_table(builder.finished_bytes()[:])
      let table = root.vector_tables(4)[0]
      let response : @json.Object = { values: Map([]), }
      api.make_response_json(routes, [], response)
      let json = route_objects(response.values["routes"])[0]
      check_geometry_fields(table, 5, json.values.get("geometry"), geometries)
    }
  }
}

///|
test "flatbuffer geometry counters observe one production encoding pass" {
  let facade = RouteFacade::new()
  for count in [8, 512] {
    let cases : Array[(OverviewType, GeometriesType)] = [
      (False, Polyline),
      (Full, Polyline),
      (Full, GeoJSON),
    ]
    for (overview, geometries) in cases {
      let params = RouteParameters::new(overview~, geometries~)
      params.base.skip_waypoints = true
      let api = RouteAPI::new(facade, params)
      let metrics = {
        overview_assemblies: 0,
        geometry_encodings: 0,
        json_geometry_builds: 0,
        geojson_vectors: 0,
      }
      route_response_metrics.val = Some(metrics)
      let builder = @flatbuffers.Builder::new()
      api.make_response_flatbuffers(synthetic_route(count), [], builder)
      route_response_metrics.val = None
      assert_eq(
        metrics.overview_assemblies,
        if overview == Full {
          1
        } else {
          0
        },
      )
      assert_eq(
        metrics.geometry_encodings,
        if overview == Full {
          1
        } else {
          0
        },
      )
      assert_eq(metrics.json_geometry_builds, 0)
      assert_eq(
        metrics.geojson_vectors,
        if overview == Full && geometries == GeoJSON {
          1
        } else {
          0
        },
      )
      let timings : Array[Double] = []
      for _ in 0..<7 {
        let start = @bench.monotonic_clock_start()
        let repeated = @flatbuffers.Builder::new()
        api.make_response_flatbuffers(synthetic_route(count), [], repeated)
        timings.push(@bench.monotonic_clock_end(start))
      }
      timings.sort()
      println(
        "route response timing count=\{count} overview=\{overview == Full} geojson=\{geometries == GeoJSON} median_us=\{timings[3]}",
      )
    }
  }
}

///|
test "match and trip encode the same overview as route when waypoints are skipped" {
  let facade = RouteFacade::new()
  let raw = geometry_route()
  let routes = @engine_types.InternalManyRoutesResult::from_route(raw)
  let route = RouteParameters::new(overview=Full, geometries=Polyline6)
  route.base.skip_waypoints = true
  let expected = @flatbuffers.Builder::new()
  RouteAPI::new(facade, route).make_response_flatbuffers(routes, [], expected)
  let trip = TripAPI::new(facade, TripParameters::new(route~))
  let trip_result = @flatbuffers.Builder::new()
  trip.make_response_flatbuffers([[0, 1, 2]], [raw], [], trip_result)
  assert_eq(trip_result.finished_bytes(), expected.finished_bytes())
  let params = MatchParameters::new(route~)
  let matching = MatchAPI::new(facade, params, keep_all(params))
  let match_result = @flatbuffers.Builder::new()
  let points = [
    raw.leg_endpoints[0].source_phantom,
    raw.leg_endpoints[0].target_phantom,
    raw.leg_endpoints[1].target_phantom,
  ]
  matching.make_response_flatbuffers(
    [
      {
        nodes: points,
        indices: [0, 1, 2],
        alternatives_count: [0, 0, 0],
        confidence: 1.0,
      },
    ],
    [raw],
    match_result,
  )
  assert_eq(match_result.finished_bytes(), expected.finished_bytes())
}
