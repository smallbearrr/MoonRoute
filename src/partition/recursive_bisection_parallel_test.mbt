// MoonRoute infrastructure, no OSRM source.

///|
test "recursive bisection keeps byte-identical IDs on a large generated graph" {
  let node_count = 72
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[@partition.BisectionInputEdge] = []
  let mut random_state = 0x13579BDFU
  for node in 0..<node_count {
    random_state = random_state * 1664525U + 1013904223U
    let longitude = (random_state % 36000U).to_double() / 1000.0 - 180.0
    random_state = random_state * 1664525U + 1013904223U
    let latitude = (random_state % 16000U).to_double() / 1000.0 - 80.0
    coordinates.push(
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(longitude),
        @geo.FloatLatitude(latitude),
      ),
    )
    let component_start = node / 9 * 9
    let next = component_start + (node + 1) % 9
    edges.push(
      @partition.GraphConstructionWrapper::new(
        node.reinterpret_as_uint(),
        @partition.BisectionEdge::new(target=next.reinterpret_as_uint()),
      ),
    )
    edges.push(
      @partition.GraphConstructionWrapper::new(
        next.reinterpret_as_uint(),
        @partition.BisectionEdge::new(target=node.reinterpret_as_uint()),
      ),
    )
    for _ in 0..<1 {
      random_state = random_state * 1664525U + 1013904223U
      let target = component_start + (random_state % 9U).reinterpret_as_int()
      if target != node {
        edges.push(
          @partition.GraphConstructionWrapper::new(
            node.reinterpret_as_uint(),
            @partition.BisectionEdge::new(target=target.reinterpret_as_uint()),
          ),
        )
        edges.push(
          @partition.GraphConstructionWrapper::new(
            target.reinterpret_as_uint(),
            @partition.BisectionEdge::new(target=node.reinterpret_as_uint()),
          ),
        )
      }
    }
  }
  edges.sort_by((left, right) => left.source.compare(right.source))
  let expected = @partition.RecursiveBisection::new(
      @partition.make_bisection_graph(coordinates, edges),
      4,
      1.1,
      0.25,
      2,
      1,
      workers=1,
    )
    .bisection_ids()
    .to_owned()
  assert_true(expected.iter().any(id => id != expected[0]))
  // IDs recorded for this fixture before changing the cut implementation.
  assert_eq(expected, [
    0x08000000U, 0x08000000U, 0x02000000U, 0x01000000U, 0x04000000U, 0x01000000U,
    0x00000000U, 0x00000000U, 0x08000000U, 0x18000000U, 0x18000000U, 0x18800000U,
    0x19000000U, 0x10000000U, 0x10000000U, 0x1A000000U, 0x18000000U, 0x1C000000U,
    0x28000000U, 0x28000000U, 0x28000000U, 0x20000000U, 0x2C000000U, 0x20000000U,
    0x2A000000U, 0x2A000000U, 0x2A000000U, 0x32000000U, 0x32000000U, 0x38000000U,
    0x3C000000U, 0x38000000U, 0x38000000U, 0x30000000U, 0x30000000U, 0x34000000U,
    0x44000000U, 0x42000000U, 0x43000000U, 0x43000000U, 0x48000000U, 0x42000000U,
    0x42000000U, 0x40000000U, 0x48000000U, 0x52000000U, 0x58000000U, 0x52000000U,
    0x52000000U, 0x54000000U, 0x50000000U, 0x58000000U, 0x50000000U, 0x50000000U,
    0x68000000U, 0x64000000U, 0x62000000U, 0x61800000U, 0x61000000U, 0x61000000U,
    0x61000000U, 0x60000000U, 0x68000000U, 0x78000000U, 0x72000000U, 0x72800000U,
    0x72000000U, 0x74000000U, 0x73000000U, 0x78000000U, 0x72800000U, 0x70000000U,
  ])
  let expected_bytes = recursive_bisection_ids_bytes(expected[:])

  for workers in [2, 8] {
    let actual = @partition.RecursiveBisection::new(
      @partition.make_bisection_graph(coordinates, edges),
      4,
      1.1,
      0.25,
      2,
      1,
      workers~,
    ).bisection_ids()
    assert_eq(actual.to_owned(), expected)
    assert_eq(recursive_bisection_ids_bytes(actual), expected_bytes)
  }
}

///|
test "parallel inertial flow keeps the empty result when no cut wins" {
  let coordinate = @geo.Coordinate::new(
    @geo.FixedLongitude(0),
    @geo.FixedLatitude(0),
  )
  let graph = @partition.make_bisection_graph([coordinate], [])
  let view = @partition.BisectionGraphView::new(graph)
  for workers in [1, 2, 8] {
    let cut = @partition.compute_inertial_flow_cut(view, 8, 1.1, 0.25, workers~)
    assert_eq(cut.num_nodes_source, 0)
    assert_eq(cut.num_edges, -1)
    assert_true(cut.flags.is_empty())
  }
}

///|
test "recursive bisection keeps the root cut for a small component" {
  let node_count = 8
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[@partition.BisectionInputEdge] = []
  for node in 0..<node_count {
    coordinates.push(
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(node.to_double() * 0.01),
        @geo.FloatLatitude(0.0),
      ),
    )
    if node > 0 {
      edges.push(
        @partition.GraphConstructionWrapper::new(
          node.reinterpret_as_uint(),
          @partition.BisectionEdge::new(target=(node - 1).reinterpret_as_uint()),
        ),
      )
    }
    if node + 1 < node_count {
      edges.push(
        @partition.GraphConstructionWrapper::new(
          node.reinterpret_as_uint(),
          @partition.BisectionEdge::new(target=(node + 1).reinterpret_as_uint()),
        ),
      )
    }
  }
  let serial = @partition.RecursiveBisection::new(
    @partition.make_bisection_graph(coordinates, edges),
    16,
    1.1,
    0.25,
    4,
    1,
    workers=1,
  )
  let expected = serial.bisection_ids().to_owned()
  assert_true(expected.iter().any(id => id != expected[0]))

  for workers in [2, 8] {
    let parallel = @partition.RecursiveBisection::new(
      @partition.make_bisection_graph(coordinates, edges),
      16,
      1.1,
      0.25,
      4,
      1,
      workers~,
    )
    assert_eq(parallel.bisection_ids().to_owned(), expected)
  }
}
