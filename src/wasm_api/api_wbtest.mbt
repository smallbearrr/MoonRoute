// MoonRoute infrastructure, no OSRM source.

///|
fn expect_error(input : String, code : String, message : String) -> Unit raise {
  let object = request_object(input)
  assert_eq(object.get("code"), Some(Json::string(code)))
  assert_eq(object.get("message"), Some(Json::string(message)))
}

///|
test "all queries require coordinates and report a closed engine" {
  ignore(close())
  for query in [route, table, nearest, match_query, trip] {
    expect_error(
      query("{}"),
      "InvalidQuery",
      "missing required member: coordinates",
    )
    expect_error(
      query("[]"),
      "InvalidQuery",
      "request body must be a JSON object",
    )
    expect_error(
      query("{\"coordinates\": [[0,0],[1,1]], \"unknown\": {\"nested\": true}}"),
      "NotOpen",
      "Open a dataset before querying.",
    )
  }
}

///|
test "query option types and limits" {
  let points = "\"coordinates\":[[0,0],[1,1]],"
  for
    example in [
      (route, "\"steps\":1", "steps must be a boolean"),
      (
        table, "\"sources\":[-1]", "sources entries must be non-negative integers",
      ),
      (nearest, "\"number\":2.5", "number must be a non-negative integer"),
      (
        match_query, "\"timestamps\":[1,-2]", "timestamps entries must be non-negative integers",
      ),
      (trip, "\"roundtrip\":\"true\"", "roundtrip must be a boolean"),
    ] {
    let (query, options, message) = example
    expect_error(query("{" + points + options + "}"), "InvalidQuery", message)
  }
  expect_error(
    match_query("{" + points + "\"timestamps\":[1]}"),
    "InvalidOptions",
    "Number of elements in timestamps size 1 does not match coordinate size 2",
  )
  expect_error(
    table("{" + points + "\"scale_factor\":0}"),
    "InvalidOptions",
    "scale_factor must be > 0",
  )
  expect_error(
    route("{\"coordinates\":[[0,0]]}"),
    "InvalidOptions",
    "Number of coordinates needs to be at least two.",
  )
  expect_error(
    nearest("{\"coordinates\":[]}"),
    "InvalidOptions",
    "Coordinates are invalid",
  )
  expect_error(
    nearest("{" + points + "\"hints\":[null],\"approaches\":[null]}"),
    "InvalidOptions",
    "Number of elements in approaches size 1 does not match coordinate size 2",
  )
  expect_error(
    trip("{" + points + "\"format\":\"flatbuffers\"}"),
    "InvalidOptions",
    "Only JSON output is available.",
  )
}

///|
test "geographic and fixed coordinate limits" {
  let input = "{\"coordinates\":[[181,0],[0,0]]}"
  for query in [route, match_query, trip] {
    expect_error(query(input), "InvalidValue", "Invalid coordinate value.")
  }
  for query in [nearest, table] {
    expect_error(query(input), "InvalidOptions", "Coordinates are invalid")
  }
  expect_error(
    route("{\"coordinates\":[[3000,0],[0,0]]}"),
    "InvalidQuery",
    "coordinate value out of range",
  )
  expect_error(
    route("{\"coordinates\":[[0,\"0\"],[0,0]]}"),
    "InvalidQuery",
    "each coordinate must be an array of two numbers [longitude, latitude]",
  )
}

