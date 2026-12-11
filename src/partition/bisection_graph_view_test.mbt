// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/bisection_graph_view.cpp

///|
fn partition_test_coordinate(
  x : Int32,
  y : Int32,
  step : Double,
  lat_base~ : Double = 0.0,
) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(x.to_double() * step),
    @geo.FloatLatitude(lat_base + y.to_double() * step),
  )
}

///|
fn append_partition_test_grid(
  coordinates : Array[@geo.Coordinate],
  edges : Array[@partition.BisectionInputEdge],
  rows : Int32,
  cols : Int32,
  step : Double,
  lat_base~ : Double = 0.0,
) -> Unit {
  let id_base = coordinates.length()
  for row in 0..<rows {
    for col in 0..<cols {
      coordinates.push(partition_test_coordinate(col, row, step, lat_base~))
      let source = id_base + row * cols + col
      if col > 0 {
        push_partition_test_edge(edges, source, source - 1)
      }
      if col + 1 < cols {
        push_partition_test_edge(edges, source, source + 1)
      }
      if row > 0 {
        push_partition_test_edge(edges, source, source - cols)
      }
      if row + 1 < rows {
        push_partition_test_edge(edges, source, source + cols)
      }
    }
  }
}

///|
fn push_partition_test_edge(
  edges : Array[@partition.BisectionInputEdge],
  source : Int32,
  target : Int32,
) -> Unit {
  edges.push(
    @partition.GraphConstructionWrapper::new(
      source.reinterpret_as_uint(),
      @partition.BisectionEdge::new(target=target.reinterpret_as_uint()),
    ),
  )
}

///|
fn make_partition_test_graph(
  coordinates : Array[@geo.Coordinate],
  edges : Array[@partition.BisectionInputEdge],
) -> @partition.BisectionGraph {
  edges.sort_by((a, b) => a.source.compare(b.source))
  @partition.make_bisection_graph(coordinates, edges)
}

///|
fn make_split_test_graph(step : Double) -> @partition.BisectionGraph {
  let coordinates = []
  let edges = []
  append_partition_test_grid(coordinates, edges, 2, 4, step)
  // The permutation for the default fixture seed, 0xdeadbeef.
  let order = [
    19, 10, 12, 6, 2, 14, 11, 1, 18, 4, 0, 13, 16, 17, 8, 9, 3, 15, 5, 7,
  ]
  make_partition_test_graph(coordinates, order.map(i => edges[i]))
}

///|
test "unit_tests/partitioner/bisection_graph_view.cpp::graph_view/separate_left_right" {
  let step = 0.01
  let graph = make_split_test_graph(step)
  let state = @partition.RecursiveBisectionState::new(graph)
  let partition = [false, true, true, true, false, true, true, true]
  let center = state.apply_bisection(graph.begin(), graph.end(), 0, partition)
  let left = @partition.BisectionGraphView::new_range(
    graph,
    graph.begin(),
    center,
  )
  let right = @partition.BisectionGraphView::new_range(
    graph,
    center,
    graph.end(),
  )

  let left_coordinates = [(0, 0), (0, 1)]
  assert_eq(left.number_of_nodes(), 2)
  for index, node in left.nodes() {
    let id = left.get_id(node)
    let (x, y) = left_coordinates[index]
    assert_eq(node.value.coordinate, partition_test_coordinate(x, y, step))
    assert_true(id < left.number_of_nodes().reinterpret_as_uint())
    assert_eq(state.get_bisection_id(node.value.original_id), 0U)
    for edge in left.edges_of_node(node) {
      assert_true(
        edge.value.target < left.number_of_nodes().reinterpret_as_uint(),
      )
    }
  }

  let right_coordinates = [(1, 0), (2, 0), (3, 0), (1, 1), (2, 1), (3, 1)]
  assert_eq(right.number_of_nodes(), 6)
  for index, node in right.nodes() {
    assert_eq(state.get_bisection_id(node.value.original_id), 1U << 31)
    let id = right.get_id(node)
    let (x, y) = right_coordinates[index]
    assert_eq(node.value.coordinate, partition_test_coordinate(x, y, step))
    assert_true(id < right.number_of_nodes().reinterpret_as_uint())
    for edge in right.edges_of_node(node) {
      assert_true(
        edge.value.target < right.number_of_nodes().reinterpret_as_uint(),
      )
    }
  }
}

