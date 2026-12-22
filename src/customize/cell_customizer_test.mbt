// MoonRoute infrastructure, no OSRM source.

///|
priv struct ObservedGraph {
  heap : @customize.Heap
}

///|
impl @customize.CustomizerGraph for ObservedGraph with fn get_number_of_nodes(_) {
  4
}

///|
impl @customize.CustomizerGraph for ObservedGraph with fn get_internal_edge_range(
  self,
  _,
  node,
) {
  if node == 0U {
    if self.heap.was_removed(0U) {
      [17U]
    } else {
      [23U]
    }
  } else if node == 2U {
    [31U]
  } else {
    []
  }
}

///|
impl @customize.CustomizerGraph for ObservedGraph with fn get_target(_, edge) {
  if edge == 31U {
    3U
  } else {
    1U
  }
}

///|
impl @customize.CustomizerGraph for ObservedGraph with fn get_edge_data(_, edge) {
  let weight = if edge == 17U { 7 } else { 9 }
  @model.EdgeData::with_values(
    edge,
    @base.to_alias(weight),
    @base.to_alias(3.5F),
    @base.to_alias(11),
    true,
    false,
  )
}

///|
priv struct SharedGraph {}

///|
impl @customize.CustomizerGraph for SharedGraph with fn get_number_of_nodes(_) {
  10
}

///|
impl @customize.CustomizerGraph for SharedGraph with fn get_internal_edge_range(
  _,
  _,
  node,
) {
  if node == 0U {
    [0U]
  } else if node == 1U {
    [1U]
  } else if node == 2U {
    [2U]
  } else if node == 4U {
    [3U]
  } else if node == 5U {
    [4U]
  } else if node == 6U {
    [5U]
  } else if node == 7U {
    [6U]
  } else {
    []
  }
}

///|
impl @customize.CustomizerGraph for SharedGraph with fn get_target(_, edge) {
  if edge == 0U || edge == 1U || edge == 2U {
    4U
  } else if edge == 3U {
    5U
  } else if edge == 4U {
    6U
  } else if edge == 5U {
    7U
  } else {
    3U
  }
}

///|
impl @customize.CustomizerGraph for SharedGraph with fn get_edge_data(_, edge) {
  let weight = if edge == 0U {
    1
  } else if edge == 1U {
    2
  } else if edge == 2U {
    3
  } else if edge == 3U {
    4
  } else if edge == 4U {
    5
  } else if edge == 5U {
    6
  } else {
    7
  }
  let distance = if edge == 0U {
    16777216.0F
  } else if edge >= 3U && edge <= 6U {
    1.0F
  } else {
    Float::from_int(weight)
  }
  @model.EdgeData::with_values(
    edge,
    @base.to_alias(weight),
    @base.to_alias(distance),
    @base.to_alias(weight),
    true,
    false,
  )
}

///|
fn two_cells() -> (@customize.CellCustomizer, @mld_data.CellStorage) raise {
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    [[0U, 0U, 1U, 1U]],
    [2U],
  )
  // Each node touches a cell border. The internal edges give each cell one
  // source (0 or 2) and one destination (1 or 3).
  let border = @mld_data.EdgeBasedGraphEdgeData::with_values(
    0U,
    @base.to_alias(1),
    @base.to_alias(1.0F),
    @base.to_alias(1),
    true,
    false,
  )
  let reverse = @mld_data.EdgeBasedGraphEdgeData::with_values(
    0U,
    @base.to_alias(1),
    @base.to_alias(1.0F),
    @base.to_alias(1),
    false,
    true,
  )
  let graph = @mld_data.DynamicEdgeBasedGraph::from_edges(4, [
    { source: 0U, target: 1U, data: border, },
    { source: 1U, target: 0U, data: reverse, },
    { source: 2U, target: 3U, data: border, },
    { source: 3U, target: 2U, data: reverse, },
    { source: 1U, target: 2U, data: border, },
    { source: 2U, target: 1U, data: reverse, },
    { source: 3U, target: 0U, data: border, },
    { source: 0U, target: 3U, data: reverse, },
  ])
  (
    @customize.CellCustomizer::new(partition),
    @mld_data.CellStorage::from_partition(partition, graph),
  )
}

