// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/partitioner/renumber.cpp

///|
fn reference_permutation(
  graph : @mld_data.DynamicEdgeBasedGraph,
  partitions : Array[Partition],
) -> Array[UInt32] {
  let count = graph.get_number_of_nodes()
  let ordering = Array::makei(count, node => node)
  let borders = Array::make(count, 0)
  for level, cells in partitions {
    ordering.mut_view().stable_sort_by((a, b) => cells[a].compare(cells[b]))
    for node in 0..<count {
      for
        edge in graph.begin_edges(node.to_uint())..<graph.end_edges(
          node.to_uint(),
        ) {
        let target = graph.get_target(edge.to_uint()).to_int()
        if cells[node] != cells[target] {
          borders[node] = level + 1
          borders[target] = level + 1
        }
      }
    }
  }
  ordering.mut_view().stable_sort_by((a, b) => borders[b].compare(borders[a]))
  let permutation = Array::make(count, 0U)
  for rank, node in ordering {
    permutation[node] = rank.to_uint()
  }
  permutation
}

///|
test "the exact-width packed key agrees with the stable reference ordering" {
  let graph = boundary_test_graph([(2U, 0U, true, false)])
  let partitions : Array[Partition] = [
    [268435455U, 0U, 0U],
    [4294967295U, 0U, 0U],
  ]
  let expected = reference_permutation(graph, partitions)
  assert_eq(expected, [1U, 2U, 0U])
  assert_eq(packed_permutation(graph, partitions), Some(expected))
  assert_eq(make_permutation(graph, partitions), expected)
}

///|
test "make_permutation falls back when the key needs 65 bits" {
  let graph = boundary_test_graph([(2U, 0U, true, false)])
  let partitions : Array[Partition] = [
    [536870911U, 0U, 0U],
    [4294967295U, 0U, 0U],
  ]
  let expected = reference_permutation(graph, partitions)
  assert_eq(expected, [1U, 2U, 0U])
  assert_true(packed_permutation(graph, partitions) is None)
  assert_eq(make_permutation(graph, partitions), expected)
}

///|
test "empty graphs, zero-width levels, and non-nested levels match the reference" {
  let empty = boundary_test_graph([], nodes=0)
  let singleton = boundary_test_graph([], nodes=1)
  let graph = boundary_test_graph(
    [
      (0U, 1U, true, true),
      (0U, 1U, false, true),
      (1U, 0U, true, true),
      (1U, 2U, false, true),
    ],
    nodes=5,
  )
  for
    input in [
      (empty, [[], []]),
      (singleton, [[4294967295U], [0U], [4294967295U]]),
      (graph, []),
      (graph, Array::makei(80, _ => Array::make(5, 0U))),
      (
        graph,
        [[0U, 1U, 0U, 2U, 2U], [0U, 0U, 0U, 0U, 0U], [3U, 0U, 3U, 0U, 0U]],
      ),
    ] {
    let (graph, partitions) = input
    assert_eq(
      make_permutation(graph, partitions),
      reference_permutation(graph, partitions),
    )
  }
}
