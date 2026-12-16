// MoonRoute infrastructure, no OSRM source.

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
          node.to_uint(),
          @partition.BisectionEdge::new(target=(node - 1).to_uint()),
        ),
      )
    }
    if node + 1 < node_count {
      edges.push(
        @partition.GraphConstructionWrapper::new(
          node.to_uint(),
          @partition.BisectionEdge::new(target=(node + 1).to_uint()),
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

///|
test "recursive bisection matches serial IDs on an irregular graph" {
  let node_count = 16
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[@partition.BisectionInputEdge] = []
  for node in 0..<node_count {
    let longitude = ((node * 7 + 3) % 17).to_double() / 1000.0
    let latitude = ((node * 11 + 5) % 19).to_double() / 1000.0
    coordinates.push(
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(longitude),
        @geo.FloatLatitude(latitude),
      ),
    )
    let targets = [
      (node + 1) % node_count,
      (node + node_count - 1) % node_count,
    ]
    for target in targets {
      if target != node {
        edges.push(
          @partition.GraphConstructionWrapper::new(
            node.to_uint(),
            @partition.BisectionEdge::new(target=target.to_uint()),
          ),
        )
      }
    }
  }
  let serial = @partition.RecursiveBisection::new(
    @partition.make_bisection_graph(coordinates, edges),
    4,
    1.1,
    0.25,
    3,
    1,
    workers=1,
  )
  let expected = serial.bisection_ids().to_owned()
  for workers in [2, 8] {
    let parallel = @partition.RecursiveBisection::new(
      @partition.make_bisection_graph(coordinates, edges),
      4,
      1.1,
      0.25,
      3,
      1,
      workers~,
    )
    assert_eq(parallel.bisection_ids().to_owned(), expected)
  }
}