///|
test "level one cells reuse one reverse search for several sources" {
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    [[0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 1U, 1U]],
    [2U],
  )
  let data = weight => {
    let data = @mld_data.EdgeBasedGraphEdgeData::with_values(
      0U,
      @base.to_alias(weight),
      @base.to_alias(Float::from_int(weight)),
      @base.to_alias(weight),
      true,
      false,
    )
    data
  }
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = [
    { source: 0U, target: 4U, data: data(1), },
    { source: 1U, target: 4U, data: data(2), },
    { source: 2U, target: 4U, data: data(3), },
    { source: 4U, target: 5U, data: data(4), },
    { source: 5U, target: 6U, data: data(5), },
    { source: 6U, target: 7U, data: data(6), },
    { source: 7U, target: 3U, data: data(7), },
    { source: 0U, target: 8U, data: data(10), },
    { source: 1U, target: 8U, data: data(11), },
    { source: 2U, target: 8U, data: data(12), },
    { source: 3U, target: 8U, data: data(13), },
  ]
  let dynamic = @mld_data.DynamicEdgeBasedGraph::from_edges(10U, edges[:])
  let storage = @mld_data.CellStorageImpl::from_partition(partition, dynamic)
  let metric = storage.make_metric()
  let customizer = @customize.CellCustomizer::new(partition)
  customizer.enable_search_stats()
  customizer.enable_shared_reverse_search()
  let heap : @customize.Heap = @ds.QueryHeap::new(10)
  customizer.customize(
    SharedGraph::{ },
    heap,
    storage,
    [true, true, true, true, true, true, true, true, true, true],
    metric,
    1,
    0,
  )
  let cell = storage.get_const_cell(metric, 1, 0)
  assert_eq(cell.get_source_nodes().to_owned(), [0U, 1U, 2U])
  assert_eq(cell.get_destination_nodes().to_owned(), [3U])
  let stats = customizer.search_stats()
  let diagnostics = customizer.search_diagnostics()
  assert_eq(cell.get_out_weight(0U)[0].value(), 23)
  assert_eq(cell.get_out_weight(1U)[0].value(), 24)
  assert_eq(cell.get_out_weight(2U)[0].value(), 25)
  assert_eq(cell.get_out_distance(0U)[0].value(), 16777216.0F)
  assert_eq(stats.length(), 1)
  assert_eq(diagnostics.length(), 1)
  assert_true(diagnostics[0].shared_search_attempted)
  assert_true(stats[0].shared_search)
  assert_eq(stats[0].searches, 1U)
  assert_true(stats[0].scanned_edges < 15UL)

  let normal_metric = storage.make_metric()
  @customize.CellCustomizer::new(partition).customize(
    SharedGraph::{ },
    @ds.QueryHeap::new(10),
    storage,
    [true, true, true, true, true, true, true, true, true, true],
    normal_metric,
    1,
    0,
  )
  let normal_cell = storage.get_const_cell(normal_metric, 1, 0)
  for source in [0U, 1U, 2U] {
    assert_eq(
      normal_cell.get_out_weight(source)[0].value(),
      cell.get_out_weight(source)[0].value(),
    )
    assert_eq(
      normal_cell.get_out_duration(source)[0].value(),
      cell.get_out_duration(source)[0].value(),
    )
    assert_eq(
      normal_cell.get_out_distance(source)[0].value(),
      cell.get_out_distance(source)[0].value(),
    )
  }

  let diagnostic_graph = SharedGraph::{ }
  let diagnostic_customizer = @customize.CellCustomizer::new(partition)
  diagnostic_customizer.enable_search_stats()
  let diagnostic_metric = storage.make_metric()
  diagnostic_customizer.customize(
    diagnostic_graph,
    @ds.QueryHeap::new(10),
    storage,
    [true, true, true, true, true, true, true, true, true, true],
    diagnostic_metric,
    1,
    0,
  )
  let diagnostic_cell = storage.get_const_cell(diagnostic_metric, 1, 0)
  for source in [0U, 1U, 2U] {
    assert_eq(
      diagnostic_cell.get_out_weight(source)[0].value(),
      normal_cell.get_out_weight(source)[0].value(),
    )
    assert_eq(
      diagnostic_cell.get_out_duration(source)[0].value(),
      normal_cell.get_out_duration(source)[0].value(),
    )
    assert_eq(
      diagnostic_cell.get_out_distance(source)[0].value(),
      normal_cell.get_out_distance(source)[0].value(),
    )
  }
  let diagnostic_stats = diagnostic_customizer.search_stats()
  assert_eq(diagnostic_stats.length(), 1)
  assert_true(diagnostic_stats[0].repeated_internal_edges > 0UL)

  let filtered_metric = storage.make_metric()
  let filtered_customizer = @customize.CellCustomizer::new(partition)
  filtered_customizer.enable_search_stats()
  filtered_customizer.enable_shared_reverse_search()
  filtered_customizer.customize(
    SharedGraph::{ },
    @ds.QueryHeap::new(10),
    storage,
    [false, true, true, true, true, true, true, true, true, true],
    filtered_metric,
    1,
    0,
  )
  let filtered_cell = storage.get_const_cell(filtered_metric, 1, 0)
  assert_true(filtered_cell.get_out_weight(0U)[0] == @base.invalid_edge_weight)
  assert_eq(filtered_cell.get_out_weight(1U)[0].value(), 24)
  assert_eq(filtered_cell.get_out_weight(2U)[0].value(), 25)
  assert_true(filtered_customizer.search_stats()[0].shared_search)

  let empty_row_filter = [
    true, true, false, true, false, true, true, true, true, true,
  ]
  let empty_row_metric = storage.make_metric()
  @customize.CellCustomizer::new(partition).customize(
    SharedGraph::{ },
    @ds.QueryHeap::new(10),
    storage,
    empty_row_filter[:],
    empty_row_metric,
    1,
    0,
  )
  let empty_row_cell = storage.get_const_cell(empty_row_metric, 1, 0)
  assert_true(empty_row_cell.get_out_weight(0U)[0] == @base.invalid_edge_weight)
  assert_true(empty_row_cell.get_out_weight(1U)[0] == @base.invalid_edge_weight)

  let empty_row_diagnostic_metric = storage.make_metric()
  let empty_row_diagnostic = @customize.CellCustomizer::new(partition)
  empty_row_diagnostic.enable_search_stats()
  empty_row_diagnostic.customize(
    SharedGraph::{ },
    @ds.QueryHeap::new(10),
    storage,
    empty_row_filter[:],
    empty_row_diagnostic_metric,
    1,
    0,
  )
  let empty_row_diagnostic_cell = storage.get_const_cell(
    empty_row_diagnostic_metric, 1, 0,
  )
  for source in [0U, 1U] {
    assert_eq(
      empty_row_cell.get_out_weight(source)[0].value(),
      empty_row_diagnostic_cell.get_out_weight(source)[0].value(),
    )
    assert_eq(
      empty_row_cell.get_out_duration(source)[0].value(),
      empty_row_diagnostic_cell.get_out_duration(source)[0].value(),
    )
    assert_eq(
      empty_row_cell.get_out_distance(source)[0].value(),
      empty_row_diagnostic_cell.get_out_distance(source)[0].value(),
    )
  }

  let unreachable_metric = storage.make_metric()
  let unreachable_customizer = @customize.CellCustomizer::new(partition)
  unreachable_customizer.enable_search_stats()
  unreachable_customizer.enable_shared_reverse_search()
  unreachable_customizer.customize(
    SharedGraph::{ },
    @ds.QueryHeap::new(10),
    storage,
    [true, true, true, true, true, false, true, true, true, true],
    unreachable_metric,
    1,
    0,
  )
  let unreachable_cell = storage.get_const_cell(unreachable_metric, 1, 0)
  for source in [0U, 1U, 2U] {
    assert_true(
      unreachable_cell.get_out_weight(source)[0] == @base.invalid_edge_weight,
    )
  }
  assert_true(unreachable_customizer.search_stats()[0].shared_search)
}

