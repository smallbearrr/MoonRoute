// MoonRoute infrastructure, no OSRM source.

///|
fn metrics_partition_test_coordinate(
  lon : Int32,
  lat : Int32,
  step : Double,
) -> @geo.Coordinate {
  @geo.Coordinate::from_floating(
    @geo.FloatLongitude(lon.to_double() * step),
    @geo.FloatLatitude(lat.to_double() * step),
  )
}

///|
fn metrics_push_partition_test_edge(
  edges : Array[BisectionInputEdge],
  source : Int32,
  target : Int32,
) -> Unit {
  edges.push(
    GraphConstructionWrapper::new(
      source.reinterpret_as_uint(),
      BisectionEdge::new(target=target.reinterpret_as_uint()),
    ),
  )
}

///|
test "dinic sparse residual state handles 32k node chain with measured metrics" {
  let node_count = 32768
  let coordinates = Array::make(
    node_count,
    metrics_partition_test_coordinate(0, 0, 0.01),
  )
  let edges : Array[BisectionInputEdge] = []
  for node in 0..<(node_count - 1) {
    metrics_push_partition_test_edge(edges, node, node + 1)
    metrics_push_partition_test_edge(edges, node + 1, node)
  }
  let graph = make_bisection_graph(coordinates, edges)
  let view = BisectionGraphView::new(graph)
  let sources = SourceSinkNodes::new(node_count)
  let sinks = SourceSinkNodes::new(node_count)
  sources.insert(0)
  sinks.insert((node_count - 1).reinterpret_as_uint())
  let peak_before = @platform.peak_ram_used_in_bytes()
  let workspace = DinicWorkspace::new(node_count)
  let (cut, first_metrics) = dinic_call_with_workspace_metrics(
    view, sources, sinks, workspace,
  )
  assert_eq(cut.num_edges, 1)
  assert_eq(cut.num_nodes_source, 1)
  assert_true(cut.flags[0])
  assert_false(cut.flags[node_count - 1])
  assert_true(first_metrics.allocations > 0)
  assert_true(first_metrics.allocations <= (node_count - 1) * 2)
  assert_true(first_metrics.edge_checks > 0L)

  let timings : Array[Int64] = []
  let allocations : Array[Int32] = []
  let reset_touched : Array[Int32] = []
  let edge_checks : Array[Int64] = []
  let mut previous_allocations = first_metrics.allocations
  let mut previous_reset_touched = first_metrics.reset_touched
  let mut previous_edge_checks = first_metrics.edge_checks
  for _ in 0..<3 {
    let timer = @platform.Timer::start()
    let (repeated, metrics) = dinic_call_with_workspace_metrics(
      view, sources, sinks, workspace,
    )
    timings.push(timer.stop().usec())
    assert_eq(repeated.num_edges, cut.num_edges)
    assert_eq(repeated.num_nodes_source, cut.num_nodes_source)
    assert_eq(repeated.flags, cut.flags)
    allocations.push(metrics.allocations - previous_allocations)
    reset_touched.push(metrics.reset_touched - previous_reset_touched)
    edge_checks.push(metrics.edge_checks - previous_edge_checks)
    previous_allocations = metrics.allocations
    previous_reset_touched = metrics.reset_touched
    previous_edge_checks = metrics.edge_checks
  }
  let peak_after = @platform.peak_ram_used_in_bytes()
  assert_eq(reset_touched[0], first_metrics.allocations)
  assert_true(allocations[0] > 0)
  assert_true(reset_touched.all(value => value > 0))
  assert_true(edge_checks.all(value => value > 0L))
  println(
    "dinic sparse 32768 metrics: allocations=\{first_metrics.allocations}, " +
    "reset_touched=\{reset_touched}, edge_checks=\{edge_checks}, " +
    "peak_states=\{first_metrics.peak_states}, " +
    "peak_ram_before=\{peak_before}, peak_ram_after=\{peak_after}, " +
    "peak_ram_delta=\{peak_after - peak_before}, " +
    "cut_flags_true=\{cut.num_nodes_source}, cut_edges=\{cut.num_edges}, " +
    "repeat_allocations=\{allocations}, repeat_usec=\{timings}",
  )
}