///|
test "unit_tests/partitioner/bisection_graph_view.cpp::graph_view/separate_top_bottom" {
  let step = 0.01
  let graph = make_split_test_graph(step)
  let state = @partition.RecursiveBisectionState::new(graph)
  let partition = [false, false, false, false, true, true, true, true]
  let center = state.apply_bisection(graph.begin(), graph.end(), 0, partition)
  let left = @partition.BisectionGraphView::new_range(
    graph,
    graph.begin(),
    center,
  )
  let right = @partition.BisectionGraphView::new_range(
    graph,
    center,
    graph.end(),
  )

  assert_eq(left.number_of_nodes(), 4)
  for node in left.nodes() {
    let id = left.get_id(node)
    let coordinate = partition_test_coordinate(id.reinterpret_as_int(), 0, step)
    assert_eq(node.value.coordinate, coordinate)
    assert_true(id < left.number_of_nodes().reinterpret_as_uint())
    assert_eq(state.get_bisection_id(node.value.original_id), 0U)
    for edge in left.edges_of_node(node) {
      assert_true(
        edge.value.target < left.number_of_nodes().reinterpret_as_uint(),
      )
    }
  }

  assert_eq(right.number_of_nodes(), 4)
  for node in right.nodes() {
    assert_eq(state.get_bisection_id(node.value.original_id), 1U << 31)
    let id = right.get_id(node)
    let coordinate = partition_test_coordinate(id.reinterpret_as_int(), 1, step)
    assert_eq(node.value.coordinate, coordinate)
    assert_true(id < right.number_of_nodes().reinterpret_as_uint())
    for edge in right.edges_of_node(node) {
      assert_true(
        edge.value.target < right.number_of_nodes().reinterpret_as_uint(),
      )
    }
  }
}

///|
test "unit_tests/partitioner/bisection_graph_view.cpp::graph_view/separate_top_bottom_copy" {
  let step = 0.01
  let graph = make_split_test_graph(step)
  let state = @partition.RecursiveBisectionState::new(graph)
  let partition = [false, false, false, false, true, true, true, true]
  let center = state.apply_bisection(graph.begin(), graph.end(), 0, partition)
  let total = @partition.BisectionGraphView::new_range(
    graph,
    graph.begin(),
    graph.end(),
  )
  let left = @partition.BisectionGraphView::from_view(
    total,
    total.begin(),
    center,
  )
  let right = @partition.BisectionGraphView::from_view(
    total,
    center,
    total.end(),
  )

  assert_eq(left.number_of_nodes(), 4)
  for node in left.nodes() {
    let id = left.get_id(node)
    let coordinate = partition_test_coordinate(id.reinterpret_as_int(), 0, step)
    assert_eq(node.value.coordinate, coordinate)
    assert_true(id < left.number_of_nodes().reinterpret_as_uint())
    assert_eq(state.get_bisection_id(node.value.original_id), 0U)
    for edge in left.edges(id) {
      assert_true(
        edge.value.target < left.number_of_nodes().reinterpret_as_uint(),
      )
    }
  }

  assert_eq(right.number_of_nodes(), 4)
  for index in 0..<right.number_of_nodes() {
    let id = index.reinterpret_as_uint()
    let node = right.node(id)
    assert_eq(state.get_bisection_id(node.value.original_id), 1U << 31)
    assert_eq(node.value.coordinate, partition_test_coordinate(index, 1, step))
    assert_true(id < right.number_of_nodes().reinterpret_as_uint())
    for edge in right.edges(id) {
      assert_true(
        edge.value.target < right.number_of_nodes().reinterpret_as_uint(),
      )
    }
  }
}
