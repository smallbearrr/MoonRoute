// MoonRoute infrastructure, no OSRM source.

///|
fn cell_metric_fingerprint(metrics : Array[@mld_data.CellMetric]) -> UInt64 {
  let mut fingerprint = 14695981039346656037UL
  for metric in metrics {
    let weights = metric.weights()
    let durations = metric.durations()
    let distances = metric.distances()
    for index in 0..<weights.size() {
      let weight = weights[index].value().reinterpret_as_uint().to_uint64()
      let duration = durations[index].value().reinterpret_as_uint().to_uint64()
      let distance = distances[index].value().reinterpret_as_uint().to_uint64()
      for value in [weight, duration, distance] {
        for byte_index in 0..<4 {
          let byte = (value >> (byte_index * 8)) & 255UL
          fingerprint = (fingerprint ^ byte) * 1099511628211UL
        }
      }
    }
  }
  fingerprint
}

///|
priv struct BenchmarkTiming {
  wall_microseconds : Int64
  cpu_microseconds : Int64?
  metrics : Array[@mld_data.CellMetric]
}

///|
priv struct DiagnosticCostTotals {
  attempts : Int32
  successes : Int32
  visited_nodes : UInt64
  scanned_edges : UInt64
  failed_scans : UInt64
  scratch_nodes : UInt64
  scratch_bytes : UInt64
  path_copies : UInt64
  path_copy_bytes : UInt64
}

///|
fn diagnostic_cost_totals(
  diagnostics : Array[CellSearchDiagnostics],
) -> DiagnosticCostTotals {
  let mut attempts = 0
  let mut successes = 0
  let mut visited_nodes = 0UL
  let mut scanned_edges = 0UL
  let mut failed_scans = 0UL
  let mut scratch_nodes = 0UL
  let mut scratch_bytes = 0UL
  let mut path_copies = 0UL
  let mut path_copy_bytes = 0UL
  for diagnostic in diagnostics {
    visited_nodes += diagnostic.visited_nodes
    scanned_edges += diagnostic.scanned_edges
    failed_scans += diagnostic.shared_search_failed_scans
    scratch_nodes += diagnostic.shared_scratch_nodes
    scratch_bytes += diagnostic.shared_scratch_bytes
    path_copies += diagnostic.shared_path_copies
    path_copy_bytes += diagnostic.shared_path_copy_bytes
    if diagnostic.shared_search_attempted {
      attempts += 1
      if diagnostic.shared_search_failed_scans == 0UL {
        successes += 1
      }
    }
  }
  {
    attempts,
    successes,
    visited_nodes,
    scanned_edges,
    failed_scans,
    scratch_nodes,
    scratch_bytes,
    path_copies,
    path_copy_bytes,
  }
}

///|
fn benchmark_cpu_elapsed(start : Int64?, end : Int64?) -> Int64? {
  match (start, end) {
    (Some(start), Some(end)) => Some(end - start)
    _ => None
  }
}

///|
fn benchmark_median(values : Array[Int64]) -> Int64 {
  if values.is_empty() {
    0L
  } else {
    values.sort()
    values[values.length() / 2]
  }
}

///|
fn benchmark_customize(
  graph : @mld_data.MultiLevelEdgeBasedGraph,
  storage : @mld_data.CellStorage,
  customizer : CellCustomizer,
  filters : Array[Array[Bool]],
) -> BenchmarkTiming raise {
  let wall_start = @bench.monotonic_clock_start()
  let cpu_start = @sys.spmd_cpu_time_microseconds()
  let metrics = customize_filtered_metrics(
    graph, storage, customizer, filters, 1,
  )
  let wall_microseconds = @bench.monotonic_clock_end(wall_start).to_int64()
  let cpu_microseconds = benchmark_cpu_elapsed(
    cpu_start,
    @sys.spmd_cpu_time_microseconds(),
  )
  { wall_microseconds, cpu_microseconds, metrics, }
}

///|
fn benchmark_samples(
  graph : @mld_data.MultiLevelEdgeBasedGraph,
  storage : @mld_data.CellStorage,
  customizer : CellCustomizer,
  filters : Array[Array[Bool]],
) -> (Array[Int64], Array[Int64], UInt64) raise {
  let wall = []
  let cpu = []
  let mut fingerprint = 0UL
  for sample in 0..<6 {
    let timing = benchmark_customize(graph, storage, customizer, filters)
    if sample >= 1 {
      wall.push(timing.wall_microseconds)
      match timing.cpu_microseconds {
        Some(value) => cpu.push(value)
        None => ()
      }
    }
    if sample == 5 {
      fingerprint = cell_metric_fingerprint(timing.metrics)
    }
  }
  (wall, cpu, fingerprint)
}

