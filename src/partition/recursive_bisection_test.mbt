// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/recursive_bisection.cpp

///|
test "unit_tests/partitioner/recursive_bisection.cpp::recursive_bisection/dividing_four_grid_cells" {
  let rows = 10
  let cols = 10
  let nodes_per_cell = rows * cols
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[TestGridEdge] = []
  for cell in 0..<4 {
    let x_offset = cell % 2 * cols
    let y_offset = cell / 2 * rows
    for row in 0..<rows {
      for col in 0..<cols {
        coordinates.push(
          @geo.Coordinate::from_floating(
            @geo.FloatLongitude((x_offset + col).to_double() * 0.01),
            @geo.FloatLatitude((y_offset + row).to_double() * 0.01),
          ),
        )
      }
    }
    let cell_edges = grid_edges(rows, cols)
    for edge in cell_edges {
      edges.push({
        source: edge.source + (cell * nodes_per_cell).to_uint(),
        target: edge.target + (cell * nodes_per_cell).to_uint(),
      })
    }
  }
  // Four bidirectional links join each neighboring pair of cells.
  for link in 0..<4 {
    let position = link * 2
    recursive_bisection_connect(
      edges,
      position.to_uint(),
      (nodes_per_cell + position + cols - 1).to_uint(),
    )
    recursive_bisection_connect(
      edges,
      (2 * nodes_per_cell + position).to_uint(),
      (3 * nodes_per_cell + position + cols - 1).to_uint(),
    )
    recursive_bisection_connect(
      edges,
      position.to_uint(),
      (2 * nodes_per_cell + (rows - 1) * cols + position).to_uint(),
    )
    recursive_bisection_connect(
      edges,
      (nodes_per_cell + position).to_uint(),
      (3 * nodes_per_cell + (rows - 1) * cols + position).to_uint(),
    )
  }
  edges.sort_by((lhs, rhs) => lhs.source.compare(rhs.source))
  let graph = @partition.make_bisection_graph(
    coordinates,
    @partition.adapt_to_bisection_edge(edges),
  )
  let bisection = @partition.RecursiveBisection::new(
    graph, 120, 1.1, 0.25, 10, 1,
  )
  let result = bisection.bisection_ids()

  let result_bytes = recursive_bisection_ids_bytes(result)
  for workers in [1, 2, 8] {
    let parallel_graph = @partition.make_bisection_graph(
      coordinates,
      @partition.adapt_to_bisection_edge(edges),
    )
    let parallel_bisection = @partition.RecursiveBisection::new(
      parallel_graph,
      120,
      1.1,
      0.25,
      10,
      1,
      workers~,
    )
    let parallel_ids = parallel_bisection.bisection_ids()
    assert_eq(parallel_ids.to_owned(), result.to_owned())
    assert_eq(recursive_bisection_ids_bytes(parallel_ids), result_bytes)
  }

  for cell in 0..<4 {
    let first_id = result[cell * nodes_per_cell]
    for node in 0..<nodes_per_cell {
      assert_eq(result[cell * nodes_per_cell + node], first_id)
    }
  }
  for lhs in 0..<4 {
    for rhs in 0..<4 {
      assert_true(
        lhs == rhs ||
        result[lhs * nodes_per_cell] != result[rhs * nodes_per_cell],
      )
    }
  }
}

///|
fn recursive_bisection_ids_bytes(
  ids : ArrayView[@base.BisectionID],
) -> Array[Byte] {
  let bytes : Array[Byte] = []
  for id in ids {
    for shift in 0..<4 {
      bytes.push(((id >> (shift * 8)) & 255U).to_byte())
    }
  }
  bytes
}

///|
fn recursive_bisection_connect(
  edges : Array[TestGridEdge],
  source : @base.NodeID,
  target : @base.NodeID,
) -> Unit {
  edges.push({ source, target, })
  edges.push({ source: target, target: source, })
}