///|
test "filtered adjacency cache preserves multilevel subcell metric rows" {
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    [
      [0U, 0U, 0U, 0U, 1U, 1U, 1U, 1U, 2U, 2U],
      [0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 1U, 1U],
    ],
    [3U, 2U],
  )
  let edge = weight => {
    @mld_data.EdgeBasedGraphEdgeData::with_values(
      0U,
      @base.to_alias(weight),
      @base.to_alias(Float::from_int(weight) / 3.0F),
      @base.to_alias(weight * 2),
      true,
      true,
    )
  }
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = [
    { source: 0U, target: 1U, data: edge(2), },
    { source: 1U, target: 0U, data: edge(2), },
    { source: 1U, target: 2U, data: edge(3), },
    { source: 2U, target: 1U, data: edge(3), },
    { source: 2U, target: 3U, data: edge(4), },
    { source: 3U, target: 2U, data: edge(4), },
    { source: 4U, target: 5U, data: edge(2), },
    { source: 5U, target: 4U, data: edge(2), },
    { source: 5U, target: 6U, data: edge(3), },
    { source: 6U, target: 5U, data: edge(3), },
    { source: 6U, target: 7U, data: edge(4), },
    { source: 7U, target: 6U, data: edge(4), },
    { source: 8U, target: 9U, data: edge(2), },
    { source: 9U, target: 8U, data: edge(2), },
    { source: 0U, target: 8U, data: edge(7), },
    { source: 8U, target: 0U, data: edge(7), },
    { source: 3U, target: 9U, data: edge(8), },
    { source: 9U, target: 3U, data: edge(8), },
    { source: 0U, target: 4U, data: edge(5), },
    { source: 4U, target: 0U, data: edge(5), },
    { source: 3U, target: 7U, data: edge(6), },
    { source: 7U, target: 3U, data: edge(6), },
  ]
  let graph = @mld_data.DynamicEdgeBasedGraph::from_edges(10U, edges[:])
  let storage = @mld_data.CellStorageImpl::from_partition(partition, graph)
  let filters = [true, true, true, false, true, true, true, true, true, true]

  let normal_metric = storage.make_metric()
  @customize.CellCustomizer::new(partition).customize_all(
    SharedGraph::{ },
    storage,
    filters[:],
    normal_metric,
  )

  let diagnostic_metric = storage.make_metric()
  let diagnostic = @customize.CellCustomizer::new(partition)
  diagnostic.enable_search_stats()
  diagnostic.customize_all(
    SharedGraph::{ },
    storage,
    filters[:],
    diagnostic_metric,
  )
  let mut saw_multisource_top_cell = false
  for stats in diagnostic.search_stats() {
    if stats.level == 2U.to_byte() &&
      stats.cell_id == 0U &&
      stats.source_count > 1U {
      saw_multisource_top_cell = true
    }
  }
  assert_true(saw_multisource_top_cell)

  for level in [1U.to_byte(), 2U.to_byte()] {
    let cell_count = partition.get_number_of_cells(level).reinterpret_as_int()
    for cell_id in 0..<cell_count {
      let normal = storage.get_const_cell(
        normal_metric,
        level,
        cell_id.to_uint(),
      )
      let expected = storage.get_const_cell(
        diagnostic_metric,
        level,
        cell_id.to_uint(),
      )
      for source in normal.get_source_nodes() {
        for destination_index in 0..<normal.get_destination_nodes().length() {
          assert_eq(
            normal.get_out_weight(source)[destination_index].value(),
            expected.get_out_weight(source)[destination_index].value(),
          )
          assert_eq(
            normal.get_out_duration(source)[destination_index].value(),
            expected.get_out_duration(source)[destination_index].value(),
          )
          assert_eq(
            normal.get_out_distance(source)[destination_index].value(),
            expected.get_out_distance(source)[destination_index].value(),
          )
        }
      }
    }
  }
}

