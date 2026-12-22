// MoonRoute infrastructure, no OSRM source.

///|
// Always compact every adjacency list, then concatenate the two stable groups.
// This reference also keeps the removed suffixes for comparison.
fn reference_bisection(
  graph : BisectionGraph,
  state : RecursiveBisectionState,
  begin : Int32,
  end : Int32,
  depth : Int32,
  flags : ArrayView[Bool],
) -> Int32 {
  state.cuts += 1L
  let bit = 1U << (31 - depth)
  let nodes = graph.nodes[begin:end]
  let left : Array[BisectionGraphNode] = []
  let right : Array[BisectionGraphNode] = []
  let mapping = FixedArray::make(nodes.length(), 0U)
  let on_right = (node : BisectionGraphNode) => {
    (state.get_bisection_id(node.value.original_id) & bit) != 0U
  }
  for index, node in nodes {
    let id = node.value.original_id
    if flags[index] {
      state.set_bisection_id(id, state.get_bisection_id(id) | bit)
    }
    let group = if on_right(node) { right } else { left }
    mapping[index] = group.length().reinterpret_as_uint()
    group.push(node)
  }
  for node in nodes {
    let last = node.edges_end
    let retained = graph.remove_edges(node, edge => {
      on_right(node) != on_right(nodes[edge.value.target.reinterpret_as_int()])
    })
    state.remove_calls += 1L
    state.copied_edges += (last - node.edges_begin).to_int64()
    for slot in retained..<last {
      graph.edges[slot].graph_index = slot
    }
  }
  for offset, node in left + right {
    graph.nodes[begin + offset] = node
    node.graph_index = begin + offset
    remap_bisection_edges(graph, node, mapping)
  }
  begin + left.length()
}

///|
test "range-local cuts preserve repeated targets and removed suffixes at every crossing density" {
  let size = 4096
  let coordinates = Array::makei(2 * size, i => {
    metrics_partition_test_coordinate(i, 0, 0.001)
  })
  for crossing_nodes in [0, 3, size] {
    let edges : Array[BisectionInputEdge] = []
    // The first split interleaves original IDs. Only the odd group has edges.
    for index in 0..<size {
      let source = index * 2 + 1
      let offsets = if index < crossing_nodes {
        [2, 1, 4, 3, 2, 1]
      } else {
        [2, 6, 4, 8, 2, 6]
      }
      for offset in offsets {
        let target = (index + offset) % size * 2 + 1
        metrics_push_partition_test_edge(edges, source, target)
      }
    }
    let graph = make_bisection_graph(coordinates, edges)
    let reference = make_bisection_graph(coordinates, edges)
    let state = RecursiveBisectionState::new(graph)
    let expected = RecursiveBisectionState::new(reference)
    let odd = Array::makei(2 * size, index => index % 2 == 1)
    for (begin, depth) in [(0, 0), (size, 1)] {
      let split = state.apply_bisection(begin, 2 * size, depth, odd[:])
      let center = reference_bisection(
        reference,
        expected,
        begin,
        2 * size,
        depth,
        odd[:],
      )
      let calls = if depth == 0 { 0L } else { crossing_nodes.to_int64() }
      assert_eq(state.remove_calls, calls)
      assert_eq(state.copied_edges, 6L * calls)
      assert_eq(expected.remove_calls, (2 + depth).to_int64() * size.to_int64())
      assert_eq(
        expected.copied_edges,
        (depth + 1).to_int64() * edges.length().to_int64(),
      )
      assert_eq(split, center)
      assert_eq(
        state.bisection_ids().to_owned(),
        expected.bisection_ids().to_owned(),
      )
      assert_bisection_graph_eq(graph, reference)
    }
    let remaining = graph.nodes.fold(init=0, (n, node) => {
      n + node.edges_end - node.edges_begin
    })
    assert_eq(remaining, edges.length() - 3 * crossing_nodes)
    // A false mask cannot clear bits already assigned at this depth.
    let clear = Array::make(size / 2, false)
    let start = size + size / 2
    assert_eq(state.apply_bisection(start, 2 * size, 1, clear[:]), start)
    assert_eq(state.remove_calls, crossing_nodes.to_int64())
    assert_eq(state.copied_edges, 6L * crossing_nodes.to_int64())
    assert_bisection_graph_eq(graph, reference)
    assert_eq(
      state.bisection_ids().to_owned(),
      expected.bisection_ids().to_owned(),
    )
  }
}

///|
test "generic edge removal visits every duplicate once in order even when all survive" {
  let edges : Array[BisectionInputEdge] = []
  for target in [2, 1, 2, 0, 1] {
    metrics_push_partition_test_edge(edges, 0, target)
  }
  let graph = make_bisection_graph(
    Array::make(3, metrics_partition_test_coordinate(0, 0, 0.01)),
    edges,
  )
  let original = graph.edges.copy()
  let visits : Array[Int32] = []
  let node = graph.nodes[0]
  let end = graph.remove_edges(node, edge => {
    visits.push(edge.graph_index)
    false
  })
  assert_eq(end, 5)
  assert_eq(visits, [0, 1, 2, 3, 4])
  visits.clear()
  let kept = graph.remove_edges(node, edge => {
    visits.push(edge.graph_index)
    visits.length() % 2 == 1
  })
  assert_eq(visits, [0, 1, 2, 3, 4])
  assert_eq(kept, 2)
  assert_eq(node.edges_end, kept)
  for index, old in [1, 3, 0, 2, 4] {
    assert_true(physical_equal(graph.edges[index], original[old]))
  }
}
