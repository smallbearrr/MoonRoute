// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/scc_integration.cpp

///|
test "unit_tests/partitioner/scc_integration.cpp::scc_integration/graph_views_on_components" {
  let step = 0.01
  let rows = 1
  let cols = 10
  let num_components = 10
  let coordinates = []
  let edges = []
  for i in 0..<num_components {
    append_partition_test_grid(
      coordinates,
      edges,
      rows,
      cols,
      step,
      lat_base=i.to_double() * step,
    )
    if i + 1 < num_components {
      coordinates.push(
        partition_test_coordinate(
          1,
          1,
          0.5 * step,
          lat_base=(i + 1).to_double() * step,
        ),
      )
    }
  }
  let graph = make_partition_test_graph(coordinates, edges)
  let state = @partition.RecursiveBisectionState::new(graph)
  let views = state.pre_partition_with_scc(2)
  assert_eq(views.length(), num_components + 1)

  let to_component_id = (node : @partition.BisectionGraphNode) => {
    node.value.original_id / (rows * cols + 1).reinterpret_as_uint()
  }
  for comp in 0..<num_components {
    let view = views[comp]
    assert_true(view.number_of_nodes() == 10)
    let expected_component_id = to_component_id(view.node(0U))
    let nodes = view.nodes()
    assert_true(
      nodes.iter().all(node => to_component_id(node) == expected_component_id),
    )
    for node in nodes {
      for edge in view.edges_of_node(node) {
        assert_true(
          edge.value.target < view.number_of_nodes().reinterpret_as_uint(),
        )
      }
    }
  }
  assert_true(views[views.length() - 1].number_of_nodes() == 9)
}

///|
test "a subrange cut preserves its SCC prefix and remaps edge targets" {
  let coordinates = Array::makei(7, index => {
    partition_test_coordinate(index, 0, 0.01)
  })
  let edges = []
  for (from, to) in [(0, 2), (2, 4), (1, 3), (3, 5), (5, 6)] {
    push_partition_test_edge(edges, from, to)
    push_partition_test_edge(edges, to, from)
  }
  let graph = make_partition_test_graph(coordinates, edges)
  let state = @partition.RecursiveBisectionState::new(graph)
  let views = state.pre_partition_with_scc(1)
  assert_eq(views.length(), 3)
  assert_eq(views[2].number_of_nodes(), 0)
  let depth = state.scc_depth()
  assert_eq(depth, 2U)
  let ids = state.bisection_ids()
  let prefix = 1U << 30
  assert_eq(ids.to_owned(), [0U, prefix, 0U, prefix, 0U, prefix, prefix])

  let component = views[1]
  let cut = state.apply_bisection(
    component.begin(),
    component.end(),
    depth.reinterpret_as_int(),
    [false, true, true, false],
  )
  let left = @partition.BisectionGraphView::from_view(
    component,
    component.begin(),
    cut,
  )
  let right = @partition.BisectionGraphView::from_view(
    component,
    cut,
    component.end(),
  )
  assert_eq(
    left.nodes().iter().map(node => node.value.original_id).to_array(),
    [1U, 6U],
  )
  assert_eq(
    right.nodes().iter().map(node => node.value.original_id).to_array(),
    [3U, 5U],
  )
  assert_true(left.edges(0U).is_empty())
  assert_true(left.edges(1U).is_empty())
  assert_eq(right.edges(0U).iter().map(edge => edge.value.target).to_array(), [
    1U,
  ])
  assert_eq(right.edges(1U).iter().map(edge => edge.value.target).to_array(), [
    0U,
  ])
  let right_id = prefix | (1U << 29)
  assert_eq(ids.to_owned(), [0U, prefix, 0U, right_id, 0U, right_id, prefix])
}
