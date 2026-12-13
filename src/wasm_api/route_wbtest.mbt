// MoonRoute infrastructure, no OSRM source.

///|
// One one-way road. Both query points fall inside the same segment, so the
// graph has one routing node and no turns or shortcut edges.
fn write_road_fixture(
  path : String,
  algorithm : @routing_api.Algorithm,
  longitude~ : Double = 1.0,
) -> Unit raise {
  let coordinates = [
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(longitude),
      @geo.FloatLatitude(0.0),
    ),
    @geo.Coordinate::from_floating(
      @geo.FloatLongitude(longitude + 0.01),
      @geo.FloatLatitude(0.0),
    ),
  ]
  let ids = @model.PackedOSMIDs::new()
  ids.push_back(@base.to_alias(1UL))
  ids.push_back(@base.to_alias(2UL))
  @model.write_nodes(path + ".nbg_nodes", coordinates[:], ids)
  let road : @storage.SearchTreeSegment = @ds.RTreeEdgeData::from_bytes(
    b"\x00\x00\x00\x80\xff\xff\xff\x7f\x00\x00\x00\x00\x01\x00\x00\x00\x00\x80\x00\x00"[:],
  )
  let tree = @ds.StaticRTree::build_file(
    [road],
    @base.VectorView::new(coordinates),
    path + ".fileIndex",
  )
  @model.write_ram_index(path + ".ramIndex", tree)
  let nodes = @model.EdgeBasedNodeDataContainer::from_arrays(
    [
      {
        geometry_id: @base.GeometryID::new(0U, true),
        component_id: { id: 1U, is_tiny: false, },
        annotation_id: 0U,
        segregated: false,
      },
    ],
    [
      {
        string_view_id: @base.INVALID_STRINGVIEWID,
        lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
        classes: 0,
        travel_mode: @model.TRAVEL_MODE_DRIVING,
        is_left_hand_driving: false,
      },
    ],
  )
  @model.write_node_data(path + ".ebg_nodes", nodes)
  let weights : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [0U, 1000U].map(@base.to_alias),
  )
  let durations : @model.SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [0U, 1000U].map(@base.to_alias),
  )
  let reverse_weights : @model.SegmentWeightVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_WEIGHT_BITS,
    [@base.invalid_segment_weight, @base.to_alias(0U)],
  )
  let reverse_durations : @model.SegmentDurationVector = @ds.PackedVector::from_array(
    width=@base.SEGMENT_DURATION_BITS,
    [@base.invalid_segment_duration, @base.to_alias(0U)],
  )
  let geometry = @model.SegmentDataContainerImpl::new(
    [0U, 2U],
    [0U, 1U],
    weights,
    reverse_weights,
    durations,
    reverse_durations,
    [0, 0],
    [0, 0],
  )
  @model.write_segment_data_file(path + ".geometry", geometry)
  let properties = @model.ProfileProperties::new()
  properties.set_excludable_classes(0, 0)
  @model.write_profile_properties_file(path + ".properties", properties)
  @model.write_timestamp(path + ".timestamp", "2026-01-01T00:00:00Z")
  @model.write_datasources_file(
    path + ".datasource_names",
    @model.Datasources::new(),
  )
  @model.write_maneuver_overrides(path + ".maneuver_overrides", [], [])
  @model.write_turn_weight_penalty(path + ".turn_weight_penalties", [])
  @model.write_turn_duration_penalty(path + ".turn_duration_penalties", [])
  @model.write_turn_lane_data(path + ".tld", [])
  @model.write_turn_lane_descriptions(path + ".tls", [0U], [])
  @model.write_intersections(
    path + ".icd",
    @model.IntersectionBearingsContainer::default(),
    [],
  )
  @model.write_names(path + ".names", @model.StringTable::default())
  let checksum = 1U
  @model.write_turn_data(
    path + ".edges",
    @model.TurnDataContainer::new(),
    checksum,
  )
  match algorithm {
    CH => {
      let metric : @ch_data.ContractedMetric = {
        graph: @ch_data.QueryGraph::new(1U, []),
        edge_filter: @base.Vector::new(data=[@base.Vector::new()]),
      }
      @ch_data.write_graph(
        path + ".hsgr",
        Map([("duration", metric)]),
        checksum,
      )
    }
    MLD => write_mld_fixture(path, checksum)
  }
}

///|
fn write_mld_fixture(path : String, checksum : UInt32) -> Unit raise {
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions([[0U]], [
    1U,
  ])
  let cells = @mld_data.CellStorageImpl::from_partition(
    partition,
    @mld_data.DynamicEdgeBasedGraph::with_nodes(1U),
  )
  let graph = @mld_data.CustomizerMultiLevelGraph::from_partitioner_graph(
    @mld_data.MultiLevelGraph::new(partition, 1U, []),
    @base.VectorView::new([@base.to_alias(1000)]),
    @base.VectorView::new([@base.to_alias(1000)]),
    @base.VectorView::new([@base.to_alias(1112.0F)]),
  )
  @mld_data.write_partition(path + ".partition", partition)
  @mld_data.write_cells(path + ".cells", cells)
  @mld_data.write_cell_metrics(
    path + ".cell_metrics",
    Map([("duration", [cells.make_metric()])]),
  )
  @mld_data.write_customizer_graph_file(path + ".mldgr", graph, checksum)
}