///|
test "query options populate routing parameter types" {
  let params = @routing_api.RouteParameters::new()
  route_options(
    request_object(
      (
        #|{"coordinates":[[1,2],[3,4]],"steps":true,"overview":"by_legs","geometries":"geojson","annotations":["duration","nodes"],"alternatives":2,"continue_straight":false,"waypoints":[0,1],"hints":[null,"sample"],"approaches":["curb","opposite"],"radiuses":[null,"unlimited"],"bearings":[[90,10],null],"snapping":"any","exclude":["ferry"],"generate_hints":false,"skip_waypoints":true}
      ),
    ),
    params,
  )
  assert_true(params.is_valid())
  assert_true(params.steps)
  assert_true(params.overview is ByLegs)
  assert_true(params.geometries is GeoJSON)
  assert_true(params.annotations_type.intersects(Nodes))
  assert_eq(params.number_of_alternatives, 2U)
  assert_true(params.continue_straight is Some(false))
  assert_true(params.base.hints is [None, None])
  assert_true(params.base.approaches is [Some(CURB), Some(OPPOSITE)])
  assert_true(
    params.base.radiuses is [None, Some(radius)] && radius == @double.infinity,
  )
  assert_true(params.base.snapping is Any)
  assert_eq(params.base.exclude, ["ferry"])
  assert_false(params.base.generate_hints)
  assert_true(params.base.skip_waypoints)
  let matrix = table_options(
    request_object(
      (
        #|{"coordinates":[[0,0],[1,1]],"sources":[1],"destinations":[0],"annotations":["duration","distance"],"fallback_speed":3,"fallback_coordinate":"snapped","scale_factor":2}
      ),
    ),
  )
  assert_eq(matrix.sources, [1])
  assert_eq(matrix.destinations, [0])
  assert_true(matrix.annotations is All)
  assert_true(matrix.fallback_coordinate_type is Snapped)
  assert_eq(matrix.scale_factor, 2.0)
  let trace = match_options(
    request_object(
      (
        #|{"coordinates":[[0,0],[1,1]],"timestamps":[12,34],"gaps":"ignore","tidy":true}
      ),
    ),
  )
  assert_eq(trace.timestamps, [12U, 34U])
  assert_true(trace.gaps is Ignore)
  assert_true(trace.tidy)
  let tour = trip_options(
    request_object(
      (
        #|{"coordinates":[[0,0],[1,1]],"roundtrip":false,"source":"first","destination":"last"}
      ),
    ),
  )
  assert_false(tour.roundtrip)
  assert_true(tour.source is First)
  assert_true(tour.destination is Last)
}

///|
test "trip decodes base64 hints and keeps empty coordinate slots" {
  let segment = @engine_datafacade.SegmentHint::new(data_checksum=42U)
  let hint = @engine_datafacade.Hint::new(segment_hints=[segment])
  let encoded = hint.to_base64()
  let input = "{\"coordinates\":[[1,2],[3,4]],\"hints\":[null,\"\{encoded}\"]}"
  let params = trip_options(request_object(input))
  assert_eq(params.route.base.hints, [None, Some(hint)])
  expect_error(
    trip("{\"coordinates\":[[1,2],[3,4]],\"hints\":[null,\"\"]}"),
    "InvalidQuery",
    "Hint cannot be an empty string",
  )
}

///|
test "files become visible only after all bytes arrive" {
  ignore(file_clear())
  defer ignore(file_clear())
  let path = "map.osrm.geometry"
  assert_eq(file_begin(path, 6), success())
  let absolute = "/" + path
  assert_true(file_begin(absolute, 6).contains("already in progress"))
  assert_eq(file_append(absolute, "\u0000\u0080\u00ff"), success())
  assert_true(file_end(path).contains("fewer bytes"))
  assert_eq(file_list(), "[]")
  assert_true(file_append(path, "abcd").contains("exceeds"))
  assert_true(file_append(path, "a\u0100").contains("code unit"))
  assert_eq(file_append(path, "abc"), success())
  assert_eq(file_end(path), success())
  assert_eq(file_list(), "[\"map.osrm.geometry\"]")
  assert_eq(@sys.vfs_get(absolute), Some(b"\x00\x80\xffabc"))
  assert_eq(file_begin(path, 5), success())
  assert_eq(file_abort(path), success())
  assert_eq(@sys.vfs_get("/" + path), Some(b"\x00\x80\xffabc"))
  assert_eq(file_clear(), success())
  assert_eq(@sys.vfs_get("/" + path), None)
}

