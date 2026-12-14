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
test "single cell graph callbacks observe the supplied heap during search" {
  let (customizer, cells) = two_cells()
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
