// MoonRoute infrastructure, no OSRM source.

///|
priv struct DinicMetrics {
  allocations : Int32
  reset_touched : Int32
  edge_checks : Int64
  writes : Int64
  peak_states : Int32
}

///|
fn FlowNeighbors::metrics(self : FlowNeighbors) -> DinicMetrics {
  {
    allocations: self.allocations,
    reset_touched: self.reset_touched,
    edge_checks: self.edge_checks,
    writes: self.writes,
    peak_states: self.peak_states,
  }
}

///|
// The test-facing variant exposes counters from the same workspace used by
// production. This keeps instrumentation out of the public API while making
// sparse-state and reset behavior observable in package tests.
fn dinic_call_with_workspace_metrics(
  view : BisectionGraphView,
  source_nodes : SourceSinkNodes,
  sink_nodes : SourceSinkNodes,
  workspace : DinicWorkspace,
) -> (MinCut, DinicMetrics) {
  let index = workspace.flow.prepare(view)
  let cut = dinic_run(index, source_nodes, sink_nodes, workspace, true)
  (cut, workspace.flow.metrics())
}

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
  assert_eq(first_metrics.writes, (node_count - 1).to_int64())
  assert_eq(workspace.flow.states.length(), edges.length())
  assert_eq(workspace.flow.prepare(view).slots.length(), edges.length())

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
    "first_writes=\{first_metrics.writes}, peak_states=\{first_metrics.peak_states}, " +
    "peak_ram_before=\{peak_before}, peak_ram_after=\{peak_after}, " +
    "peak_ram_delta=\{peak_after - peak_before}, " +
    "cut_flags_true=\{cut.num_nodes_source}, cut_edges=\{cut.num_edges}, " +
    "repeat_allocations=\{allocations}, repeat_usec=\{timings}",
  )
}

///|
test "dinic workspace reuses slots across changing terminal slopes" {
  let coordinates = Array::makei(16, i => {
    metrics_partition_test_coordinate(i % 4, i / 4, 0.01)
  })
  let edges : Array[BisectionInputEdge] = []
  for i in 0..<16 {
    metrics_push_partition_test_edge(edges, i, (i + 1) % 16)
    metrics_push_partition_test_edge(edges, i, (i + 15) % 16)
  }
  let view = BisectionGraphView::new(make_bisection_graph(coordinates, edges))
  let scratch = InertialFlowScratch::new(16)
  let index = DinicIndex::new(view)
  let reference = MapDinicWorkspace::new(view.number_of_nodes())
  for slope in [-1.0, -0.5, 0.0, 0.5, 1.0, -1.0] {
    let cut = inertial_cut_for_slope(view, index, 0.25, slope, scratch)
    let (baseline, metrics) = map_dinic_call_with_workspace_metrics(
      view,
      scratch.sources,
      scratch.sinks,
      reference,
    )
    assert_eq(cut.num_edges, baseline.num_edges)
    assert_eq(cut.num_nodes_source, baseline.num_nodes_source)
    assert_eq(cut.flags, baseline.flags)
    assert_true(metrics.edge_checks > 0L)
    assert_true(metrics.peak_states > 0)
    assert_eq(
      metrics.allocations - metrics.reset_touched,
      reference.flow.states.length(),
    )
  }
  assert_eq(scratch.flow.flow.edge_checks, 0L)
  assert_eq(scratch.flow.flow.writes, 0L)
  assert_eq(scratch.flow.flow.reset_touched, 0)
}

///|
test "dinic workspace invalidates slots after same-range adjacency remap" {
  let coordinates = Array::make(
    4,
    metrics_partition_test_coordinate(0, 0, 0.01),
  )
  let edges : Array[BisectionInputEdge] = []
  for i in 0..<4 {
    metrics_push_partition_test_edge(edges, i, i ^ 1)
  }
  let graph = make_bisection_graph(coordinates, edges)
  let view = BisectionGraphView::new(graph)
  let workspace = DinicWorkspace::new(4)
  let sources = SourceSinkNodes::new(4)
  let sinks = SourceSinkNodes::new(4)
  sources.insert(0U)
  sinks.insert(2U)
  let before = dinic_call_with_workspace(view, sources, sinks, workspace)
  assert_eq(before.num_edges, 0)
  let original = workspace.flow.prepare(view)
  assert_true(physical_equal(original, workspace.flow.prepare(view)))

  // Turn 0--1 and 2--3 into 0--2 and 1--3 without moving any edge range.
  let mapping : FixedArray[UInt32] = [3U, 2U, 1U, 0U]
  for node in graph.nodes() {
    remap_bisection_edges(graph, node, mapping)
  }
  let rebuilt = workspace.flow.prepare(view)
  assert_false(physical_equal(original, rebuilt))
  assert_eq(rebuilt.slots[0] ^ 1, rebuilt.slots[2])
  let cut = dinic_call_with_workspace(view, sources, sinks, workspace)
  let baseline = DinicMaxFlow::new().call(view, sources, sinks)
  assert_eq(cut.num_edges, 1)
  assert_eq(cut.num_edges, baseline.num_edges)
  assert_eq(cut.num_nodes_source, baseline.num_nodes_source)
  assert_eq(cut.flags, baseline.flags)
}

