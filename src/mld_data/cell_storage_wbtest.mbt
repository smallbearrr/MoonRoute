// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/cell_storage.hpp

///|
test "cell storage builds boundaries and maps matrix ranges" {
  let level_cells : Array[UInt32] = [2]
  let level : Array[@base.CellID] = [0, 0, 1, 1]
  let partitions : Array[ArrayView[@base.CellID]] = [level[:]]
  let partition = MultiLevelPartition::from_partitions(
    partitions[:],
    level_cells[:],
  )
  let edges : Array[DynamicEdgeBasedGraphEdge] = [
    dynamic_edge_based_graph_edge(
      0,
      1,
      data=EdgeBasedGraphEdgeData::with_values(
        0,
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        true,
        false,
      ),
    ),
    dynamic_edge_based_graph_edge(
      1,
      0,
      data=EdgeBasedGraphEdgeData::with_values(
        0,
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        true,
        true,
      ),
    ),
    dynamic_edge_based_graph_edge(
      1,
      2,
      data=EdgeBasedGraphEdgeData::with_values(
        0,
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        true,
        false,
      ),
    ),
    dynamic_edge_based_graph_edge(
      2,
      1,
      data=EdgeBasedGraphEdgeData::with_values(
        0,
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        false,
        true,
      ),
    ),
    dynamic_edge_based_graph_edge(
      2,
      3,
      data=EdgeBasedGraphEdgeData::with_values(
        0,
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        true,
        false,
      ),
    ),
  ]
  let graph = DynamicEdgeBasedGraph::from_edges(4, edges[:])
  let storage = CellStorage::from_partition(partition, graph)
  let cell = storage.get_unfilled_cell(1, 0)
  assert_eq(cell.get_source_nodes().to_owned(), [1U])
  assert_eq(cell.get_destination_nodes().to_owned(), [1U])

  let metric = storage.make_metric()
  let mutable_cell = storage.get_cell(metric, 1, 0)
  mutable_cell.get_out_weight(1)[0] = @base.to_alias(37)
  assert_eq(@base.from_alias(mutable_cell.get_in_weight(1)[0]), 37)
}

///|
test "empty cell storage view constructs an empty metric" {
  let view = CellStorageView::new()
  assert_true(view.make_metric().weights.empty())
  assert_true(view.make_metric().durations.empty())
  assert_true(view.make_metric().distances.empty())
}