///|
test "engine settings and missing files fail cleanly" {
  ignore(close())
  ignore(file_clear())
  assert_eq(request_object(open("{}")).get("ok"), Some(Json::boolean(false)))
  assert_true(
    open("{\"algorithm\":\"other\",\"path\":\"map.osrm\"}").contains(
      "algorithm must be ch or mld",
    ),
  )
  assert_true(
    open("{\"algorithm\":\"mld\",\"path\":\"map.osrm\"}").contains(
      "map.osrm.mldgr",
    ),
  )
  assert_eq(close(), success())
  expect_error(network("null"), "NotOpen", "Open a dataset before querying.")
}

///|
test "loaded road geometry is filtered by the requested bounds" {
  ignore(file_clear())
  defer ignore(file_clear())
  let path = "/sample.osrm"
  let points = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(1.0),
      @geo.FloatLatitude(2.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(1.5),
      @geo.FloatLatitude(2.5),
    ),
  ]
  let ids = @model.PackedOSMIDs::new()
  ids.push_back(@base.to_alias(1UL))
  ids.push_back(@base.to_alias(2UL))
  @model.write_nodes(path + ".nbg_nodes", points[:], ids)
  let leaf : @storage.SearchTreeSegment = @ds.RTreeEdgeData::from_bytes(
    b"\x00\x00\x00\x80\x00\x00\x00\x00\x00\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00"[:],
  )
  let tree = @ds.StaticRTree::build_file(
    [leaf],
    @base.VectorView::new(points),
    path + ".fileIndex",
  )
  @model.write_ram_index(path + ".ramIndex", tree)
  let response = request_object(
    network(
      (
        #|{"path":"sample.osrm","bbox":[0,0,3,3]}
      ),
    ),
  )
  assert_eq(response.get("code"), Some(Json::string("Ok")))
  assert_eq(response.get("segments"), Some(read_json("[[[1,2],[1.5,2.5]]]")))
  assert_eq(response.get("bounds"), Some(read_json("[1,2,1.5,2.5]")))
  assert_eq(response.get("truncated"), Some(Json::boolean(false)))
  let outside = request_object(
    network(
      (
        #|{"path":"sample.osrm","bbox":[4,4,5,5]}
      ),
    ),
  )
  assert_eq(outside.get("segments"), Some(Json::array([])))
  let clipped = request_object(
    network("{\"path\":\"sample.osrm\",\"bbox\":[1.25,2,2,3]}"),
  )
  assert_eq(
    clipped.get("segments"),
    Some(read_json("[[[1.25,2.25],[1.5,2.5]]]")),
  )
  let near = request_object(
    network("{\"path\":\"sample.osrm\",\"bbox\":[1,2.25,1.125,2.5]}"),
  )
  assert_eq(near.get("segments"), Some(Json::array([])))
  ignore(file_clear())
  let missing = request_object(
    network(
      (
        #|{"path":"sample.osrm"}
      ),
    ),
  )
  assert_eq(missing.get("code"), Some(Json::string("DataError")))
}

///|
test "empty archives with the expected names cannot open an engine" {
  ignore(close())
  ignore(file_clear())
  defer ignore(file_clear())
  let path = "/mount.osrm"
  let config = @storage.StorageConfig::from_path(path)
  for
    name in config
    .get_missing_files()
    .iter()
    .concat(Iter::singleton(path + ".hsgr")) {
    let writer = @io.TarFileWriter::new(name, @io.GenerateFingerprint)
    writer.close()
  }
  let response = request_object(open("{\"path\":\"mount.osrm\"}"))
  assert_eq(response.get("ok"), Some(Json::boolean(false)))
  guard response.get("error") is Some(String(message)) else {
    fail("Expected an engine loading error.")
  }
  assert_false(message.is_empty())
  assert_false(message.has_prefix("Required files are missing"))
  expect_error(
    route("{\"coordinates\":[[1,2],[3,4]]}"),
    "NotOpen",
    "Open a dataset before querying.",
  )
}
