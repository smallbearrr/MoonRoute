// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/multi_level_graph.hpp, unit_tests/partitioner/multi_level_graph.cpp

///|
fn multi_level_graph_partition(
  levels : ArrayView[ArrayView[@base.CellID]],
  counts : ArrayView[UInt32],
) -> MultiLevelPartition raise @base.Exception {
  MultiLevelPartitionImpl::from_partitions(levels, counts)
}

///|
fn multi_level_graph_edges(
  pairs : ArrayView[(UInt32, UInt32)],
) -> Array[@ds.InputEdge[Bool]] {
  let edges : Array[@ds.InputEdge[Bool]] = []
  for (source, target) in pairs {
    edges.push({ source, target, data: true, })
    edges.push({ source: target, target: source, data: false, })
  }
  edges
  .mut_view()
  .sort_by((left, right) => {
    if left.source != right.source {
      left.source.compare(right.source)
    } else {
      left.target.compare(right.target)
    }
  })
  edges
}

///|
fn multi_level_graph_targets(
  graph : MultiLevelGraph[Bool],
  range : @ds.EdgeRange,
) -> Array[UInt32] {
  let targets : Array[UInt32] = []
  for edge in range.to_array() {
    targets.push(graph.get_target(edge.reinterpret_as_uint()))
  }
  targets
}

///|
test "unit_tests/partitioner/multi_level_graph.cpp::multi_level_graph/check_edges_sorting" {
  let l1 : Array[@base.CellID] = [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6]
  let l2 : Array[@base.CellID] = [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 4, 4]
  let l3 : Array[@base.CellID] = [0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2]
  let l4 : Array[@base.CellID] = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1]
  let levels = [l1[:], l2[:], l3[:], l4[:]]
  let counts : Array[UInt32] = [7, 5, 3, 2]
  let partition = multi_level_graph_partition(levels[:], counts[:])
  let pairs : Array[(UInt32, UInt32)] = [
    (0U, 1U),
    (2U, 3U),
    (3U, 7U),
    (4U, 0U),
    (4U, 5U),
    (5U, 6U),
    (6U, 4U),
    (6U, 7U),
    (7U, 11U),
    (8U, 9U),
    (9U, 8U),
    (10U, 11U),
    (11U, 10U),
    (11U, 12U),
    (12U, 13U),
  ]
  let edges = multi_level_graph_edges(pairs[:])
  let graph = MultiLevelGraph::new(partition, 14, edges[:])

  for node in 0U..<graph.get_number_of_nodes().reinterpret_as_uint() {
    let mut previous_level : Byte = 0
    for edge in graph.get_adjacent_edge_range(node).to_array() {
      let target = graph.get_target(edge.reinterpret_as_uint())
      let current_level = partition.get_highest_different_level(node, target)
      assert_true(current_level >= previous_level)
      previous_level = current_level
    }
  }

  for node in 0U..<13U {
    assert_eq(graph.begin_border_edges(0, node), graph.begin_edges(node))
    assert_eq(
      graph.get_border_edge_range(0, node).to_array(),
      graph.get_adjacent_edge_range(node).to_array(),
    )
    assert_true(graph.get_internal_edge_range(0, node).to_array().is_empty())
  }

  for level in 0U..<4U {
    for node in 0U..<14U {
      let merged = graph
        .get_internal_edge_range(level.to_byte(), node)
        .to_array() +
        graph.get_border_edge_range(level.to_byte(), node).to_array()
      assert_eq(merged, graph.get_adjacent_edge_range(node).to_array())
    }
  }

  let expected_sizes : Array[Array[Int32]] = [
    [1, 0, 0, 1, 2, 1, 2, 2, 0, 0, 0, 2, 1, 0],
    [1, 0, 0, 1, 1, 0, 0, 2, 0, 0, 0, 2, 1, 0],
    [1, 0, 0, 1, 1, 0, 0, 1, 0, 0, 0, 1, 1, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0],
  ]
  for level in 1U..<=4U {
    for node in 0U..<14U {
      assert_eq(
        graph.get_border_edge_range(level.to_byte(), node).size(),
        expected_sizes[level.to_int() - 1][node.to_int()],
      )
    }
  }

  for
    (level, node, targets) in [
      (1U, 0U, [4U]),
      (1U, 3U, [7U]),
      (1U, 4U, [6U, 0U]),
      (1U, 5U, [6U]),
      (1U, 6U, [4U, 5U]),
      (1U, 7U, [11U, 3U]),
      (1U, 11U, [7U, 12U]),
      (1U, 12U, [11U]),
      (2U, 0U, [4U]),
      (2U, 3U, [7U]),
      (2U, 4U, [0U]),
      (2U, 7U, [11U, 3U]),
      (2U, 11U, [7U, 12U]),
      (2U, 12U, [11U]),
      (3U, 0U, [4U]),
      (3U, 3U, [7U]),
      (3U, 4U, [0U]),
      (3U, 7U, [3U]),
      (3U, 11U, [12U]),
      (3U, 12U, [11U]),
      (4U, 11U, [12U]),
      (4U, 12U, [11U]),
    ] {
    assert_eq(
      multi_level_graph_targets(
        graph,
        graph.get_border_edge_range(level.to_byte(), node),
      ),
      targets,
    )
  }
}

///|
test "unit_tests/partitioner/multi_level_graph.cpp::multi_level_graph/check_last_internal_edge" {
  let l1 : Array[@base.CellID] = [0, 0, 1, 1]
  let l2 : Array[@base.CellID] = [0, 0, 1, 1]
  let levels = [l1[:], l2[:]]
  let counts : Array[UInt32] = [2, 2]
  let partition = multi_level_graph_partition(levels[:], counts[:])
  let pairs : Array[(UInt32, UInt32)] = [(0U, 1U), (1U, 2U), (2U, 3U)]
  let edges = multi_level_graph_edges(pairs[:])
  let graph = MultiLevelGraph::new(partition, 4, edges[:])

  let all_edges = graph.get_adjacent_edge_range(3)
  assert_eq(graph.get_border_edge_range(0, 3).to_array(), all_edges.to_array())
  assert_eq(graph.get_border_edge_range(1, 3).size(), 0)
  assert_eq(graph.get_border_edge_range(2, 3).size(), 0)
  assert_eq(graph.get_internal_edge_range(0, 3).size(), 0)
  assert_eq(
    graph.get_internal_edge_range(1, 3).to_array(),
    all_edges.to_array(),
  )
  assert_eq(
    graph.get_internal_edge_range(2, 3).to_array(),
    all_edges.to_array(),
  )
}
