// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/routing_algorithms/routing_base_mld.hpp, src/engine/routing_algorithms/routing_base_mld.cpp
// Original copyright notice retained below.

///|
priv struct MLDSearchTestAllocator {
  index : @io.SharedDataIndex
}

///|
impl @engine_datafacade.ContiguousBlockAllocator for MLDSearchTestAllocator with fn get_index(
  self,
) {
  self.index
}

///|
fn[T : @io.Bytewise] mld_test_block(
  name : String,
  entries : Array[T],
) -> (String, UInt64, Bytes) {
  (name, entries.length().to_uint64(), @io.Bytewise::to_bytes(entries))
}

///|
fn mld_search_test_phantom(
  node : @base.NodeID,
  source : Bool,
  target : Bool,
) -> @engine_types.PhantomNode {
  let phantom = @engine_types.PhantomNode::new()
  phantom.forward_segment_id = @base.SegmentID::new(node, true)
  phantom.is_valid_forward_source = source
  phantom.is_valid_forward_target = target
  phantom.forward_weight = @base.to_alias(0)
  phantom.forward_distance = @base.to_alias(0.0F)
  phantom.forward_duration = @base.to_alias(0)
  phantom.approach_weight = @base.to_alias(0)
  phantom
}

///|
fn mld_assert_path_data_equal(
  actual : @engine_types.PathData,
  expected : @engine_types.PathData,
) -> Unit raise {
  assert_eq(actual.from_edge_based_node, expected.from_edge_based_node)
  assert_eq(actual.turn_via_node, expected.turn_via_node)
  assert_eq(
    actual.weight_until_turn.value(),
    expected.weight_until_turn.value(),
  )
  assert_eq(actual.weight_of_turn.value(), expected.weight_of_turn.value())
  assert_eq(
    actual.duration_until_turn.value(),
    expected.duration_until_turn.value(),
  )
  assert_eq(actual.duration_of_turn.value(), expected.duration_of_turn.value())
  assert_eq(actual.datasource_id, expected.datasource_id)
  assert_eq(actual.turn_edge, expected.turn_edge)
  assert_eq(actual.coordinate, expected.coordinate)
}

///|
fn mld_assert_route_equal(
  actual : @engine_types.InternalRouteResult,
  expected : @engine_types.InternalRouteResult,
) -> Unit raise {
  assert_eq(
    actual.shortest_path_weight.value(),
    expected.shortest_path_weight.value(),
  )
  assert_eq(
    actual.unpacked_path_segments.length(),
    expected.unpacked_path_segments.length(),
  )
  assert_eq(actual.leg_endpoints.length(), expected.leg_endpoints.length())
  assert_eq(
    actual.source_traversed_in_reverse,
    expected.source_traversed_in_reverse,
  )
  assert_eq(
    actual.target_traversed_in_reverse,
    expected.target_traversed_in_reverse,
  )
  for leg_index in 0..<expected.unpacked_path_segments.length() {
    let actual_leg = actual.unpacked_path_segments[leg_index]
    let expected_leg = expected.unpacked_path_segments[leg_index]
    assert_eq(actual_leg.length(), expected_leg.length())
    for step_index in 0..<expected_leg.length() {
      mld_assert_path_data_equal(
        actual_leg[step_index],
        expected_leg[step_index],
      )
    }
    let actual_endpoints = actual.leg_endpoints[leg_index]
    let expected_endpoints = expected.leg_endpoints[leg_index]
    assert_true(
      actual_endpoints.source_phantom == expected_endpoints.source_phantom,
    )
    assert_true(
      actual_endpoints.target_phantom == expected_endpoints.target_phantom,
    )
  }
}

