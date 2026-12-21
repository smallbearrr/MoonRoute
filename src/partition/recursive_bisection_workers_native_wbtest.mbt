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
  let result = RecursiveBisection::new(graph, 2, 1.1, 0.25, 2, 1, workers=8)
  assert_true(result.schedule_metrics.cuts >= 8)
  assert_eq(result.schedule_metrics.frontier_tasks, 8)
  assert_eq(result.schedule_metrics.worker_ms.length(), 8)
  assert_true(result.schedule_metrics.worker_ms[0] > 0.0)
}
