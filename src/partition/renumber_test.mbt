// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/renumber.hpp, src/partitioner/renumber.cpp, unit_tests/partitioner/renumber.cpp

///|
struct RenumberMockEdge {
  start : @base.NodeID
  target : @base.NodeID
}

///|
fn make_renumber_test_graph(
  mock_edges : Array[RenumberMockEdge],
) -> @mld_data.DynamicEdgeBasedGraph {
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  for edge in mock_edges {
    edges.push(@mld_data.dynamic_edge_based_graph_edge(edge.start, edge.target))
    edges.push(@mld_data.dynamic_edge_based_graph_edge(edge.target, edge.start))
  }
  edges.sort_by((lhs, rhs) => {
    if lhs.source == rhs.source {
      lhs.target.compare(rhs.target)
    } else {
      lhs.source.compare(rhs.source)
    }
  })
  @mld_data.DynamicEdgeBasedGraph::from_edges(12, edges[:])
}

///|
test "unit_tests/partitioner/renumber.cpp::renumber_tests/unsplitable_case" {
  let l1 : @partition.Partition = [
    0U, 0U, 1U, 2U, 3U, 5U, 5U, 3U, 4U, 4U, 1U, 2U,
  ]
  let l2 : @partition.Partition = [
    0U, 0U, 0U, 1U, 1U, 3U, 3U, 1U, 2U, 2U, 0U, 1U,
  ]
  let l3 : @partition.Partition = [
    0U, 0U, 0U, 1U, 1U, 1U, 1U, 1U, 1U, 1U, 0U, 1U,
  ]
  let l4 : @partition.Partition = [
    0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U,
  ]
  let edges : Array[RenumberMockEdge] = [
    { start: 0U, target: 1U, },
    { start: 2U, target: 10U, },
    { start: 10U, target: 7U, },
    { start: 11U, target: 0U, },
    { start: 11U, target: 3U, },
    { start: 3U, target: 4U, },
    { start: 4U, target: 11U, },
    { start: 4U, target: 7U, },
    { start: 7U, target: 6U, },
    { start: 8U, target: 9U, },
    { start: 9U, target: 8U, },
    { start: 5U, target: 6U, },
    { start: 6U, target: 5U, },
  ]
  let graph = make_renumber_test_graph(edges)
  let permutation = @partition.make_permutation(graph, [l1, l2, l3, l4])
  assert_eq(permutation, [0U, 7U, 8U, 5U, 6U, 11U, 4U, 3U, 9U, 10U, 1U, 2U])
}

///|
test "make_permutation_keeps_border_field_at_exact_uint64_capacity" {
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = [
    @mld_data.dynamic_edge_based_graph_edge(
      2U,
      0U,
      data=@mld_data.EdgeBasedGraphEdgeData::with_values(
        0U,
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        true,
        false,
      ),
    ),
  ]
  let graph = @mld_data.DynamicEdgeBasedGraph::from_edges(3, edges[:])
  let low_max = 268435455U
  let high_max = 4294967295U
  let partitions : Array[@partition.Partition] = [
    [low_max, 0U, 0U],
    [high_max, 0U, 0U],
  ]

  let permutation = @partition.make_permutation(graph, partitions)
  assert_eq(permutation, [1U, 2U, 0U])
}
