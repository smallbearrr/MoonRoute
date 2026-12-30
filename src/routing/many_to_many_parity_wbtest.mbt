// MoonRoute infrastructure, no OSRM source.

///|
priv struct MLDTableTestAllocator {
  index : @io.SharedDataIndex
}

///|
impl @engine_datafacade.ContiguousBlockAllocator for MLDTableTestAllocator with fn get_index(
  self,
) {
  self.index
}

///|
fn[T : @io.Bytewise] mld_table_test_block(
  name : String,
  entries : Array[T],
) -> (String, UInt64, Bytes) {
  (name, entries.length().to_uint64(), @io.Bytewise::to_bytes(entries))
}

///|
fn mld_table_test_facade(
  ring_size~ : Int32 = 0,
  isolated_nodes~ : Int32 = 0,
  excluded? : UInt32,
  block_overrides~ : Array[(String, UInt64, Bytes)] = [],
) -> @engine_datafacade.ContiguousInternalMemoryDataFacade[
  @engine_datafacade.ContiguousInternalMemoryMLDAlgorithmDataFacade,
] raise {
  let path = ".mld-table-\{@sys.shm_process_id()}.leaf"
  let file = @sys.fileio_open(path, true, true, true, false, false)
  defer ignore(@sys.fileio_remove(path))
  let leaf_words : Array[UInt32] = []
  for node in 0U..<6U {
    leaf_words.append([
      0x80000000U | node,
      @base.SPECIAL_SEGMENTID,
      node,
      node + 1,
      0x8000U,
    ])
  }
  let leaf = @io.Bytewise::to_bytes(leaf_words)
  let written = @sys.fileio_write(file, leaf, leaf.length().to_int64())
  @sys.fileio_close(file)
  assert_eq(written, leaf.length().to_int64())

  let properties = @model.ProfileProperties::new()
  properties.set_excludable_classes(0, if excluded is Some(_) { 1 } else { 0 })
  let tree_node : @ds.TreeNode = {
    minimum_bounding_rectangle: @geo.RectangleInt2D::new(
      @geo.FixedLongitude(0),
      @geo.FixedLongitude(6_000),
      @geo.FixedLatitude(0),
      @geo.FixedLatitude(0),
    ),
  }
  let road_size = 6 + isolated_nodes
  let nodes : Array[@model.EdgeBasedNode] = [
    for id in 0U..<ring_size.max(road_size).reinterpret_as_uint() => {
      {
        geometry_id: @base.GeometryID::new(id % 6, true),
        component_id: { id: 1, is_tiny: false, },
        annotation_id: if excluded == Some(id) {
          1
        } else {
          0
        },
        segregated: false,
      }
    }
  ]
  let annotation : @model.NodeBasedEdgeAnnotation = {
    string_view_id: @base.EMPTY_STRINGVIEWID,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_DRIVING,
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
  let coordinates = FixedArray::make(7 * 8, b'\x00')
  for index in 0..<7 {
    coordinates.unsafe_write_uint32_le(
      index * 8,
      (1000 * index).reinterpret_as_uint(),
    )
  }
  // Each packed range includes one padding value. All twelve entries are 10.
  let packed_metrics = FixedArray::make(40, b'\x00')
  for index in 0..<12 {
    let bit = index * 22
    packed_metrics[bit / 8] = packed_metrics[bit / 8] |
      (10 << (bit % 8)).to_byte()
    packed_metrics[bit / 8 + 1] = packed_metrics[bit / 8 + 1] |
      (10 >> (8 - bit % 8)).to_byte()
  }
  let packed_metrics = Bytes::from_array(packed_metrics[:])

  // Extra nodes have no edges and share the final cell of the road.
  let partition = [0UL, 1UL, 1UL, 1UL, 2UL, 2UL]
  partition.resize(road_size, 2UL)
  let first_edges = [0U, 1U, 3U, 5U, 7U, 9U, 10U]
  first_edges.resize(road_size + 1, 10U)
  let blocks = [
    mld_table_test_block("/common/properties", [properties]),
    mld_table_test_block("/mld/connectivity_checksum", [0U]),
    ("/common/nbn_data/coordinates", 7UL, Bytes::from_array(coordinates[:])),
    mld_table_test_block(
      "/common/nbn_data/osm_node_ids/packed",
      Array::make(5, 0UL),
    ),
    ("/common/rtree/search_tree", 1UL, tree_node.to_bytes()),
    mld_table_test_block("/common/rtree/search_tree_level_starts", [0UL, 1UL]),
    (
      "/common/rtree/file_index_path",
      path.length().to_uint64(),
      Bytes::from_array([ for ch in path => ch.to_int().to_byte() ]),
    ),
    mld_table_test_block("/common/ebg_node_data/nodes", nodes),
    mld_table_test_block("/common/ebg_node_data/annotations", [
      annotation,
      { ..annotation, classes: 1, },
    ]),
    mld_table_test_block("/common/segment_data/index", [
      0U, 2U, 4U, 6U, 8U, 10U, 12U,
    ]),
    mld_table_test_block(
      "/common/segment_data/forward_data_sources",
      Array::make(12, (0 : Byte)),
    ),
    mld_table_test_block(
      "/common/segment_data/reverse_data_sources",
      Array::make(12, (0 : Byte)),
    ),
    mld_table_test_block("/common/segment_data/nodes", [
      0U, 1U, 1U, 2U, 2U, 3U, 3U, 4U, 4U, 5U, 5U, 6U,
    ]),
    mld_table_test_block("/common/data_sources_names", [
      @model.Datasources::new(),
    ]),
    mld_table_test_block("/common/turn_penalty/weight", [
      (0 : Int16),
      -2,
      0,
      0,
      0,
    ]),
    ("/mld/multilevelpartition/level_data", 1UL, Bytes::from_array(levels[:])),
    mld_table_test_block("/mld/multilevelpartition/partition", partition),
    mld_table_test_block("/mld/cellstorage/source_boundary", [1U]),
    mld_table_test_block("/mld/cellstorage/destination_boundary", [3U]),
    ("/mld/cellstorage/cells", 3UL, Bytes::from_array(cells[:])),
    mld_table_test_block("/mld/cellstorage/level_to_cell_offset", [0UL, 3UL]),
    mld_table_test_block("/mld/metrics/duration/exclude/0/weights", [18]),
    mld_table_test_block("/mld/metrics/duration/exclude/0/durations", [20]),
    mld_table_test_block("/mld/metrics/duration/exclude/0/distances", [222.0F]),
    mld_table_test_block("/mld/multilevelgraph/node_array", first_edges),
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
    mld_table_test_block(
      "/mld/multilevelgraph/node_weights",
      Array::make(road_size, 10),
    ),
    mld_table_test_block(
      "/mld/multilevelgraph/node_durations",
      Array::make(road_size, 10),
    ),
    mld_table_test_block(
      "/mld/multilevelgraph/node_distances",
      Array::make(road_size, 111.0F),
    ),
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
  for
    name in [
      "forward_weights", "reverse_weights", "forward_durations", "reverse_durations",
    ] {
    blocks.push(
      ("/common/segment_data/" + name + "/packed", 5UL, packed_metrics),
    )
  }
  blocks.push(
    mld_table_test_block("/common/turn_penalty/duration", [
      (1 : Int16),
      0,
      0,
      2,
      3,
    ]),
  )
  let blocks = if ring_size > 0 {
    let common = blocks.filter(block => !block.0.has_prefix("/mld/"))
    common.append(mld_ring_blocks(ring_size))
    common
  } else {
    blocks
  }
  let blocks = blocks.filter(block => {
    !block_overrides.any(override => override.0 == block.0)
  })
  blocks.append(block_overrides[:])
  let layout = @io.ContiguousDataLayout::new()
  for (name, count, bytes) in blocks {
    layout.set_block(
      name,
      @io.Block::with_byte_size(count, bytes.length().to_uint64()),
    )
  }
  let address = @sys.mem_alloc_zeroed(
    layout.get_size_of_layout().reinterpret_as_int64(),
  )
  defer @sys.mem_free(address)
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
  let allocator : MLDTableTestAllocator = { index, }
  @engine_datafacade.ContiguousInternalMemoryDataFacade::new_mld(
    allocator, "duration", 0,
  )
}

///|
test "MLD table preserves duration and distance bytes for seeded coordinates" {
  let facade = mld_table_test_facade()
  let mut seed = 0x68bca21dU
  let candidates = [
    for _ in 0..<6 => {
      seed = seed * 1664525U + 1013904223U
      let offset = ((seed >> 8) % 6000U).reinterpret_as_int()
      let coordinate = @geo.Coordinate::new(
        @geo.FixedLongitude(offset),
        @geo.FixedLatitude(0),
      )
      let (nearest, _) = @engine_datafacade.BaseDataFacade::nearest_candidates_with_alternative_from_big_component(
        facade,
        coordinate,
        None,
        None,
        @geo.UNRESTRICTED,
        false,
      )
      nearest
    }
  ]
  let engine = @engine_types.MLDSearchEngineData::new()
  assert_true(engine.many_to_many_heap is None)
  let all = [0, 1, 2, 3, 4, 5]
  let (durations, distances) = many_to_many_search_mld(
    engine, facade, candidates, all, all, true,
  )
  let heap = engine.many_to_many_heap.unwrap()
  assert_true(heap.occupancy() > 0)
  assert_true(candidates.all(candidate => candidate.length() == 1))
  let max_duration = @base.maximal_edge_duration.value()
  let invalid = @base.invalid_edge_distance.value().reinterpret_as_uint()
  // Captured from the same fixture before changing the search.
  assert_eq(durations.map(value => value.value()), [
    0, 21, 8, 4, 61, 58, max_duration, 0, max_duration, max_duration, 40, 37, max_duration,
    13, 0, max_duration, 53, 50, max_duration, 17, 4, 0, 57, 54, max_duration, max_duration,
    max_duration, max_duration, 0, max_duration, max_duration, max_duration, max_duration,
    max_duration, 3, 0,
  ])
  assert_eq(distances.map(value => value.value().reinterpret_as_uint()), [
    0U, 1130452719U, 1120238355U, 1113031607U, 1142571089U, 1142042170U, invalid,
    0U, invalid, invalid, 1136907563U, 1135849725U, invalid, 1123889867U, 0U, invalid,
    1140953327U, 1139998128U, invalid, 1126921730U, 1110667888U, 0U, 1141688342U,
    1141159423U, invalid, invalid, invalid, invalid, 0U, invalid, invalid, invalid,
    invalid, invalid, 1107370352U, 0U,
  ])
  // One start plus six candidates exercises the scan. Repeating the same
  // six columns or rows uses the index without changing the endpoint set.
  let repeated = Array::makei(100, i => i % all.length())
  for
    (sources, targets) in [
      (repeated, repeated),
      ([0], repeated),
      (repeated, [4]),
    ] {
    compare_mld_table("road", facade, candidates, sources, targets)
    let (reference_times, reference_distances) = many_to_many_search_mld(
      engine,
      facade,
      candidates,
      if sources.length() == 1 {
        sources
      } else {
        all
      },
      if targets.length() == 1 {
        targets
      } else {
        all
      },
      true,
    )
    let samples = []
    for _ in 0..<3 {
      let start = @bench.monotonic_clock_start()
      let (times, lengths) = many_to_many_search_mld(
        engine, facade, candidates, sources, targets, true,
      )
      samples.push(@bench.monotonic_clock_end(start))
      let stride = targets.length().min(all.length())
      for row in 0..<sources.length() {
        for col in 0..<targets.length() {
          let actual = row * targets.length() + col
          let expected = row % all.length() * stride + col % all.length()
          assert_eq(times[actual].value(), reference_times[expected].value())
          assert_eq(
            lengths[actual].value().reinterpret_as_uint(),
            reference_distances[expected].value().reinterpret_as_uint(),
          )
        }
      }
    }
    println(
      "MLD road \{sources.length()}x\{targets.length()} us \{samples[0]} \{samples[1]} \{samples[2]}",
    )
  }
  // Use a fresh heap to exercise first-query indexing without direct matches.
  let one_to_many = @engine_types.MLDSearchEngineData::new()
  let (row, _) = many_to_many_search_mld(
    one_to_many,
    facade,
    candidates,
    [0],
    [1, 4],
    false,
  )
  assert_eq(row.map(value => value.value()), [21, 61])
  let many_to_one = @engine_types.MLDSearchEngineData::new()
  let (column, _) = many_to_many_search_mld(
    many_to_one,
    facade,
    candidates,
    [0, 1],
    [4],
    false,
  )
  assert_eq(column.map(value => value.value()), [61, 40])
  let _ = many_to_many_search_mld(
    engine,
    facade,
    candidates,
    [0, 2],
    [1, 4],
    true,
  )
  assert_true(physical_equal(engine.many_to_many_heap.unwrap(), heap))
}