///|
test "MLD expands a clique arc, reuses its cached path, and accumulates distance" {
  let path = "src/routing/.mld-search-\{@sys.shm_process_id()}.leaf"
  let file = @sys.fileio_open(path, true, true, true, false, false)
  defer (ignore(@sys.fileio_remove(path)) catch { _ => () })
  let leaf = @io.Bytewise::to_bytes([0x80000000U, 0x7fffffffU, 0U, 1U, 0x8000U])
  let written = @sys.fileio_write(file, leaf, leaf.length().to_int64())
  @sys.fileio_close(file)
  assert_eq(written, leaf.length().to_int64())

  let properties = @model.ProfileProperties::new()
  properties.set_excludable_classes(0, 0)
  properties.set_excludable_classes(1, 1)
  let tree_node : @ds.TreeNode = {
    minimum_bounding_rectangle: @geo.RectangleInt2D::new(
      @geo.FixedLongitude(0),
      @geo.FixedLongitude(10_000),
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
  let annotation : @model.NodeBasedEdgeAnnotation = {
    string_view_id: @base.EMPTY_STRINGVIEWID,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_INACCESSIBLE,
    is_left_hand_driving: false,
  }
  // 0 -> 1 -> 2 -> 3 -> 4 -> 5. Nodes 1 through 3 are in one level-one
  // cell between the endpoint cells. Its sole clique arc is 1 -> 3.
  let levels = FixedArray::make(272, b'\x00')
  levels.unsafe_write_uint32_le(0, 2U)
  levels.unsafe_write_uint64_le(24, 3UL)
  levels[144] = 1
  levels[145] = 1
  let cells = FixedArray::make(96, b'\x00')
  cells.unsafe_write_uint32_le(56, 1U)
  cells.unsafe_write_uint32_le(60, 1U)

  let blocks = [
    mld_test_block("/common/properties", [properties]),
    mld_test_block("/mld/connectivity_checksum", [0U]),
    (
      "/common/nbn_data/coordinates",
      2UL,
      @io.Bytewise::to_bytes([0U, 0U, 10_000U, 0U]),
    ),
    mld_test_block("/common/nbn_data/osm_node_ids/packed", [0UL, 0UL]),
    ("/common/rtree/search_tree", 1UL, tree_node.to_bytes()),
    mld_test_block("/common/rtree/search_tree_level_starts", [0UL, 1UL]),
    (
      "/common/rtree/file_index_path",
      path.length().to_uint64(),
      Bytes::from_array([ for ch in path => ch.to_int().to_byte() ]),
    ),
    mld_test_block(
      "/common/ebg_node_data/nodes",
      [
        for node_id in 0U..<6U => {
          { ..node, annotation_id: if node_id == 4U { 1 } else { 0 }, }
        }
      ],
    ),
    mld_test_block("/common/ebg_node_data/annotations", [
      annotation,
      { ..annotation, classes: 1, },
    ]),
    mld_test_block("/common/data_sources_names", [@model.Datasources::new()]),
    mld_test_block("/common/segment_data/index", [0U, 20U]),
    mld_test_block("/common/segment_data/nodes", Array::make(20, 0U)),
    mld_test_block(
      "/common/segment_data/forward_weights/packed",
      Array::make(8, 0UL),
    ),
    mld_test_block(
      "/common/segment_data/reverse_weights/packed",
      Array::make(8, 0UL),
    ),
    mld_test_block(
      "/common/segment_data/forward_durations/packed",
      Array::make(8, 0UL),
    ),
    mld_test_block(
      "/common/segment_data/reverse_durations/packed",
      Array::make(8, 0UL),
    ),
    mld_test_block(
      "/common/segment_data/forward_data_sources",
      Array::make(20, (0 : Byte)),
    ),
    mld_test_block(
      "/common/segment_data/reverse_data_sources",
      Array::make(20, (0 : Byte)),
    ),
    mld_test_block("/common/turn_penalty/weight", [(0 : Int16), -2, 0, 0, 0]),
    mld_test_block(
      "/common/turn_penalty/duration",
      Array::make(10, (0 : Int16)),
    ),
    ("/mld/multilevelpartition/level_data", 1UL, Bytes::from_array(levels[:])),
    mld_test_block("/mld/multilevelpartition/partition", [
      0UL, 1UL, 1UL, 1UL, 2UL, 2UL,
    ]),
    mld_test_block("/mld/cellstorage/source_boundary", [1U]),
    mld_test_block("/mld/cellstorage/destination_boundary", [3U]),
    ("/mld/cellstorage/cells", 3UL, Bytes::from_array(cells[:])),
    mld_test_block("/mld/cellstorage/level_to_cell_offset", [0UL, 3UL]),
    mld_test_block("/mld/metrics/duration/exclude/0/weights", [18]),
    mld_test_block("/mld/metrics/duration/exclude/0/durations", [20]),
    mld_test_block("/mld/metrics/duration/exclude/0/distances", [50.0F]),
    mld_test_block("/mld/metrics/duration/exclude/1/weights", [18]),
    mld_test_block("/mld/metrics/duration/exclude/1/durations", [20]),
    mld_test_block("/mld/metrics/duration/exclude/1/distances", [50.0F]),
    mld_test_block("/mld/multilevelgraph/node_array", [
      0U, 1U, 3U, 5U, 7U, 9U, 10U,
    ]),
    (
      "/mld/multilevelgraph/edge_array",
      10UL,
      @io.Bytewise::to_bytes([
        1U, 0U, 2U, 1U, 0U, 0U, 1U, 1U, 3U, 2U, 2U, 2U, 4U, 3U, 5U, 4U, 3U, 3U, 4U,
        4U,
      ]),
    ),
    (
      "/mld/multilevelgraph/node_to_edge_offset", 13UL, b"\x00\x00\x00\x01\x00\x02\x00\x01\x00\x01\x00\x01\x02",
    ),
    mld_test_block("/mld/multilevelgraph/node_weights", Array::make(6, 10)),
    mld_test_block("/mld/multilevelgraph/node_durations", Array::make(6, 10)),
    mld_test_block("/mld/multilevelgraph/node_distances", [
      10.0F, 20.0F, 30.0F, 40.0F, 50.0F, 60.0F,
    ]),
    (
      "/mld/multilevelgraph/is_forward_edge",
      10UL,
      @io.Bytewise::to_bytes(0x0d3UL),
    ),
    (
      "/mld/multilevelgraph/is_backward_edge",
      10UL,
      @io.Bytewise::to_bytes(0x32cUL),
    ),
  ]
  for
    name in [
      "/common/timestamp", "/common/maneuver_overrides/overrides", "/common/maneuver_overrides/node_sequences",
      "/mld/multilevelpartition/cell_to_children",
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
  let allocator : MLDSearchTestAllocator = { index, }
  let facade = @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
    allocator, "duration", 0,
  )

  let source = @engine_types.PhantomNode::new()
  source.forward_segment_id = @base.SegmentID::new(0, true)
  source.is_valid_forward_source = true
  source.forward_weight = @base.to_alias(2)
  source.forward_distance = @base.to_alias(2.0F)
  let target = @engine_types.PhantomNode::new()
  target.forward_segment_id = @base.SegmentID::new(5, true)
  target.is_valid_forward_target = true
  target.forward_weight = @base.to_alias(3)
  target.forward_distance = @base.to_alias(3.0F)
  let endpoints : @engine_types.PhantomEndpoints = {
    source_phantom: source,
    target_phantom: target,
  }
  let engine = @engine_types.MLDSearchEngineData::new()
  // Allow the small fixture to retain a full cached path.
  let cache : @engine_types.MLDUnpackingCache = @ds.BrowseResistantCache::new(
    4096,
    4096,
    _ => 1,
  )
  engine.unpacking_cache = Some(cache)
  engine.initialize_or_clear_first_thread_local_storage(6, 3)
  let forward = engine.forward_heap_1.unwrap()
  let reverse = engine.reverse_heap_1.unwrap()
  for cache_hit in [false, true] {
    forward.clear()
    reverse.clear()
    @routing.insert_nodes_in_heaps(forward, reverse, endpoints)
    let route = @routing.search_mld(
      engine,
      facade,
      forward,
      reverse,
      [],
      @base.invalid_edge_weight,
      Endpoints(endpoints),
    )
    assert_eq(route.weight.value(), 49)
    assert_eq(route.nodes, [0U, 1U, 2U, 3U, 4U, 5U])
    assert_eq(route.edges, [0U, 1U, 4U, 6U, 7U])
    // A cold search reseeds both heaps to expand the clique arc.
    assert_eq(forward.was_inserted(0U), cache_hit)
    assert_eq(reverse.was_inserted(5U), cache_hit)
    let key : @engine_types.MLDUnpackingCacheKey = {
      source: 1,
      target: 3,
      level: 0,
      cell_id: 1,
    }
    guard cache.get(key) is Some(cached) else {
      fail("missing clique arc in cache")
    }
    assert_eq(cached.nodes, [1U, 2U, 3U])
  }
  let source_a = mld_search_test_phantom(1, true, false)
  let source_b = mld_search_test_phantom(2, true, false)
  let via = mld_search_test_phantom(3, true, true)
  let destination = mld_search_test_phantom(5, false, true)
  let waypoints : Array[@engine_types.PhantomNodeCandidates] = [
    [source_a, source_b],
    [via],
    [destination],
  ]
  let merged = @routing.shortest_path_search_mld(
    engine,
    facade,
    waypoints[:],
    Some(true),
  )
  let mut first_leg = @engine_types.InternalRouteResult::new()
  for source_candidate in waypoints[0] {
    let candidate = @routing.direct_shortest_path_search_mld(engine, facade, {
      source_phantoms: [source_candidate],
      target_phantoms: [via],
    })
    if candidate.is_valid() &&
      (
        !first_leg.is_valid() ||
        candidate.shortest_path_weight < first_leg.shortest_path_weight
      ) {
      first_leg = candidate
    }
  }
  let second_leg = @routing.direct_shortest_path_search_mld(engine, facade, {
    source_phantoms: [via],
    target_phantoms: [destination],
  })
  let oracle = @engine_types.InternalRouteResult::new()
  oracle.shortest_path_weight = first_leg.shortest_path_weight +
    second_leg.shortest_path_weight
  for leg in first_leg.unpacked_path_segments {
    oracle.unpacked_path_segments.push(leg)
  }
  for endpoints in first_leg.leg_endpoints {
    oracle.leg_endpoints.push(endpoints)
  }
  for reverse in first_leg.source_traversed_in_reverse {
    oracle.source_traversed_in_reverse.push(reverse)
  }
  for reverse in first_leg.target_traversed_in_reverse {
    oracle.target_traversed_in_reverse.push(reverse)
  }
  for leg in second_leg.unpacked_path_segments {
    oracle.unpacked_path_segments.push(leg)
  }
  for endpoints in second_leg.leg_endpoints {
    oracle.leg_endpoints.push(endpoints)
  }
  for reverse in second_leg.source_traversed_in_reverse {
    oracle.source_traversed_in_reverse.push(reverse)
  }
  for reverse in second_leg.target_traversed_in_reverse {
    oracle.target_traversed_in_reverse.push(reverse)
  }
  assert_true(merged.is_valid())
  mld_assert_route_equal(merged, oracle)
  let default_continue = @routing.shortest_path_search_mld(
    engine,
    facade,
    waypoints[:],
    None,
  )
  mld_assert_route_equal(default_continue, oracle)
  let allow_uturn = @routing.shortest_path_search_mld(
    engine,
    facade,
    waypoints[:],
    Some(false),
  )
  mld_assert_route_equal(allow_uturn, oracle)
  let tied_source = { ..source_b, forward_weight: @base.to_alias(-8), }
  let tie_waypoints : Array[@engine_types.PhantomNodeCandidates] = [
    [source_a, tied_source],
    [via],
  ]
  let tie_actual = @routing.shortest_path_search_mld(
    engine,
    facade,
    tie_waypoints[:],
    Some(true),
  )
  let first_tie = @routing.direct_shortest_path_search_mld(engine, facade, {
    source_phantoms: [source_a],
    target_phantoms: [via],
  })
  let second_tie = @routing.direct_shortest_path_search_mld(engine, facade, {
    source_phantoms: [tied_source],
    target_phantoms: [via],
  })
  assert_eq(
    first_tie.shortest_path_weight.value(),
    second_tie.shortest_path_weight.value(),
  )
  let tie_oracle = if first_tie.unpacked_path_segments[0].length() <=
    second_tie.unpacked_path_segments[0].length() {
    first_tie
  } else {
    second_tie
  }
  assert_eq(
    tie_actual.leg_endpoints[0].source_phantom.forward_segment_id.id,
    tied_source.forward_segment_id.id,
  )
  mld_assert_route_equal(tie_actual, tie_oracle)
  let other_cell_source = mld_search_test_phantom(0, true, false)
  let partition_waypoints : Array[@engine_types.PhantomNodeCandidates] = [
    [other_cell_source, source_a],
    [via],
  ]
  let partition_actual = @routing.shortest_path_search_mld(
    engine,
    facade,
    partition_waypoints[:],
    Some(true),
  )
  let partition_first = @routing.direct_shortest_path_search_mld(
    engine,
    facade,
    { source_phantoms: [other_cell_source], target_phantoms: [via], },
  )
  let partition_second = @routing.direct_shortest_path_search_mld(
    engine,
    facade,
    { source_phantoms: [source_a], target_phantoms: [via], },
  )
  let partition_oracle = if partition_first.is_valid() &&
    (
      !partition_second.is_valid() ||
      partition_first.shortest_path_weight <
      partition_second.shortest_path_weight
    ) {
    partition_first
  } else {
    partition_second
  }
  assert_true(partition_actual.is_valid())
  mld_assert_route_equal(partition_actual, partition_oracle)
  let unreachable_source = mld_search_test_phantom(5, true, false)
  let unreachable_target = mld_search_test_phantom(0, false, true)
  let unreachable_waypoints : Array[@engine_types.PhantomNodeCandidates] = [
    [unreachable_source],
    [unreachable_target],
  ]
  let no_route = @routing.shortest_path_search_mld(
    engine,
    facade,
    unreachable_waypoints[:],
    Some(true),
  )
  let unreachable_oracle = @routing.direct_shortest_path_search_mld(
    engine,
    facade,
    {
      source_phantoms: [unreachable_source],
      target_phantoms: [unreachable_target],
    },
  )
  assert_false(no_route.is_valid())
  assert_false(unreachable_oracle.is_valid())
  let excluded_facade = @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
    allocator, "duration", 1,
  )
  assert_true(
    @engine_datafacade.BaseDataFacade::exclude_node(excluded_facade, 4U),
  )
  let excluded_engine = @engine_types.MLDSearchEngineData::new()
  let excluded_source = mld_search_test_phantom(0, true, false)
  let excluded_target = mld_search_test_phantom(5, false, true)
  let excluded_waypoints : Array[@engine_types.PhantomNodeCandidates] = [
    [excluded_source],
    [excluded_target],
  ]
  let excluded_route = @routing.shortest_path_search_mld(
    excluded_engine,
    excluded_facade,
    excluded_waypoints[:],
    Some(true),
  )
  let excluded_oracle = @routing.direct_shortest_path_search_mld(
    excluded_engine,
    excluded_facade,
    { source_phantoms: [excluded_source], target_phantoms: [excluded_target], },
  )
  assert_false(excluded_route.is_valid())
  assert_false(excluded_oracle.is_valid())
  let map_forward : @ds.UnorderedMapStorage[@base.NodeID] = @ds.UnorderedMapStorage::new(
    0,
  )
  let map_reverse : @ds.UnorderedMapStorage[@base.NodeID] = @ds.UnorderedMapStorage::new(
    0,
  )
  let map_forward_heap : @engine_types.MLDQueryHeap = @ds.QueryHeap::new_with_index_storage({
      peek_index: node => map_forward.peek_index(node),
      set: (node, index) => map_forward.set(node, index),
      clear: () => map_forward.clear(),
    },
  )
  let map_reverse_heap : @engine_types.MLDQueryHeap = @ds.QueryHeap::new_with_index_storage({
      peek_index: node => map_reverse.peek_index(node),
      set: (node, index) => map_reverse.set(node, index),
      clear: () => map_reverse.clear(),
    },
  )
  @routing.insert_nodes_in_heaps(map_forward_heap, map_reverse_heap, endpoints)
  let map_route = @routing.search_mld(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    map_forward_heap,
    map_reverse_heap,
    [],
    @base.invalid_edge_weight,
    Endpoints(endpoints),
  )
  assert_eq(map_route.weight.value(), 49)
  assert_eq(map_route.nodes, [0U, 1U, 2U, 3U, 4U, 5U])
  assert_eq(map_route.edges, [0U, 1U, 4U, 6U, 7U])
  engine.unpacking_cache = None
  let route_samples : Array[Double] = []
  let mut route_fingerprint = 0UL
  for _ in 0..<5 {
    let start = @bench.monotonic_clock_start()
    let mut fingerprint = 14695981039346656037UL
    for _ in 0..<512 {
      forward.clear()
      reverse.clear()
      @routing.insert_nodes_in_heaps(forward, reverse, endpoints)
      let route = @routing.search_mld(
        engine,
        facade,
        forward,
        reverse,
        [],
        @base.invalid_edge_weight,
        Endpoints(endpoints),
      )
      fingerprint = (fingerprint ^ route.weight.value().to_uint64()) *
        1099511628211UL
      for node in route.nodes {
        fingerprint = (fingerprint ^ node.to_uint64()) * 1099511628211UL
      }
    }
    route_samples.push(@bench.monotonic_clock_end(start) / 512.0)
    if route_fingerprint == 0UL {
      route_fingerprint = fingerprint
    } else {
      assert_eq(fingerprint, route_fingerprint)
    }
  }
  route_samples.sort()
  println(
    "MLD fixture route median: \{route_samples[2]} us/request; fingerprint \{route_fingerprint}",
  )
  assert_eq(
    @routing.get_network_distance_mld(
      engine, facade, forward, reverse, source, target,
    ),
    151.0,
  )
  source.approach_distance = @base.to_alias(4.0F)
  target.approach_distance = @base.to_alias(7.0F)
  let forward : @engine_types.MapMatchingQueryHeap = @ds.QueryHeap::new(6)
  let reverse : @engine_types.MapMatchingQueryHeap = @ds.QueryHeap::new(6)
  assert_eq(
    @routing.get_network_distance_mld_map_matching(
      engine, facade, forward, reverse, source, target,
    ),
    162.0,
  )
  assert_eq(
    @routing.get_network_distance_mld_map_matching(
      engine,
      facade,
      forward,
      reverse,
      source,
      target,
      weight_upper_bound=@base.to_alias(49),
    ),
    1.7976931348623157e308,
  )
}
