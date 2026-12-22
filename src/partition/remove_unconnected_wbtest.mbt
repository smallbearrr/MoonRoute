// MoonRoute infrastructure, no OSRM source.

///|
fn two_node_boundary_graph(reverse~ : Bool) -> @mld_data.DynamicEdgeBasedGraph {
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = [
    @mld_data.dynamic_edge_based_graph_edge(0U, 1U),
  ]
  if reverse {
    edges.push(@mld_data.dynamic_edge_based_graph_edge(1U, 0U))
  }
  @mld_data.DynamicEdgeBasedGraph::from_edges(2, edges[:])
}

///|
test "dynamic boundary candidates preserve the generic result" {
  let graph = two_node_boundary_graph(reverse=true)
  let expected : Array[Partition] = [[0U, 1U]]
  let actual : Array[Partition] = [[0U, 1U]]
  let expected_count = remove_unconnected_boundary_nodes(graph, expected)
  let actual_count = remove_unconnected_boundary_nodes_dynamic(graph, actual)
  assert_eq(actual_count, expected_count)
  assert_eq(actual, expected)
}

///|
test "dynamic boundary candidates fall back for asymmetric adjacency" {
  let graph = two_node_boundary_graph(reverse=false)
  let expected : Array[Partition] = [[0U, 1U]]
  let actual : Array[Partition] = [[0U, 1U]]
  let expected_count = remove_unconnected_boundary_nodes(graph, expected)
  let actual_count = remove_unconnected_boundary_nodes_dynamic(graph, actual)
  assert_eq(actual_count, expected_count)
  assert_eq(actual, expected)
}

///|
fn boundary_test_graph(
  adjacency : ArrayView[(UInt32, UInt32, Bool, Bool)],
  nodes~ : UInt32 = 3,
) -> @mld_data.DynamicEdgeBasedGraph {
  let edges = adjacency.map(edge => {
    let (source, target, forward, backward) = edge
    @mld_data.dynamic_edge_based_graph_edge(
      source,
      target,
      data=@mld_data.EdgeBasedGraphEdgeData::with_values(
        0,
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        forward,
        backward,
      ),
    )
  })
  @mld_data.DynamicEdgeBasedGraph::from_edges(nodes, edges[:])
}

///|
test "a move introduces a candidate later in the same level" {
  let graph = boundary_test_graph([
    (0U, 1U, false, false),
    (1U, 0U, false, false),
    (0U, 2U, true, false),
    (2U, 0U, false, true),
  ])
  let expected : Array[Partition] = [[0U, 0U, 1U]]
  let actual = expected.map(level => level.copy())
  let count = remove_unconnected_boundary_nodes(graph, expected)
  assert_eq(count, 2)
  assert_eq(expected, [[1U, 1U, 1U]])
  assert_eq(remove_unconnected_boundary_nodes_dynamic(graph, actual), count)
  assert_eq(actual, expected)
}

///|
test "a higher-level move introduces an earlier node at the next level" {
  let graph = boundary_test_graph([
    (0U, 1U, false, false),
    (1U, 0U, false, false),
    (1U, 2U, true, false),
    (2U, 1U, false, true),
  ])
  let expected : Array[Partition] = [[7U, 7U, 9U], [0U, 0U, 1U]]
  let actual = expected.map(level => level.copy())
  let count = remove_unconnected_boundary_nodes(graph, expected)
  assert_eq(count, 2)
  assert_eq(expected, [[7U, 9U, 9U], [0U, 1U, 1U]])
  assert_eq(remove_unconnected_boundary_nodes_dynamic(graph, actual), count)
  assert_eq(actual, expected)
}

///|
test "asymmetric fallback finds a new boundary via an incoming-only neighbor" {
  let graph = boundary_test_graph([
    (1U, 0U, false, false),
    (0U, 2U, true, false),
  ])
  let expected : Array[Partition] = [[0U, 0U, 1U]]
  let actual = expected.map(level => level.copy())
  let count = remove_unconnected_boundary_nodes(graph, expected)
  assert_eq(count, 2)
  assert_eq(expected, [[1U, 1U, 1U]])
  assert_eq(remove_unconnected_boundary_nodes_dynamic(graph, actual), count)
  assert_eq(actual, expected)
}

///|
test "parallel witnesses preserve the first minimum and leave isolated nodes alone" {
  let graph = boundary_test_graph(
    [
      (0U, 2U, true, true),
      (0U, 2U, false, true),
      (0U, 1U, true, true),
      (0U, 1U, true, false),
      (1U, 0U, true, true),
      (2U, 0U, true, true),
    ],
    nodes=4,
  )
  let expected : Array[Partition] = [[0U, 1U, 2U, 3U]]
  let actual = expected.map(level => level.copy())
  let count = remove_unconnected_boundary_nodes(graph, expected)
  assert_eq(expected, [[2U, 2U, 2U, 3U]])
  assert_eq(remove_unconnected_boundary_nodes_dynamic(graph, actual), count)
  assert_eq(actual, expected)
}

///|
test "candidate prefixes span more than one machine word of levels" {
  let graph = boundary_test_graph([(0U, 1U, true, true), (1U, 0U, true, true)])
  let expected : Array[Partition] = Array::makei(80, level => {
    if level == 79 {
      [0U, 1U, 2U]
    } else {
      [0U, 0U, 2U]
    }
  })
  let actual = expected.map(level => level.copy())
  let count = remove_unconnected_boundary_nodes(graph, expected)
  assert_eq(count, 1)
  assert_eq(remove_unconnected_boundary_nodes_dynamic(graph, actual), count)
  assert_eq(actual, expected)
  assert_eq(remove_unconnected_boundary_nodes_dynamic(graph, []), 0)
  assert_eq(
    remove_unconnected_boundary_nodes_dynamic(
      boundary_test_graph([], nodes=0),
      [[], []],
    ),
    0,
  )
  assert_eq(
    remove_unconnected_boundary_nodes_dynamic(
      boundary_test_graph([], nodes=1),
      [[0U]],
    ),
    0,
  )
}