///|
priv struct DinicMeasurement {
  cut : MinCut
  cold_usec : Int64
  median_usec : Int64
  peak_before : UInt64
  peak_after : UInt64
}

///|
// Include workspace creation in the cold run. Both implementations reuse
// their own workspace for five further cuts on exactly the same view.
fn[Workspace] measure_dinic(
  view : BisectionGraphView,
  sources : SourceSinkNodes,
  sinks : SourceSinkNodes,
  create : (Int32) -> Workspace,
  run : (BisectionGraphView, SourceSinkNodes, SourceSinkNodes, Workspace) -> MinCut,
) -> DinicMeasurement raise {
  let peak_before = @platform.peak_ram_used_in_bytes()
  let timer = @platform.Timer::start()
  let workspace = create(view.number_of_nodes())
  let first = run(view, sources, sinks, workspace)
  let cold_usec = timer.stop().usec()
  let timings = []
  for _ in 0..<5 {
    let timer = @platform.Timer::start()
    let cut = run(view, sources, sinks, workspace)
    timings.push(timer.stop().usec())
    assert_eq(cut.flags, first.flags)
    assert_eq(cut.num_edges, first.num_edges)
    assert_eq(cut.num_nodes_source, first.num_nodes_source)
  }
  let peak_after = @platform.peak_ram_used_in_bytes()
  timings.sort()
  {
    cut: first,
    cold_usec,
    median_usec: timings[timings.length() / 2],
    peak_before,
    peak_after,
  }
}

///|
test "dinic fixed workload on grids and a sparse chain" {
  for (width, height) in [(32, 32), (64, 64), (1, 32768)] {
    let count = width * height
    let coordinates = Array::make(
      count,
      metrics_partition_test_coordinate(0, 0, 0.01),
    )
    let edges : Array[BisectionInputEdge] = []
    for i in 0..<count {
      if i >= width {
        metrics_push_partition_test_edge(edges, i, i - width)
      }
      if i % width > 0 {
        metrics_push_partition_test_edge(edges, i, i - 1)
      }
      if i % width + 1 < width {
        metrics_push_partition_test_edge(edges, i, i + 1)
      }
      if i + width < count {
        metrics_push_partition_test_edge(edges, i, i + width)
      }
    }
    let view = BisectionGraphView::new(make_bisection_graph(coordinates, edges))
    let sources = SourceSinkNodes::new(count)
    let sinks = SourceSinkNodes::new(count)
    for i in 0..<width {
      sources.insert(i.reinterpret_as_uint())
      sinks.insert((count - width + i).reinterpret_as_uint())
    }
    let baseline = measure_dinic(
      view,
      sources,
      sinks,
      MapDinicWorkspace::new,
      map_dinic_call_with_workspace,
    )
    let indexed = measure_dinic(
      view,
      sources,
      sinks,
      DinicWorkspace::new,
      dinic_call_with_workspace,
    )
    let first = indexed.cut
    assert_eq(first.num_edges, width)
    assert_eq(first.num_nodes_source, width)
    assert_eq(first.flags, Array::makei(count, i => i < width))
    assert_eq(first.flags, baseline.cut.flags)
    assert_eq(first.num_edges, baseline.cut.num_edges)
    assert_eq(first.num_nodes_source, baseline.cut.num_nodes_source)
    // RSS is a process high-water mark. Report both boundaries for each run.
    println(
      "dinic \{width}x\{height} map_cold_usec=\{baseline.cold_usec} " +
      "indexed_cold_usec=\{indexed.cold_usec} " +
      "map_median_usec=\{baseline.median_usec} indexed_median_usec=\{indexed.median_usec} " +
      "map_process_peak_bytes=\{baseline.peak_before},\{baseline.peak_after} " +
      "indexed_process_peak_bytes=\{indexed.peak_before},\{indexed.peak_after}",
    )
  }
}

///|
test "dinic cancels and reinserts flow without resetting the slot twice" {
  let flow = FlowNeighbors::new()
  flow.collect_metrics = true
  flow.clear(2)
  flow.augment(0)
  assert_true(flow.contains_slot(0))
  assert_false(flow.contains_slot(1))
  flow.augment(1)
  assert_false(flow.contains_slot(0))
  assert_false(flow.contains_slot(1))
  flow.augment(0)
  assert_true(flow.contains_slot(0))
  assert_eq(flow.writes, 3L)
  assert_eq(flow.allocations, 1)
  flow.clear(2)
  assert_eq(flow.reset_touched, 1)
  assert_false(flow.contains_slot(0))
}
