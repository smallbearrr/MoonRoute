// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/engine/offline_facade.cpp

///|
test "unit_tests/engine/offline_facade.cpp::offline_facade/facade_uncompressed_methods" {
  let weights : @model.SegmentWeightVector = @ds.PackedVector::new(
    width=@base.SEGMENT_WEIGHT_BITS,
  )
  let durations : @model.SegmentDurationVector = @ds.PackedVector::new(
    width=@base.SEGMENT_DURATION_BITS,
  )
  let segments = @model.SegmentDataContainerImpl::new(
    [0U, 1U],
    [0U],
    weights,
    weights,
    durations,
    durations,
    [],
    [],
  )
  assert_eq(segments.get_forward_geometry(0).length(), 1)
  assert_eq(segments.get_reverse_geometry(0).length(), 1)
  assert_eq(segments.get_forward_weights(0).length(), 0)
  assert_eq(segments.get_reverse_weights(0).length(), 0)
  assert_eq(segments.get_forward_durations(0).length(), 0)
  assert_eq(segments.get_reverse_durations(0).length(), 0)
  assert_eq(segments.get_forward_datasources(0).length(), 0)
  assert_eq(segments.get_reverse_datasources(0).length(), 0)
}

///|
fn offline_facade_test_facade(
  duration_penalties~ : Array[Int16] = [],
) -> (
  @engine_datafacade.ContiguousInternalMemoryDataFacade[
    @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
  ],
  MLDSearchTestAllocator,
  Int32,
  Int64,
  String,
) raise {
  let path = "src/routing/.mld-search-\{@sys.shm_process_id()}.leaf"
  let file = @sys.fileio_open(path, true, true, true, false, false)
  let leaf = @io.Bytewise::to_bytes([0x80000000U, 0x7fffffffU, 0U, 1U, 0x8000U])
  let written = @sys.fileio_write(file, leaf, leaf.length().to_int64())
  @sys.fileio_close(file)
  assert_eq(written, leaf.length().to_int64())

  let properties = @model.ProfileProperties::new()
  properties.set_excludable_classes(0, 0)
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
    mld_test_block("/common/ebg_node_data/nodes", Array::make(6, node)),
    mld_test_block("/common/ebg_node_data/annotations", [annotation]),
    mld_test_block("/common/data_sources_names", [@model.Datasources::new()]),
    mld_test_block("/common/turn_penalty/weight", [(0 : Int16), -2, 0, 0, 0]),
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
      "/common/timestamp", "/common/segment_data/index", "/common/segment_data/nodes",
      "/common/segment_data/forward_weights/packed", "/common/segment_data/reverse_weights/packed",
      "/common/segment_data/forward_durations/packed", "/common/segment_data/reverse_durations/packed",
      "/common/segment_data/forward_data_sources", "/common/segment_data/reverse_data_sources",
      "/common/maneuver_overrides/overrides", "/common/maneuver_overrides/node_sequences",
      "/mld/multilevelpartition/cell_to_children",
    ] {
    blocks.push((name, 0UL, b""))
  }
  blocks.push(
    mld_test_block("/common/turn_penalty/duration", duration_penalties),
  )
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
  let address = @sys.sysv_shmat(segment, false)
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
  (facade, allocator, segment, address, path)
}

///|
test "unit_tests/engine/offline_facade.cpp::offline_facade/insert_or_update_skips_removed_nodes" {
  let heap : @engine_types.MLDQueryHeap = @ds.QueryHeap::new(4)
  let initial_data = @engine_types.MultiLayerDijkstraHeapData::new(
    @base.SPECIAL_NODEID,
    false,
  )
  let updated_data = @engine_types.MultiLayerDijkstraHeapData::new(1, true)
  heap.insert(1, @base.to_alias(10), initial_data)
  assert_eq(heap.delete_min(), 1U)
  assert_true(heap.was_removed(1))
  @routing.insert_or_update(heap, 1, @base.to_alias(5), updated_data)
  assert_true(heap.was_removed(1))
  assert_eq(@base.from_alias(heap.get_key(1)), 10)
  let entry = heap.get_heap_node_if_was_inserted(1).unwrap()
  assert_eq(entry.data.parent, @base.SPECIAL_NODEID)
  assert_false(entry.data.from_clique_arc)
}

///|
test "unit_tests/engine/offline_facade.cpp::offline_facade/shortest_path" {
  let (facade, allocator, segment, address, path) = offline_facade_test_facade()
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  defer (ignore(@sys.sysv_shm_remove(segment)) catch { _ => () })
  defer (ignore(@sys.fileio_remove(path)) catch { _ => () })
  ignore(allocator)

  let waypoints : Array[@engine_types.PhantomNodeCandidates] = [
    [@engine_types.PhantomNode::new()],
    [@engine_types.PhantomNode::new()],
  ]
  let route = @routing.shortest_path_search_mld(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    waypoints[:],
    Some(false),
  )
  assert_eq(
    route.shortest_path_weight.value(),
    @base.invalid_edge_weight.value(),
  )
  let alternatives = @routing.alternative_path_search_mld(
    @engine_types.MLDSearchEngineData::new(),
    facade,
    {
      source_phantoms: [@engine_types.PhantomNode::new()],
      target_phantoms: [@engine_types.PhantomNode::new()],
    },
    2U,
  )
  assert_eq(alternatives.routes.length(), 1)
  assert_false(alternatives.routes[0].is_valid())
}
