// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/engine/routing_algorithms/alternative_path_mld.cpp

///|
test "MLD ranks an equal-weight via within the unpack limit" {
  let edges = [(0U, 35U, 90, 60)]
  for i in 1..<=17 {
    let even = (2 * i).reinterpret_as_uint()
    edges.push((0U, even - 1, 9 + i, 0))
    edges.push((even - 1, even, 82 - 2 * i, 0))
    edges.push((even, 35U, 9 + i, 0))
  }
  let durations = Array::make(36, 10)
  durations[0] = 30
  durations[35] = 30
  durations[21] = 40
  durations[22] = 40
  let routes = search_mld_alternatives_on_base_graph(edges, durations, 35)
  assert_eq(routes.map(route => route.shortest_path_weight.value()), [90, 100])
  assert_eq(routes.map(route => route.duration().value()), [90, 110])
  assert_eq(mld_alternative_test_paths(routes), [[0U, 35U], [0U, 21U, 22U, 35U]])
}

///|
test "MLD deduplicates a repeated via in the sorted order" {
  let edges = [
    (0U, 1U, 34, 0),
    (0U, 3U, 54, 20),
    (1U, 2U, 19, 0),
    (2U, 3U, 18, 0),
    (2U, 5U, 82, 0),
    (3U, 6U, 9, 0),
    (3U, 7U, 77, 31),
    (4U, 5U, 26, 0),
    (5U, 7U, 31, 0),
  ]
  for i in 0..<15 {
    let first = (8 + 2 * i).reinterpret_as_uint()
    edges.push((0U, first, i + 1, 0))
    edges.push((first, first + 1, 168 - 2 * i, 0))
    edges.push((first + 1, 7U, i + 1, 0))
  }
  let durations = Array::make(38, 5)
  durations[0] = 20
  durations[7] = 20
  for node in 1..<=3 {
    durations[node] = 60
  }
  let routes = search_mld_alternatives_on_base_graph(edges, durations, 7)
  assert_eq(routes.map(route => route.shortest_path_weight.value()), [131, 148])
  assert_eq(routes.map(route => route.duration().value()), [131, 231])
  assert_eq(mld_alternative_test_paths(routes), [
    [0U, 3U, 7U],
    [0U, 1U, 2U, 3U, 7U],
  ])
}

///|
fn mld_alternative_test_paths(
  routes : Array[@engine_types.InternalRouteResult],
) -> Array[Array[@base.NodeID]] {
  routes.map(route => {
    let nodes = route.unpacked_path_segments[0].map(segment => {
      segment.from_edge_based_node
    })
    nodes.push(route.leg_endpoints[0].target_phantom.forward_segment_id.id)
    nodes
  })
}