///|
test "single cell graph callbacks observe the supplied heap during search" {
  let (customizer, cells) = two_cells()
  customizer.enable_search_stats()
  let metric = cells.make_metric()
  let heap : @customize.Heap = @ds.QueryHeap::new(4)
  customizer.customize(
    ObservedGraph::{ heap, },
    heap,
    cells,
    [true, true, true, true],
    metric,
    1,
    0,
  )
  let cell = cells.get_const_cell(metric, 1, 0)
  assert_eq(cell.get_out_weight(0)[0].value(), 7)
  assert_true(heap.was_removed(0U))
  assert_eq(heap.get_key(1U).value(), 7)
  let stats = customizer.search_stats()
  assert_eq(stats.length(), 1)
  assert_eq(stats[0].visited_nodes, 2UL)
  assert_eq(stats[0].scanned_edges, 1UL)
  assert_eq(stats[0].repeated_internal_edges, 0UL)
}

///|
test "search diagnostics are opt-in and preserve metric output" {
  let (default_customizer, default_cells) = two_cells()
  let default_metric = default_cells.make_metric()
  default_customizer.customize(
    ObservedGraph::{ heap: @ds.QueryHeap::new(4), },
    @ds.QueryHeap::new(4),
    default_cells,
    [true, true, true, true],
    default_metric,
    1,
    0,
  )
  assert_eq(default_customizer.search_stats().length(), 0)
  assert_eq(default_customizer.search_diagnostics().length(), 0)
  let default_cell = default_cells.get_const_cell(default_metric, 1, 0)
  let default_weight = default_cell.get_out_weight(0U)[0]
  let default_duration = default_cell.get_out_duration(0U)[0]
  let default_distance = default_cell.get_out_distance(0U)[0]

  let (diagnostic_customizer, diagnostic_cells) = two_cells()
  diagnostic_customizer.enable_search_stats()
  let diagnostic_metric = diagnostic_cells.make_metric()
  diagnostic_customizer.customize(
    ObservedGraph::{ heap: @ds.QueryHeap::new(4), },
    @ds.QueryHeap::new(4),
    diagnostic_cells,
    [true, true, true, true],
    diagnostic_metric,
    1,
    0,
  )
  assert_eq(diagnostic_customizer.search_stats().length(), 1)
  assert_eq(diagnostic_customizer.search_diagnostics().length(), 1)
  let diagnostic_cell = diagnostic_cells.get_const_cell(diagnostic_metric, 1, 0)
  assert_eq(
    diagnostic_cell.get_out_weight(0U)[0].value(),
    default_weight.value(),
  )
  assert_eq(
    diagnostic_cell.get_out_duration(0U)[0].value(),
    default_duration.value(),
  )
  assert_eq(
    diagnostic_cell.get_out_distance(0U)[0].value(),
    default_distance.value(),
  )
}

