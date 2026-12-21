// MoonRoute infrastructure, no OSRM source.

///|
fn random_cell_metric_graph(
  node_count : UInt32,
) -> Array[@mld_data.DynamicEdgeBasedGraphEdge] {
  let random = @random.Rand::chacha8(seed=b"multilevel-cell-customization-v1")
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  let connect = (a, b) => {
    let data = @mld_data.EdgeBasedGraphEdgeData::with_values(
      edges.length().reinterpret_as_uint(),
      @base.to_alias(1 + random.int(limit=100)),
      @base.to_alias(Float::from_int(random.int(limit=1000)) / 7.0F),
      @base.to_alias(1 + random.int(limit=100)),
      true,
      true,
    )
    edges.push({ source: a, target: b, data, })
    edges.push({ source: b, target: a, data, })
  }
  for node in 0U..<node_count {
    // The ring connects all levels. Shortcuts vary the searches within cells.
    connect(node, (node + 1U) % node_count)
    let cell_start = node / 32U * 32U
    connect(node, cell_start + (node % 32U + 2U + random.uint(limit=29)) % 32U)
  }
  // Vary the number of boundary nodes in the first-level cells.
  for cell in 0U..<(node_count / 32U) {
    if cell % 4U != 3U && random.boolean() {
      let start = cell * 32U
      connect(
        start + 1U + random.uint(limit=30),
        start + 33U + random.uint(limit=30),
      )
    }
  }
  edges
}

///|
test "same-weight paths keep duration then distance ordering" {
  let heap : CellHeap[Int32] = @ds.QueryHeap::new(4)
  heap.insert(1U, 5, { from_clique: false, duration: 10, distance: 7.0F, })
  relax_target(heap, 1U, 5, 9, 8.0F, from_clique=false)
  let first = heap.get_data(1U)
  assert_eq(first.duration, 9)
  assert_eq(first.distance, 8.0F)
  relax_target(heap, 1U, 5, 9, 9.0F, from_clique=false)
  let second = heap.get_data(1U)
  assert_eq(second.duration, 9)
  assert_eq(second.distance, 8.0F)
}

///|
fn read_metric_bytes(path : String) -> Bytes raise {
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer reader.close()
  reader.read_bytes(reader.get_size().to_int())
}

///|
test "multilevel metric archives are identical with one, two, and eight workers" {
  let node_count = 2048U
  let partitions = [32, 128, 512].map(cell_size => {
    Array::makei(node_count.reinterpret_as_int(), node => {
      (node / cell_size).reinterpret_as_uint()
    })[:]
  })
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    partitions[:],
    [64, 16, 4],
  )
  let edges = random_cell_metric_graph(node_count)
  let storage = @mld_data.CellStorageImpl::from_partition(
    partition,
    @mld_data.DynamicEdgeBasedGraph::from_edges(node_count, edges[:]),
  )
  let graph = @mld_data.MultiLevelGraph::new(partition, node_count, edges[:])
  let customizer = CellCustomizer::new(partition)
  let filters = [
    Array::make(node_count.reinterpret_as_int(), true),
    Array::makei(node_count.reinterpret_as_int(), node => node % 13 != 0),
  ]
  let path = "parallel-customizer.osrm.cell_metrics"
  defer (@sys.fileio_remove(path) catch { _ => () })
  let serial = customize_filtered_metrics(
    graph, storage, customizer, filters, 1,
  )
  // This pair is connected through lower-level cells in the top-level matrix.
  let top = storage.get_const_cell(serial[0], 3, 0)
  assert_eq(top.get_destination_nodes().to_owned(), [0U, 511U])
  let across = top.get_out_weight(0)[1]
  assert_true(across.value() > 0 && across != @base.invalid_edge_weight)
  @mld_data.write_cell_metrics(path, Map([("weight", serial)]))
  let expected = read_metric_bytes(path)
  for workers in [2U, 4U, 8U] {
    let parallel = customize_filtered_metrics(
      graph, storage, customizer, filters, workers,
    )
    @mld_data.write_cell_metrics(path, Map([("weight", parallel)]))
    let actual = read_metric_bytes(path)
    assert_true(
      actual == expected,
      msg="metric bytes differ with \{workers} workers",
    )
  }

  // Force a single cell's matrix to cross a buffer boundary as well as the
  // whole level. Verify that each level still takes the fork-join path.
  let adapter : PartitionGraphAdapter = { graph, }
  let split = filters.map(filter => {
    let metric = storage.make_metric()
    let heap : CellHeap[Int32] = @ds.QueryHeap::new(graph.get_number_of_nodes())
    let destination_stamps = DestinationStamps::new(filter.length())
    for level in [1, 2, 3] {
      let level_id = level.to_byte()
      let count = partition.get_number_of_cells(level_id).reinterpret_as_int()
      assert_true(
        customizer.try_customize_level_in_parallel(
          adapter,
          heap,
          destination_stamps,
          storage,
          [{ allowed_nodes: filter[:], metric, }],
          level_id,
          count,
          8,
          entries_per_block=3,
        ),
        msg="level \{level} fell back before fork-join",
      )
    }
    metric
  })
  @mld_data.write_cell_metrics(path, Map([("weight", split)]))
  assert_true(
    read_metric_bytes(path) == expected,
    msg="split buffers changed metric bytes",
  )
}
