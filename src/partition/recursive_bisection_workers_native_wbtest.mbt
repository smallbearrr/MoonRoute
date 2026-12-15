// MoonRoute infrastructure, no OSRM source.

///|
test "recursive bisection frontier starts each requested worker" {
  let node_count = 16
  let coordinates : Array[@geo.Coordinate] = []
  let edges : Array[BisectionInputEdge] = []
  for node in 0..<node_count {
    let component = node / 2
    let longitude = component.to_double() * 0.1 + (node % 2).to_double() * 0.01
    coordinates.push(
      @geo.Coordinate::from_floating(
        @geo.FloatLongitude(longitude),
        @geo.FloatLatitude(0.0),
      ),
    )
    if node % 2 == 0 {
      edges.push(
        GraphConstructionWrapper::new(
          node.to_uint(),
          BisectionEdge::new(target=(node + 1).to_uint()),
        ),
      )
    } else {
      edges.push(
        GraphConstructionWrapper::new(
          node.to_uint(),
          BisectionEdge::new(target=(node - 1).to_uint()),
        ),
      )
    }
  }
  let graph = make_bisection_graph(coordinates, edges)
  let state = RecursiveBisectionState::new(graph)
  let components = state.pre_partition_with_scc(1)
  let frontier : Array[BisectionTask] = []
  for index in 0..<(components.length() - 1) {
    prepare_bisection_frontier(
      graph,
      state,
      components[index],
      state.scc_depth().reinterpret_as_int(),
      1,
      1.1,
      0.25,
      2,
      8,
      frontier,
    )
  }
  assert_true(frontier.length() >= 8)
  let process_count = process_bisection_frontier(
    graph, state, frontier, 8, 1, 1.1, 0.25, 2,
  )
  assert_eq(process_count, 8)
}
