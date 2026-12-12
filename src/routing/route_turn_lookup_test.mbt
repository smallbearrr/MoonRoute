// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base.hpp

///|
priv struct RouteTestAllocator {
  index : @io.SharedDataIndex
}

///|
impl @engine_datafacade.ContiguousBlockAllocator for RouteTestAllocator with fn get_index(
  self,
) {
  self.index
}

///|
test "route annotation and extraction read turn IDs from the CH and MLD facade" {
  let path = "src/routing/.route-turns-\{@sys.shm_process_id()}.leaf"
  let file = @sys.fileio_open(path, true, true, true, false, false)
  defer (ignore(@sys.fileio_remove(path)) catch { _ => () })
  let leaf = @io.Bytewise::to_bytes([0x80000000U, 0x7fffffffU, 0U, 1U, 0x8000U])
  let written = @sys.fileio_write(file, leaf, leaf.length().to_int64())
  @sys.fileio_close(file)
  assert_eq(written, leaf.length().to_int64())

  let properties = @model.ProfileProperties::new()
  properties.set_excludable_classes(0, 0)
  let tree_node : @ds.TreeNode = {
    minimum_bounding_rectangle: @geo.RectangleInt2D::new(
      @geo.FixedLongitude(0),
      @geo.FixedLongitude(20_000),
      @geo.FixedLatitude(0),
      @geo.FixedLatitude(0),
    ),
  }
  let node : @model.EdgeBasedNode = {
    geometry_id: @base.GeometryID::new(0, true),
    component_id: { id: 1, is_tiny: false, },
    annotation_id: 0,
    segregated: false,
  }
  let next_node = { ..node, geometry_id: @base.GeometryID::new(1, true), }
  let annotation : @model.NodeBasedEdgeAnnotation = {
    string_view_id: @base.EMPTY_STRINGVIEWID,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_INACCESSIBLE,
    is_left_hand_driving: false,
  }
  let level_data = FixedArray::make(272, b'\x00')
  level_data.unsafe_write_uint32_le(0, 1U)
  let turn_weights : Array[Int16] = [99, 3, -2, 0, 0, 0, 0, 0]
  let turn_durations : Array[Int16] = [99, 8, 6, 0, 0, 0, 0, 0]

  // Edge 0 refers to turn 1 in CH and turn 2 in MLD.
  let blocks : Array[(String, UInt64, Bytes)] = [
    ("/common/properties", 1UL, @io.Bytewise::to_bytes(properties)),
    ("/mld/connectivity_checksum", 1UL, @io.Bytewise::to_bytes(0U)),
    (
      "/common/nbn_data/coordinates",
      3UL,
      @io.Bytewise::to_bytes([0U, 0U, 10_000U, 0U, 20_000U, 0U]),
    ),
    (
      "/common/nbn_data/osm_node_ids/packed",
      3UL,
      @io.Bytewise::to_bytes([0UL, 0UL, 0UL]),
    ),
    ("/common/rtree/search_tree", 1UL, tree_node.to_bytes()),
    (
      "/common/rtree/search_tree_level_starts",
      2UL,
      @io.Bytewise::to_bytes([0UL, 1UL]),
    ),
    (
      "/common/rtree/file_index_path",
      path.length().to_uint64(),
      Bytes::from_array([ for ch in path => ch.to_int().to_byte() ]),
    ),
    (
      "/common/ebg_node_data/nodes",
      7UL,
      @io.Bytewise::to_bytes([
        node, next_node, node, node, node, node, next_node,
      ]),
    ),
    (
      "/common/ebg_node_data/annotations",
      1UL,
      @io.Bytewise::to_bytes([annotation]),
    ),
    (
      "/common/data_sources_names",
      1UL,
      @io.Bytewise::to_bytes(@model.Datasources::new()),
    ),
    ("/common/turn_penalty/weight", 8UL, @io.Bytewise::to_bytes(turn_weights)),
    (
      "/common/turn_penalty/duration",
      8UL,
      @io.Bytewise::to_bytes(turn_durations),
    ),
    ("/common/segment_data/index", 3UL, @io.Bytewise::to_bytes([0U, 2U, 4U])),
    (
      "/common/segment_data/nodes",
      4UL,
      @io.Bytewise::to_bytes([0U, 1U, 1U, 2U]),
    ),
    (
      "/common/segment_data/forward_weights/packed",
      2UL,
      @io.Bytewise::to_bytes([20UL << @base.SEGMENT_WEIGHT_BITS, 0UL]),
    ),
    (
      "/common/segment_data/reverse_weights/packed",
      2UL,
      @io.Bytewise::to_bytes([0UL, 0UL]),
    ),
    (
      "/common/segment_data/forward_durations/packed",
      2UL,
      @io.Bytewise::to_bytes([30UL << @base.SEGMENT_DURATION_BITS, 0UL]),
    ),
    (
      "/common/segment_data/reverse_durations/packed",
      2UL,
      @io.Bytewise::to_bytes([0UL, 0UL]),
    ),
    ("/common/segment_data/forward_data_sources", 4UL, b"\x00\x04\x00\x00"),
    ("/common/segment_data/reverse_data_sources", 4UL, b"\x00\x00\x00\x00"),
    // The separate component has routes 2-3-6 and 2-4-5-6.
    (
      "/ch/metrics/duration/contracted_graph/node_array",
      8UL,
      @io.Bytewise::to_bytes([0U, 1U, 1U, 3U, 5U, 7U, 9U, 11U]),
    ),
    (
      "/ch/metrics/duration/contracted_graph/edge_array",
      11UL,
      @io.Bytewise::to_bytes([
        1U, 1U, 7U, 0x40000009U, 0U, 3U, 3U, 50U, 0x40000032U, 0U, 4U, 5U, 40U, 0x40000028U,
        0U, 2U, 3U, 50U, 0x80000032U, 0U, 6U, 4U, 50U, 0x40000032U, 0U, 2U, 5U, 40U,
        0x80000028U, 0U, 5U, 6U, 35U, 0x40000023U, 0U, 4U, 6U, 35U, 0x80000023U,
        0U, 6U, 7U, 35U, 0x40000023U, 0U, 3U, 4U, 50U, 0x80000032U, 0U, 5U, 7U, 35U,
        0x80000023U, 0U,
      ]),
    ),
    (
      "/ch/metrics/duration/exclude/0/edge_filter",
      11UL,
      @io.Bytewise::to_bytes(0x7ffUL),
    ),
    (
      "/mld/multilevelpartition/level_data",
      1UL,
      Bytes::from_array(level_data[:]),
    ),
    (
      "/mld/multilevelpartition/partition",
      7UL,
      @io.Bytewise::to_bytes(Array::make(7, 0UL)),
    ),
    (
      "/mld/multilevelgraph/node_array",
      8UL,
      @io.Bytewise::to_bytes([0U, 1U, 1U, 3U, 5U, 7U, 9U, 11U]),
    ),
    (
      "/mld/multilevelgraph/edge_array",
      11UL,
      @io.Bytewise::to_bytes([
        1U, 2U, 3U, 3U, 4U, 5U, 2U, 3U, 6U, 4U, 2U, 5U, 5U, 6U, 4U, 6U, 6U, 7U, 3U,
        4U, 5U, 7U,
      ]),
    ),
    (
      "/mld/multilevelgraph/node_to_edge_offset",
      8UL,
      Bytes::from_array([0, 0, 0, 0, 0, 0, 0, 1]),
    ),
    (
      "/mld/multilevelgraph/node_weights",
      7UL,
      @io.Bytewise::to_bytes([7, 9, 40, 60, 35, 35, 10]),
    ),
    (
      "/mld/multilevelgraph/node_durations",
      7UL,
      @io.Bytewise::to_bytes([11, 13, 10, 50, 40, 40, 10]),
    ),
    (
      "/mld/multilevelgraph/node_distances",
      7UL,
      @io.Bytewise::to_bytes(Array::make(7, 1.0F)),
    ),
    (
      "/mld/multilevelgraph/is_forward_edge",
      11UL,
      @io.Bytewise::to_bytes(0x157UL),
    ),
    (
      "/mld/multilevelgraph/is_backward_edge",
      11UL,
      @io.Bytewise::to_bytes(0x6a8UL),
    ),
  ]
  for
    name in [
      "/common/timestamp", "/common/maneuver_overrides/overrides", "/common/maneuver_overrides/node_sequences",
      "/mld/multilevelpartition/cell_to_children", "/mld/cellstorage/source_boundary",
      "/mld/cellstorage/destination_boundary", "/mld/cellstorage/cells", "/mld/cellstorage/level_to_cell_offset",
      "/mld/metrics/duration/exclude/0/weights", "/mld/metrics/duration/exclude/0/durations",
      "/mld/metrics/duration/exclude/0/distances",
    ] {
    blocks.push((name, 0UL, b""))
  }
  let layout = @io.ContiguousDataLayout::new()
  for (name, count, bytes) in blocks {
    layout.set_block(
      name,
      @io.Block::with_byte_size(count, bytes.length().to_uint64()),
    )
  }
  let segment = @sys.sysv_shmget(
    0,
    layout.get_size_of_layout().reinterpret_as_int64(),
    true,
  )
  defer (ignore(@sys.sysv_shm_remove(segment)) catch { _ => () })
  let address = @sys.sysv_shmat(segment, false)
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  let index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout, },
  ])
  for (name, _, bytes) in blocks {
    if !bytes.is_empty() {
      @sys.shm_write(
        index.get_block_ptr(name).reinterpret_as_int64(),
        0,
        bytes,
        bytes.length(),
      )
    }
  }
  let allocator : RouteTestAllocator = { index, }
  let ch = @engine_datafacade.ContiguousInternalMemoryDataFacade::new_ch(
    allocator, "duration", 0,
  )
  let mld = @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
    allocator, "duration", 0,
  )

  let source = @engine_types.PhantomNode::new()
  source.forward_segment_id = @base.SegmentID::new(0, true)
  source.is_valid_forward_source = true
  source.forward_weight = @base.to_alias(4)
  source.forward_duration = @base.to_alias(5)
  source.fwd_segment_position = 0
  let target = @engine_types.PhantomNode::new()
  target.forward_segment_id = @base.SegmentID::new(1, true)
  target.is_valid_forward_target = true
  target.forward_weight = @base.to_alias(0)
  target.forward_duration = @base.to_alias(0)
  target.fwd_segment_position = 0
  let endpoints : @engine_types.PhantomEndpoints = {
    source_phantom: source,
    target_phantom: target,
  }
  let candidates : @engine_types.PhantomEndpointCandidates = {
    source_phantoms: [source],
    target_phantoms: [target],
  }

  let ch_alternatives = @routing.alternative_path_search_ch(
    @engine_types.CHSearchEngineData::new(),
    ch,
    candidates,
    1U,
  )
  assert_eq(ch_alternatives.routes.length(), 2)
  assert_true(ch_alternatives.routes[0].is_valid())
  assert_false(ch_alternatives.routes[1].is_valid())
  let mld_alternatives = @routing.alternative_path_search_mld(
    @engine_types.MLDSearchEngineData::new(),
    mld,
    candidates,
    1U,
  )
  assert_eq(mld_alternatives.routes.length(), 1)
  assert_true(mld_alternatives.routes[0].is_valid())
  let ch_path = []
  @routing.annotate_path(ch, endpoints, [0U, 1U], [0U], ch_path)
  let mld_path = []
  @routing.annotate_path_mld(mld, endpoints, [0U, 1U], [0U], mld_path)
  let ch_route = @routing.extract_route(
    ch,
    @base.to_alias(19),
    candidates,
    [0U, 1U],
    [0U],
  )
  let mld_route = @routing.extract_route_mld(
    mld,
    @base.to_alias(14),
    candidates,
    [0U, 1U],
    [0U],
  )
  for path in [ch_path, ch_route.unpacked_path_segments[0]] {
    assert_route_turn(path, 1, 3, 8, 19, 33)
  }
  for path in [mld_path, mld_route.unpacked_path_segments[0]] {
    assert_route_turn(path, 2, -2, 6, 14, 31)
  }

  source.forward_segment_id = @base.SegmentID::new(2, true)
  source.forward_weight = @base.to_alias(0)
  source.forward_duration = @base.to_alias(0)
  source.location = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  target.forward_segment_id = @base.SegmentID::new(6, true)
  target.location = @geo.Coordinate::new(
    @geo.FixedLongitude(20_000),
    @geo.FixedLatitude(0),
  )
  let ch_routes = @routing.alternative_path_search_ch(
      @engine_types.CHSearchEngineData::new(),
      ch,
      candidates,
      1U,
    ).routes
  let mld_routes = @routing.alternative_path_search_mld(
      @engine_types.MLDSearchEngineData::new(),
      mld,
      candidates,
      1U,
    ).routes
  for routes in [ch_routes, mld_routes] {
    assert_eq(routes.map(route => route.shortest_path_weight.value()), [
      100, 110,
    ])
    let turns = routes.map(route => {
      route.unpacked_path_segments[0].map(segment => segment.turn_edge)
    })
    assert_eq(turns, [[Some(3U), Some(4U)], [Some(5U), Some(6U), Some(7U)]])
  }
}

///|
fn assert_route_turn(
  path : Array[@engine_types.PathData],
  turn : @base.EdgeID,
  weight_of_turn : Int32,
  duration_of_turn : Int32,
  weight_until_turn : Int32,
  duration_until_turn : Int32,
) -> Unit raise {
  assert_eq(path.length(), 1)
  let segment = path[0]
  assert_eq(segment.turn_edge, Some(turn))
  assert_eq(segment.weight_of_turn.value(), weight_of_turn)
  assert_eq(segment.duration_of_turn.value(), duration_of_turn)
  assert_eq(segment.weight_until_turn.value(), weight_until_turn)
  assert_eq(segment.duration_until_turn.value(), duration_until_turn)
  assert_eq(segment.turn_via_node, 1U)
  assert_eq(segment.datasource_id, 4)
}