///|
fn upload_fixture_file(path : String, bytes : Bytes) -> Unit raise {
  assert_eq(file_begin(path, bytes.length()), success())
  for start = 0; start < bytes.length(); start = start + 4096 {
    let chunk = StringBuilder()
    for index in start..<(start + 4096).min(bytes.length()) {
      chunk.write_char(bytes[index].to_int().unsafe_to_char())
    }
    assert_eq(file_append(path, chunk.to_string()), success())
  }
  assert_eq(file_end(path), success())
}

///|
fn check_uploaded_road_route(
  algorithm : @routing_api.Algorithm,
  name : String,
) -> Unit raise {
  ignore(close())
  ignore(file_clear())
  defer {
    ignore(close())
    ignore(file_clear())
  }
  let fixture = "fixture.osrm"
  write_road_fixture(fixture, algorithm)
  for path in @sys.vfs_list() {
    guard @sys.vfs_get(path) is Some(bytes) else {
      fail("Missing fixture file " + path)
    }
    assert_true(@sys.vfs_remove(path))
    upload_fixture_file(
      "upload.osrm" + path[fixture.length():].to_owned(),
      bytes,
    )
  }
  assert_false(file_list().contains(fixture))
  assert_eq(
    open("{\"algorithm\":\"\{name}\",\"path\":\"upload.osrm\"}"),
    success(),
  )
  let response = request_object(
    route(
      (
        #|{"coordinates":[[1.002,0],[1.008,0]],"geometries":"geojson","overview":"full"}
      ),
    ),
  )
  assert_eq(response.get("code"), Some(Json::string("Ok")))
  guard response.get("routes") is Some(Array([Object(route)])) else {
    fail("Expected one route")
  }
  guard route.get("distance") is Some(Number(distance, ..)) &&
    route.get("duration") is Some(Number(duration, ..)) else {
    fail("Expected route distance and duration")
  }
  assert_true(distance > 600.0 && distance < 700.0)
  assert_true(duration > 59.0 && duration < 61.0)
  assert_eq(close(), success())
}

///|
test "uploaded CH dataset opens and routes across part of a segment" {
  check_uploaded_road_route(CH, "ch")
}

///|
test "uploaded MLD dataset opens and routes across part of a segment" {
  check_uploaded_road_route(MLD, "mld")
}

///|
test "an open dataset keeps its routes and preview across file changes" {
  ignore(close())
  ignore(file_clear())
  defer {
    ignore(close())
    ignore(file_clear())
  }
  let path = "/city.osrm.backup.osrm"
  let config =
    #|{"path":"city.osrm.backup.osrm"}
  let bbox = "[0,-1,3,1]"
  let by_path =
    #|{"path":"/city.osrm.backup.osrm","bbox":[0,-1,3,1]}
  let first_query =
    #|{"coordinates":[[1.002,0],[1.008,0]],"radiuses":[1,1]}
  let second_query =
    #|{"coordinates":[[2.002,0],[2.008,0]],"radiuses":[1,1]}
  write_road_fixture(path, CH)
  let first_preview = network(by_path)
  assert_eq(
    request_object(first_preview).get("segments"),
    Some(read_json("[[[1,0],[1.01,0]]]")),
  )
  assert_eq(open(config), success())
  let first_route = route(first_query)
  assert_eq(request_object(first_route).get("code"), Some(Json::string("Ok")))

  let replacement = "/replacement.osrm"
  write_road_fixture(replacement, CH, longitude=2.0)
  for name in @sys.vfs_list() {
    if name.has_prefix(replacement) {
      guard @sys.vfs_get(name) is Some(bytes) else {
        fail("Missing fixture file " + name)
      }
      upload_fixture_file(path + name[replacement.length():].to_owned(), bytes)
    }
  }
  assert_eq(network(bbox), first_preview)
  assert_eq(network(by_path), first_preview)
  assert_eq(route(first_query), first_route)

  assert_eq(open(config), success())
  let second_preview = network(bbox)
  assert_eq(
    request_object(second_preview).get("segments"),
    Some(read_json("[[[2,0],[2.01,0]]]")),
  )
  let second_route = route(second_query)
  assert_eq(request_object(second_route).get("code"), Some(Json::string("Ok")))
  assert_eq(file_clear(), success())
  assert_eq(file_list(), "[]")
  assert_false(
    request_object(open(config)).get("ok") == Some(Json::boolean(true)),
  )
  assert_eq(network(bbox), second_preview)
  assert_eq(network(by_path), second_preview)
  assert_eq(route(second_query), second_route)
}
