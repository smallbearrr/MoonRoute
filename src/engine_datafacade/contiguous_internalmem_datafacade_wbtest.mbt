// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/datafacade/contiguous_internalmem_datafacade.hpp

///|
struct FacadeTestAllocator {
  index : @io.SharedDataIndex
  cache : FacadeDataCache
}

///|
impl ContiguousBlockAllocator for FacadeTestAllocator with fn get_index(self) {
  self.index
}

///|
impl ContiguousBlockAllocator for FacadeTestAllocator with fn get_facade_cache(
  self,
) {
  Some(self.cache)
}

///|
test "contiguous facade reads the selected graph and reports disabled datasets" {
  let path = "src/engine_datafacade/.test-facade-\{@sys.shm_process_id()}.leaf"
  let file = @sys.fileio_open(path, true, true, true, false, false)
  defer (ignore(@sys.fileio_remove(path)) catch { _ => () })
  let leaf = @io.Bytewise::to_bytes([0x80000007U, 0x80000008U, 0U, 1U, 0x8003U])
  let written = @sys.fileio_write(file, leaf, leaf.length().to_int64())
  @sys.fileio_close(file)
  assert_eq(written, leaf.length().to_int64())

  let properties = @model.ProfileProperties::new()
  properties.set_weight_name("duration")
  properties.set_excludable_classes(0, 0)
  properties.set_excludable_classes(1, 1)
  let south_west = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let north_east = @geo.Coordinate::new(
    @geo.FixedLongitude(10_000),
    @geo.FixedLatitude(0),
  )
  let tree_node : @ds.TreeNode = {
    minimum_bounding_rectangle: @geo.RectangleInt2D::new(
      south_west.lon,
      north_east.lon,
      south_west.lat,
      north_east.lat,
    ),
  }
  let level_data = FixedArray::make(272, b'\x00')
  level_data.unsafe_write_uint32_le(0, 1U)
  let blocks : Array[(String, UInt64, Bytes)] = [
    ("/common/properties", 1UL, @io.Bytewise::to_bytes(properties)),
    ("/mld/connectivity_checksum", 1UL, @io.Bytewise::to_bytes(23U)),
    ("/ch/connectivity_checksum", 1UL, @io.Bytewise::to_bytes(42U)),
    ("/common/timestamp", 4UL, b"2026"),
    (
      "/common/nbn_data/coordinates",
      2UL,
      @io.Bytewise::to_bytes([0U, 0U, 10_000U, 0U]),
    ),
    (
      "/common/nbn_data/osm_node_ids/packed",
      2UL,
      @io.Bytewise::to_bytes([0UL, 0UL]),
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
      "/common/data_sources_names",
      1UL,
      @io.Bytewise::to_bytes(@model.Datasources::new()),
    ),
    (
      "/ch/metrics/duration/contracted_graph/node_array",
      3UL,
      @io.Bytewise::to_bytes([0U, 1U, 1U]),
    ),
    (
      "/ch/metrics/duration/contracted_graph/edge_array",
      1UL,
      @io.Bytewise::to_bytes([1U, 5U, 7U, 0x40000009U, 0U]),
    ),
    (
      "/ch/metrics/duration/exclude/0/edge_filter",
      1UL,
      @io.Bytewise::to_bytes(1UL),
    ),
    (
      "/ch/metrics/duration/exclude/1/edge_filter",
      1UL,
      @io.Bytewise::to_bytes(0UL),
    ),
    (
      "/mld/multilevelpartition/level_data",
      1UL,
      Bytes::from_array(level_data[:]),
    ),
    (
      "/mld/multilevelpartition/partition",
      2UL,
      @io.Bytewise::to_bytes([0UL, 0UL]),
    ),
    (
      "/mld/multilevelgraph/node_array",
      3UL,
      @io.Bytewise::to_bytes([0U, 1U, 1U]),
    ),
    ("/mld/multilevelgraph/edge_array", 1UL, @io.Bytewise::to_bytes([1U, 5U])),
    ("/mld/multilevelgraph/node_to_edge_offset", 3UL, b"\x00\x00\x01"),
    ("/mld/multilevelgraph/node_weights", 2UL, @io.Bytewise::to_bytes([7, 9])),
    (
      "/mld/multilevelgraph/node_durations",
      2UL,
      @io.Bytewise::to_bytes([11, 13]),
    ),
    (
      "/mld/multilevelgraph/node_distances",
      2UL,
      @io.Bytewise::to_bytes([1.5F, 2.5F]),
    ),
    ("/mld/multilevelgraph/is_forward_edge", 1UL, @io.Bytewise::to_bytes(1UL)),
    ("/mld/multilevelgraph/is_backward_edge", 1UL, @io.Bytewise::to_bytes(0UL)),
    ("/mld/metrics/duration/exclude/0/weights", 1UL, @io.Bytewise::to_bytes(19)),
  ]
  for
    name in [
      "/common/ebg_node_data/nodes", "/common/ebg_node_data/annotations", "/common/turn_penalty/weight",
      "/common/turn_penalty/duration", "/common/segment_data/index", "/common/segment_data/nodes",
      "/common/segment_data/forward_weights/packed", "/common/segment_data/reverse_weights/packed",
      "/common/segment_data/forward_durations/packed", "/common/segment_data/reverse_durations/packed",
      "/common/segment_data/forward_data_sources", "/common/segment_data/reverse_data_sources",
      "/common/maneuver_overrides/overrides", "/common/maneuver_overrides/node_sequences",
      "/mld/multilevelpartition/cell_to_children", "/mld/cellstorage/source_boundary",
      "/mld/cellstorage/destination_boundary", "/mld/cellstorage/cells", "/mld/cellstorage/level_to_cell_offset",
      "/mld/metrics/duration/exclude/0/durations", "/mld/metrics/duration/exclude/0/distances",
      "/mld/metrics/duration/exclude/1/durations", "/mld/metrics/duration/exclude/1/distances",
    ] {
    blocks.push((name, 0UL, b""))
  }
  blocks.push(
    ("/mld/metrics/duration/exclude/1/weights", 1UL, @io.Bytewise::to_bytes(29)),
  )
  let layout = @io.ContiguousDataLayout::new()
  for block in blocks {
    let (name, count, bytes) = block
    layout.set_block(
      name,
      @io.Block::with_byte_size(count, bytes.length().to_uint64()),
    )
  }
  let shmid = @sys.sysv_shmget(
    0,
    layout.get_size_of_layout().reinterpret_as_int64(),
    true,
  )
  defer (ignore(@sys.sysv_shm_remove(shmid)) catch { _ => () })
  let address = @sys.sysv_shmat(shmid, false)
  defer (@sys.sysv_shmdt(address) catch { _ => () })
  let index = @io.SharedDataIndex::new([
    { memory_ptr: address.reinterpret_as_uint64(), layout, },
  ])
  for block in blocks {
    let (name, _, bytes) = block
    if !bytes.is_empty() {
      let block_address = index.get_block_ptr(name).reinterpret_as_int64()
      @sys.shm_write(block_address, 0, bytes, bytes.length())
    }
  }

  let allocator = FacadeTestAllocator::{ index, cache: FacadeDataCache::new(), }
  let facade = ContiguousInternalMemoryDataFacade::new_ch(
    allocator, "duration", 0,
  )
  let common : &BaseDataFacade = facade
  let base : &BaseDataFacade = facade.base
  assert_eq(common.get_check_sum(), 23U)
  assert_eq(base.get_timestamp(), "2026")
  assert_eq(common.get_coordinate_of_node(1), north_east)
  assert_eq(AlgorithmDataFacade::get_number_of_nodes(facade), 2U)
  assert_eq(AlgorithmDataFacade::get_out_degree(facade, 0), 1U)
  assert_eq(
    CHAlgorithmDataFacade::find_edge_indicate_if_reverse(facade, 1, 0),
    (0U, true),
  )
  assert_eq(CHAlgorithmDataFacade::get_edge_data(facade, 0).turn_id, 5U)
  let excluded = ContiguousInternalMemoryDataFacade::new_ch(
    allocator, "duration", 1,
  )
  assert_true(physical_equal(facade.base.data, excluded.base.data))
  assert_true(
    physical_equal(
      facade.algorithm.graph.topology,
      excluded.algorithm.graph.topology,
    ),
  )
  assert_eq(excluded.base.exclude_mask, 1)
  assert_eq(AlgorithmDataFacade::get_out_degree(excluded, 0), 0U)
  assert_eq(AlgorithmDataFacade::get_out_degree(facade, 0), 1U)
  let edge = CHAlgorithmDataFacade::get_edge_data(facade, 0)
  edge.turn_id = 7U
  assert_eq(CHAlgorithmDataFacade::get_edge_data(facade, 0).turn_id, 5U)

  let mld = ContiguousInternalMemoryDataFacade::new_mld(
    allocator, "duration", 0,
  )
  let mld_graph : &MLDAlgorithmDataFacade = mld
  let mld_common : &BaseDataFacade = mld
  assert_eq(mld_common.get_check_sum(), 23U)
  assert_eq(AlgorithmDataFacade::get_number_of_nodes(mld_graph), 2U)
  assert_eq(AlgorithmDataFacade::get_out_degree(mld_graph, 0), 1U)
  assert_eq(mld_graph.find_edge(0, 1), 0U)
  assert_eq(mld_graph.get_node_weight(0).value(), 7)
  assert_eq(mld_graph.get_node_duration(0).value(), 11)
  assert_eq(mld_graph.get_node_distance(1).value(), 2.5F)
  assert_true(mld_graph.is_forward_edge(0))
  assert_false(mld_graph.is_backward_edge(0))
  assert_eq(mld_graph.get_border_edge_range(0, 0).size(), 1)
  assert_eq(mld_graph.get_multi_level_partition().get_number_of_levels(), 1)
  assert_eq(mld_graph.get_cell_metric().weights[0].value(), 19)
  let mld_excluded = ContiguousInternalMemoryDataFacade::new_mld(
    allocator, "duration", 1,
  )
  assert_true(physical_equal(mld.base.data, mld_excluded.base.data))
  assert_true(physical_equal(mld.algorithm.graph, mld_excluded.algorithm.graph))
  assert_true(
    physical_equal(
      mld.algorithm.cell_storage,
      mld_excluded.algorithm.cell_storage,
    ),
  )
  assert_true(
    physical_equal(mld.algorithm.partition, mld_excluded.algorithm.partition),
  )
  assert_eq(mld_excluded.algorithm.get_cell_metric().weights[0].value(), 29)
  assert_eq(mld_graph.get_cell_metric().weights[0].value(), 19)

  let edges = common.get_edges_in_box(south_west, north_east)
  assert_eq(edges.length(), 1)
  assert_eq(edges[0].forward_segment_id.id, 7U)
  assert_eq(edges[0].reverse_segment_id.id, 8U)
  assert_eq(edges[0].fwd_segment_position, 3)
  assert_true(edges[0].is_startpoint)
  assert_true(common.get_open_areas_at(south_west).is_empty())

  try {
    ignore(common.get_entry_class(0))
    fail("expected disabled entry classes")
  } catch {
    @base.DisabledDatasetException::DisabledDatasetException(dataset) =>
      assert_eq(dataset, DATASET_ENTRY_CLASS)
    error => raise error
  }
  try {
    ignore(common.get_turn_description(@base.INVALID_LANE_DESCRIPTIONID))
    fail("expected disabled turn lanes")
  } catch {
    @base.DisabledDatasetException::DisabledDatasetException(dataset) =>
      assert_eq(dataset, DATASET_TURN_LANE_DATA)
    error => raise error
  }
  try {
    ignore(common.get_lane_data(0))
    fail("expected disabled turn data")
  } catch {
    @base.DisabledDatasetException::DisabledDatasetException(dataset) =>
      assert_eq(dataset, DATASET_TURN_DATA)
    error => raise error
  }
  try {
    ignore(common.get_bearing_class(0))
    fail("expected disabled intersection bearings")
  } catch {
    @base.DisabledDatasetException::DisabledDatasetException(dataset) =>
      assert_eq(dataset, DATASET_INTERSECTION_BEARINGS)
    error => raise error
  }
  try {
    ignore(common.get_name_for_id(@base.EMPTY_STRINGVIEWID))
    fail("expected disabled names")
  } catch {
    @base.DisabledDatasetException::DisabledDatasetException(dataset) =>
      assert_eq(dataset, DATASET_STRING_DATA)
    error => raise error
  }
}