///|
fn search_mld_alternatives_on_base_graph(
  edges : Array[(@base.NodeID, @base.NodeID, Int32, Int32)],
  durations : Array[Int32],
  destination : @base.NodeID,
) -> Array[@engine_types.InternalRouteResult] raise {
  let count = durations.length()
  let adjacency : Array[Array[(@base.NodeID, @base.EdgeID, Bool)]] = Array::makei(
    count,
    _ => [],
  )
  let turn_weights = []
  let turn_durations = []
  for turn, (from, to, weight, duration_penalty) in edges {
    adjacency[from.reinterpret_as_int()].push(
      (to, turn.reinterpret_as_uint(), true),
    )
    adjacency[to.reinterpret_as_int()].push(
      (from, turn.reinterpret_as_uint(), false),
    )
    turn_weights.push(
      Int16::from_int(weight - durations[from.reinterpret_as_int()]),
    )
    turn_durations.push(Int16::from_int(duration_penalty))
  }
  let graph_edge_count = 2 * edges.length()
  let forward = Array::make((graph_edge_count + 63) / 64, 0UL)
  let backward = Array::make(forward.length(), 0UL)
  let graph_nodes = [0U]
  let graph_edges = []
  for adjacent in adjacency {
    adjacent.sort_by((lhs, rhs) => lhs.0.compare(rhs.0))
    for (to, turn, is_forward) in adjacent {
      let edge = graph_edges.length() / 2
      let flags = if is_forward { forward } else { backward }
      flags[edge / 64] = flags[edge / 64] | (1UL << (edge % 64))
      graph_edges.push(to)
      graph_edges.push(turn)
    }
    graph_nodes.push((graph_edges.length() / 2).reinterpret_as_uint())
  }

  let leaf_path = "src/routing/.mld-alternatives-\{@sys.shm_process_id()}.leaf"
  let file = @sys.fileio_open(leaf_path, true, true, true, false, false)
  defer (ignore(@sys.fileio_remove(leaf_path)) catch { _ => () })
  let leaf = @io.Bytewise::to_bytes([0x80000000U, 0x7fffffffU, 0U, 1U, 0x8000U])
  let written = @sys.fileio_write(file, leaf, leaf.length().to_int64())
  @sys.fileio_close(file)
  assert_eq(written, leaf.length().to_int64())

  let properties = @model.ProfileProperties::new()
  properties.set_excludable_classes(0, 0)
  let start = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let finish = @geo.Coordinate::new(
    @geo.FixedLongitude(10_000),
    @geo.FixedLatitude(0),
  )
  let tree : @ds.TreeNode = {
    minimum_bounding_rectangle: @geo.RectangleInt2D::new(
      start.lon,
      finish.lon,
      start.lat,
      finish.lat,
    ),
  }
  let geometry_nodes = 2 * count
  let words = Array::make(
    (geometry_nodes * @base.SEGMENT_DURATION_BITS + 63) / 64,
    0UL,
  )
  let geometry_durations : @ds.PackedVectorView[UInt32] = @ds.PackedVector::new_view(
    width=@base.SEGMENT_DURATION_BITS,
    words,
    geometry_nodes,
  )
  // Each edge-based node has one segment with equal base weight and
  // duration, stored at the second geometry position.
  for node, duration in durations {
    geometry_durations[2 * node + 1] = duration.reinterpret_as_uint()
  }
  let nodes : Array[@model.EdgeBasedNode] = [
    for i in 0..<count => {
      {
        geometry_id: @base.GeometryID::new(i.reinterpret_as_uint(), true),
        component_id: { id: 1, is_tiny: false, },
        annotation_id: 0,
        segregated: false,
      }
    }
  ]
  let annotation : @model.NodeBasedEdgeAnnotation = {
    string_view_id: @base.EMPTY_STRINGVIEWID,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_INACCESSIBLE,
    is_left_hand_driving: false,
  }
  let levels = FixedArray::make(272, (0 : Byte))
  levels.unsafe_write_uint32_le(0, 1U)
  let offsets : Array[Byte] = Array::make(count, 0)
  offsets.push(1)
  let zero_words = Array::make(words.length(), 0UL)
  let blocks = [
    mld_test_block("/common/properties", [properties]),
    mld_test_block("/mld/connectivity_checksum", [0U]),
    (
      "/common/nbn_data/coordinates",
      2UL,
      @io.Bytewise::to_bytes([0U, 0U, 10_000U, 0U]),
    ),
    mld_test_block("/common/nbn_data/osm_node_ids/packed", [0UL, 0UL]),
    ("/common/rtree/search_tree", 1UL, tree.to_bytes()),
    mld_test_block("/common/rtree/search_tree_level_starts", [0UL, 1UL]),
    mld_test_block(
      "/common/rtree/file_index_path",
      [
        for ch in leaf_path => ch.to_int().to_byte()
      ],
    ),
    mld_test_block("/common/ebg_node_data/nodes", nodes),
    mld_test_block("/common/ebg_node_data/annotations", [annotation]),
    mld_test_block("/common/data_sources_names", [@model.Datasources::new()]),
    mld_test_block("/common/turn_penalty/weight", turn_weights),
    mld_test_block("/common/turn_penalty/duration", turn_durations),
    mld_test_block(
      "/common/segment_data/index",
      [
        for i in 0..<=count => (2 * i).reinterpret_as_uint()
      ],
    ),
    mld_test_block(
      "/common/segment_data/nodes",
      [
        for i in 0..<geometry_nodes => (i % 2).reinterpret_as_uint()
      ],
    ),
    mld_test_block("/common/segment_data/forward_weights/packed", words),
    mld_test_block("/common/segment_data/reverse_weights/packed", zero_words),
    mld_test_block("/common/segment_data/forward_durations/packed", words),
    mld_test_block("/common/segment_data/reverse_durations/packed", zero_words),
    mld_test_block(
      "/common/segment_data/forward_data_sources",
      Array::make(geometry_nodes, (0 : Byte)),
    ),
    mld_test_block(
      "/common/segment_data/reverse_data_sources",
      Array::make(geometry_nodes, (0 : Byte)),
    ),
    ("/mld/multilevelpartition/level_data", 1UL, Bytes::from_array(levels[:])),
    mld_test_block(
      "/mld/multilevelpartition/partition",
      Array::make(count, 0UL),
    ),
    mld_test_block("/mld/multilevelgraph/node_array", graph_nodes),
    (
      "/mld/multilevelgraph/edge_array",
      graph_edge_count.to_uint64(),
      @io.Bytewise::to_bytes(graph_edges),
    ),
    mld_test_block("/mld/multilevelgraph/node_to_edge_offset", offsets),
    mld_test_block("/mld/multilevelgraph/node_weights", durations),
    mld_test_block("/mld/multilevelgraph/node_durations", durations),
    mld_test_block(
      "/mld/multilevelgraph/node_distances",
      Array::make(count, 1.0F),
    ),
    (
      "/mld/multilevelgraph/is_forward_edge",
      graph_edge_count.to_uint64(),
      @io.Bytewise::to_bytes(forward),
    ),
    (
      "/mld/multilevelgraph/is_backward_edge",
      graph_edge_count.to_uint64(),
      @io.Bytewise::to_bytes(backward),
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
  for (name, size, bytes) in blocks {
    layout.set_block(
      name,
      @io.Block::with_byte_size(size, bytes.length().to_uint64()),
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
  let allocator : MLDSearchTestAllocator = { index, }
  let facade = @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
    allocator, "duration", 0,
  )
  let source = @engine_types.PhantomNode::new()
  source.forward_segment_id = @base.SegmentID::new(0, true)
  source.is_valid_forward_source = true
  source.forward_weight = @base.to_alias(0)
  source.forward_duration = @base.to_alias(0)
  source.location = start
  let target = @engine_types.PhantomNode::new()
  target.forward_segment_id = @base.SegmentID::new(destination, true)
  target.is_valid_forward_target = true
  target.forward_weight = @base.to_alias(0)
  target.forward_duration = @base.to_alias(0)
  target.location = finish
  @routing.alternative_path_search_mld(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    { source_phantoms: [source], target_phantoms: [target], },
    1U,
  ).routes
}