///|
fn branching_failure_fixture() -> (
  @mld_data.MultiLevelPartitionImpl,
  @mld_data.CellStorageImpl,
  @mld_data.MultiLevelEdgeBasedGraph,
) raise {
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    [
      Array::makei(16, node => (node / 8).reinterpret_as_uint())[:],
      Array::makei(16, node => (node / 16).reinterpret_as_uint())[:],
    ],
    [2U, 1U],
  )
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  let add = (source, target, forward, backward) => {
    let data = @mld_data.EdgeBasedGraphEdgeData::with_values(
      edges.length().reinterpret_as_uint(),
      @base.to_alias(1),
      @base.to_alias(1.0F),
      @base.to_alias(1),
      forward,
      backward,
    )
    edges.push({ source, target, data, })
  }
  // Three source nodes share a prefix. Node 4 branches, which cheaply rejects
  // the shared-search probe after a deliberately high-failure scan.
  add(0U, 4U, true, false)
  add(1U, 4U, true, false)
  add(2U, 4U, true, false)
  add(4U, 5U, true, false)
  add(4U, 6U, true, false)
  add(5U, 3U, true, false)
  add(6U, 3U, true, false)
  add(3U, 5U, false, true)
  add(0U, 8U, true, false)
  add(1U, 8U, true, false)
  add(2U, 8U, true, false)
  add(3U, 8U, false, true)
  add(8U, 9U, true, true)
  add(9U, 8U, true, true)
  let dynamic = @mld_data.DynamicEdgeBasedGraph::from_edges(16U, edges[:])
  (
    partition,
    @mld_data.CellStorageImpl::from_partition(partition, dynamic),
    @mld_data.MultiLevelGraph::new(partition, 16U, edges[:]),
  )
}

