// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/bisection_graph.cpp

///|
struct TestGridEdge {
  source : @base.NodeID
  target : @base.NodeID
}

///|
pub impl BisectionSourceAndTarget for TestGridEdge with fn source(self) {
  self.source
}

///|
pub impl BisectionSourceAndTarget for TestGridEdge with fn target(self) {
  self.target
}

///|
fn grid_coordinates(
  rows : Int32,
  cols : Int32,
  step_size : Double,
) -> Array[@geo.Coordinate] {
  let coordinates : Array[@geo.Coordinate] = []
  for row in 0..<rows {
    for col in 0..<cols {
      coordinates.push(
        @geo.Coordinate::from_floating(
          @geo.FloatLongitude(col.to_double() * step_size),
          @geo.FloatLatitude(row.to_double() * step_size),
        ),
      )
    }
  }
  coordinates
}

///|
fn grid_edges(rows : Int32, cols : Int32) -> Array[TestGridEdge] {
  let edges : Array[TestGridEdge] = []
  for row in 0..<rows {
    for col in 0..<cols {
      let source = (row * cols + col).to_uint()
      if col > 0 {
        edges.push({ source, target: source - 1U, })
      }
      if col + 1 < cols {
        edges.push({ source, target: source + 1U, })
      }
      if row > 0 {
        edges.push({ source, target: source - cols.to_uint(), })
      }
      if row + 1 < rows {
        edges.push({ source, target: source + cols.to_uint(), })
      }
    }
  }
  edges
}

///|
fn expected_grid_coordinate(
  id : @base.NodeID,
  cols : Int32,
  step_size : Double,
) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude((id.to_int() % cols).to_double() * step_size),
    @geo.FloatLatitude((id.to_int() / cols).to_double() * step_size),
  )
}

///|
test "unit_tests/partitioner/bisection_graph.cpp::bisection_graph/access_nodes" {
  let rows = 10
  let cols = 4
  let step_size = 0.01
  let no_edges : Array[TestGridEdge] = []
  let graph = make_bisection_graph(
    grid_coordinates(rows, cols, step_size),
    adapt_to_bisection_edge(no_edges),
  )
  assert_eq(graph.number_of_nodes(), 40)

  let mut increasing = 0U
  for node in graph.nodes() {
    let id = graph.get_id(node)
    assert_eq(id, increasing)
    assert_eq(
      node.value.coordinate,
      expected_grid_coordinate(id, cols, step_size),
    )
    increasing += 1U
  }

  increasing = 0U
  for node in graph.nodes() {
    let id = graph.get_id(node)
    assert_eq(id, increasing)
    assert_eq(
      node.value.coordinate,
      expected_grid_coordinate(id, cols, step_size),
    )
    increasing += 1U
  }

  let mut node_id = 0
  for index in graph.begin()..<graph.end() {
    let node = graph.nodes()[index]
    let id = graph.get_id(node)
    assert_eq(id, node_id.to_uint())
    assert_eq(
      node.value.coordinate,
      expected_grid_coordinate(id, cols, step_size),
    )
    node_id += 1
  }

  node_id = 0
  for index in graph.c_begin()..<graph.c_end() {
    let node = graph.nodes()[index]
    let id = graph.get_id(node)
    assert_eq(id, node_id.to_uint())
    assert_eq(
      node.value.coordinate,
      expected_grid_coordinate(id, cols, step_size),
    )
    node_id += 1
  }
}

///|
test "unit_tests/partitioner/bisection_graph.cpp::bisection_graph/access_edges" {
  let rows = 10
  let cols = 4
  let edges = grid_edges(rows, cols)
  edges.sort_by((lhs, rhs) => lhs.source.compare(rhs.source))
  let graph = make_bisection_graph(
    grid_coordinates(rows, cols, 0.01),
    adapt_to_bisection_edge(edges),
  )

  assert_eq(graph.number_of_nodes(), 40)
  for node in graph.nodes() {
    let node_id = graph.get_id(node)
    for edge in graph.edges(node) {
      let (valid, adjacent_row, adjacent_col) = edge_target_checks(
        graph.number_of_nodes(),
        node_id,
        edge.value.target,
        cols,
      )
      assert_true(valid)
      assert_true(adjacent_row)
      assert_true(adjacent_col)
    }
    for edge_index in graph.begin_edges(node)..<graph.end_edges(node) {
      let (valid, adjacent_row, adjacent_col) = edge_target_checks(
        graph.number_of_nodes(),
        node_id,
        graph.edge(edge_index.to_uint()).value.target,
        cols,
      )
      assert_true(valid)
      assert_true(adjacent_row)
      assert_true(adjacent_col)
    }
    for edge in graph.edges(node_id) {
      let (valid, adjacent_row, adjacent_col) = edge_target_checks(
        graph.number_of_nodes(),
        node_id,
        edge.value.target,
        cols,
      )
      assert_true(valid)
      assert_true(adjacent_row)
      assert_true(adjacent_col)
    }
    for edge_index in graph.begin_edges(node_id)..<graph.end_edges(node_id) {
      let (valid, adjacent_row, adjacent_col) = edge_target_checks(
        graph.number_of_nodes(),
        node_id,
        graph.edge(edge_index.to_uint()).value.target,
        cols,
      )
      assert_true(valid)
      assert_true(adjacent_row)
      assert_true(adjacent_col)
    }
    for edge_id in graph.begin_edge_id(node_id)..<graph.end_edge_id(node_id) {
      let edge = graph.edge(edge_id)
      let (valid, adjacent_row, adjacent_col) = edge_target_checks(
        graph.number_of_nodes(),
        node_id,
        edge.value.target,
        cols,
      )
      assert_true(valid)
      assert_true(adjacent_row)
      assert_true(adjacent_col)
    }
  }
}

///|
fn edge_target_checks(
  number_of_nodes : Int32,
  node_id : @base.EdgeID,
  target : @base.NodeID,
  cols : Int32,
) -> (Bool, Bool, Bool) {
  let source_row = node_id.to_int() / cols
  let source_col = node_id.to_int() % cols
  let target_row = target.to_int() / cols
  let target_col = target.to_int() % cols
  (
    target < number_of_nodes.to_uint(),
    (source_row - target_row).abs() <= 1,
    (source_col - target_col).abs() <= 1,
  )
}