///|
test "empty allowed destination set skips every cell search" {
  let (customizer, cells) = two_cells()
  customizer.enable_search_stats()
  let metric = cells.make_metric()
  let heap : @customize.Heap = @ds.QueryHeap::new(4)
  customizer.customize(
    ObservedGraph::{ heap, },
    heap,
    cells,
    [true, false, true, false],
    metric,
    1,
    0,
  )
  let stats = customizer.search_stats()
  assert_eq(stats.length(), 1)
  assert_eq(stats[0].destination_count, 0U)
  assert_true(stats[0].skipped_empty_destinations)
  assert_eq(stats[0].visited_nodes, 0UL)
  assert_eq(stats[0].scanned_edges, 0UL)
  assert_true(
    cells.get_const_cell(metric, 1, 0).get_out_weight(0U)[0] ==
    @base.invalid_edge_weight,
  )
}

///|
test "single cell clears a reused bounded heap index before the first source" {
  let (customizer, cells) = two_cells()
  let metric = cells.make_metric()
  let nodes = FixedArray::make(2, @base.SPECIAL_NODEID)
  let heap : @customize.Heap = @ds.QueryHeap::new_with_index_storage({
    peek_index: node => {
      if node == nodes[0] {
        0
      } else if node == nodes[1] {
        1
      } else {
        -1
      }
    },
    set: (node, index) => {
      if nodes[index] == @base.SPECIAL_NODEID {
        nodes[index] = node
      }
    },
    clear: () => nodes.fill(@base.SPECIAL_NODEID),
  })
  let graph = ObservedGraph::{ heap, }
  customizer.customize(
    graph,
    heap,
    cells,
    [true, true, true, true],
    metric,
    1,
    0,
  )
  assert_eq(nodes[0], 0U)
  assert_eq(nodes[1], 1U)
  customizer.customize(
    graph,
    heap,
    cells,
    [true, true, true, true],
    metric,
    1,
    1,
  )
  assert_eq(nodes[0], 2U)
  assert_eq(nodes[1], 3U)
  assert_false(heap.was_inserted(0U))
  assert_true(heap.was_removed(2U))
  assert_eq(cells.get_const_cell(metric, 1, 1).get_out_weight(2U)[0].value(), 9)
}