///|
test "single worker cell customization benchmark" {
  let node_count = 8192U
  let partitions = [32, 128, 512].map(cell_size => {
    Array::makei(node_count.reinterpret_as_int(), node => {
      (node / cell_size).reinterpret_as_uint()
    })[:]
  })
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    partitions[:],
    [256, 64, 16],
  )
  let edges = random_cell_metric_graph(node_count)
  let storage = @mld_data.CellStorageImpl::from_partition(
    partition,
    @mld_data.DynamicEdgeBasedGraph::from_edges(node_count, edges[:]),
  )
  let graph = @mld_data.MultiLevelGraph::new(partition, node_count, edges[:])
  let filters = [
    Array::make(node_count.reinterpret_as_int(), true),
    Array::makei(node_count.reinterpret_as_int(), node => node % 13 != 0),
  ]

  let diagnostics_off = CellCustomizer::new(partition)
  let (off_wall, off_cpu, off_fingerprint) = benchmark_samples(
    graph, storage, diagnostics_off, filters,
  )
  let diagnostics_on = CellCustomizer::new(partition)
  diagnostics_on.enable_search_stats()
  let (on_wall, on_cpu, on_fingerprint) = benchmark_samples(
    graph, storage, diagnostics_on, filters,
  )
  let shared_on = CellCustomizer::new(partition)
  shared_on.enable_search_stats()
  shared_on.enable_shared_reverse_search()
  let (shared_wall, shared_cpu, shared_fingerprint) = benchmark_samples(
    graph, storage, shared_on, filters,
  )
  println(
    "diagnostics-off median: wall=\{benchmark_median(off_wall)} us, cpu=\{benchmark_median(off_cpu)} us",
  )
  println(
    "diagnostics-on median: wall=\{benchmark_median(on_wall)} us, cpu=\{benchmark_median(on_cpu)} us",
  )
  println(
    "shared-search-on median: wall=\{benchmark_median(shared_wall)} us, cpu=\{benchmark_median(shared_cpu)} us",
  )
  let off_wall_median = benchmark_median(off_wall)
  // Fixed-seed medians captured with the same 8192-node fixture. The prior version kept
  // per-cell statistics on the production path. The 0e424f4 parent had the
  // plain forward search. The recovery booleans expose the direct baseline result
  // without making a wall-clock sample flaky under host load.
  let m0099_wall_reference = 47329L
  let m0099_cpu_reference = 47217L
  let parent_wall_reference = 31460L
  let parent_cpu_reference = 31393L
  println(
    "fixed-seed baseline comparison: current=\{off_wall_median} us, prior-version=\{m0099_wall_reference} us, 0e424f4=\{parent_wall_reference} us",
  )
  assert_true(off_wall_median < m0099_wall_reference)
  println(
    "fixed-seed 0e424f4 wall recovery=\{off_wall_median <= parent_wall_reference}",
  )
  if !off_cpu.is_empty() {
    let off_cpu_median = benchmark_median(off_cpu)
    println(
      "fixed-seed CPU comparison: current=\{off_cpu_median} us, prior-version=\{m0099_cpu_reference} us, 0e424f4=\{parent_cpu_reference} us",
    )
    assert_true(off_cpu_median < m0099_cpu_reference)
    println(
      "fixed-seed 0e424f4 CPU recovery=\{off_cpu_median <= parent_cpu_reference}",
    )
  }
  assert_eq(off_fingerprint, on_fingerprint)
  assert_eq(off_fingerprint, shared_fingerprint)
  assert_eq(off_fingerprint, 0xeb134246947c3d6dUL)

  let shared_costs = diagnostic_cost_totals(shared_on.search_diagnostics())
  println(
    "shared-search counters: attempts=\{shared_costs.attempts}, successes=\{shared_costs.successes}, success-rate=\{if shared_costs.attempts == 0 { 0.0 } else { shared_costs.successes.to_double() / shared_costs.attempts.to_double() }}, failed-scans=\{shared_costs.failed_scans}, scratch-nodes=\{shared_costs.scratch_nodes}, scratch-bytes=\{shared_costs.scratch_bytes}, path-copies=\{shared_costs.path_copies}, path-copy-bytes=\{shared_costs.path_copy_bytes}",
  )

  let (failure_partition, failure_storage, failure_graph) = branching_failure_fixture()
  let failure_customizer = CellCustomizer::new(failure_partition)
  failure_customizer.enable_search_stats()
  failure_customizer.enable_shared_reverse_search()
  ignore(
    customize_filtered_metrics(
      failure_graph,
      failure_storage,
      failure_customizer,
      [Array::make(16, true)],
      1,
    ),
  )
  let failure_diagnostics = failure_customizer.search_diagnostics()
  let mut failure_attempts = 0
  let mut failure_scans = 0UL
  for diagnostic in failure_diagnostics {
    if diagnostic.shared_search_attempted {
      failure_attempts += 1
    }
    failure_scans += diagnostic.shared_search_failed_scans
  }
  println(
    "branching failure fixture: attempts=\{failure_attempts}, failed-scans=\{failure_scans}",
  )
  assert_true(failure_attempts > 0)
  assert_true(failure_scans > 0UL)

  let sparse_count = 4096U
  let sparse_cell_count = sparse_count / 8U
  let sparse_partition_level = Array::makei(sparse_count.reinterpret_as_int(), node => {
    (node / 8).reinterpret_as_uint()
  })
  let sparse_partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    [
      sparse_partition_level[:],
      sparse_partition_level[:],
      sparse_partition_level[:],
      sparse_partition_level[:],
      sparse_partition_level[:],
      sparse_partition_level[:],
    ],
    [
      sparse_cell_count, sparse_cell_count, sparse_cell_count, sparse_cell_count,
      sparse_cell_count, sparse_cell_count,
    ],
  )
  let sparse_edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  for cell in 0U..<(sparse_cell_count - 1U) {
    let start = cell * 8U
    let next = start + 8U
    let add = (source, target, forward, backward) => {
      let data = @mld_data.EdgeBasedGraphEdgeData::with_values(
        sparse_edges.length().reinterpret_as_uint(),
        @base.to_alias(1),
        @base.to_alias(1.0F),
        @base.to_alias(1),
        forward,
        backward,
      )
      sparse_edges.push({ source, target, data, })
    }
    add(start, start + 4U, true, false)
    add(start + 1U, start + 4U, true, false)
    add(start + 2U, start + 4U, true, false)
    add(start + 4U, start + 5U, true, false)
    if cell != 0U {
      add(start + 4U, start + 6U, true, false)
    }
    add(start + 5U, start + 3U, true, false)
    if cell != 0U {
      add(start + 6U, start + 3U, true, false)
    }
    add(start, next, true, false)
    add(start + 1U, next, true, false)
    add(start + 2U, next, true, false)
    add(start + 3U, next, false, true)
  }
  let sparse_storage = @mld_data.CellStorageImpl::from_partition(
    sparse_partition,
    @mld_data.DynamicEdgeBasedGraph::from_edges(sparse_count, sparse_edges[:]),
  )
  let sparse_graph = @mld_data.MultiLevelGraph::new(
    sparse_partition,
    sparse_count,
    sparse_edges[:],
  )
  let sparse_customizer = CellCustomizer::new(sparse_partition)
  sparse_customizer.enable_search_stats()
  sparse_customizer.enable_shared_reverse_search()
  let sparse_memory_before = @sys.peak_resident_memory_bytes()
  ignore(
    customize_filtered_metrics(
      sparse_graph,
      sparse_storage,
      sparse_customizer,
      [Array::make(sparse_count.reinterpret_as_int(), true)],
      1,
    ),
  )
  let sparse_memory_after = @sys.peak_resident_memory_bytes()
  let sparse_costs = diagnostic_cost_totals(
    sparse_customizer.search_diagnostics(),
  )
  let sparse_peak_delta = match (sparse_memory_before, sparse_memory_after) {
    (Some(before), Some(after)) => after - before
    _ => 0UL
  }
  println(
    "sparse thousands-cell fixture: cells=\{sparse_customizer.search_diagnostics().length()}, attempts=\{sparse_costs.attempts}, successes=\{sparse_costs.successes}, failed-scans=\{sparse_costs.failed_scans}, visited=\{sparse_costs.visited_nodes}, scanned=\{sparse_costs.scanned_edges}, scratch-nodes=\{sparse_costs.scratch_nodes}, scratch-bytes=\{sparse_costs.scratch_bytes}, path-copies=\{sparse_costs.path_copies}, path-copy-bytes=\{sparse_costs.path_copy_bytes}, peak-rss-delta=\{sparse_peak_delta}",
  )
  assert_true(sparse_customizer.search_diagnostics().length() >= 2000)
  assert_true(sparse_costs.attempts > 0)
  assert_true(sparse_costs.scratch_nodes > 0UL)
}
