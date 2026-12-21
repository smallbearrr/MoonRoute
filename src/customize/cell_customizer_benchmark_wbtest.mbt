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
  let customizer = CellCustomizer::new(partition)
  let filters = [
    Array::make(node_count.reinterpret_as_int(), true),
    Array::makei(node_count.reinterpret_as_int(), node => node % 13 != 0),
  ]
  let input = edges.map(edge => {
    @model.EdgeBasedEdge::with_data(edge.source, edge.target, edge.data.base)
  })
  let preparation_times = []
  let customization_times = []
  let mut metric_fingerprint = 0UL
  for sample in 0..<9 {
    let start = @bench.monotonic_clock_start()
    let prepared = prepare_customizer_edges(input[:])
    let prepare_us = @bench.monotonic_clock_end(start)
    assert_true(prepared.length() > 0)
    let start = @bench.monotonic_clock_start()
    let metrics = customize_filtered_metrics(
      graph, storage, customizer, filters, 1,
    )
    let customize_us = @bench.monotonic_clock_end(start)
    if sample >= 2 {
      preparation_times.push(prepare_us)
      customization_times.push(customize_us)
    }
    if sample == 8 {
      metric_fingerprint = cell_metric_fingerprint(metrics)
    }
  }
  preparation_times.sort()
  customization_times.sort()
  println("prepare edges median: \{preparation_times[3]} us")
  println("customize two filters median: \{customization_times[3]} us")
  let stats = customizer.search_stats()
  let mut visited_nodes = 0UL
  let mut scanned_edges = 0UL
  let mut relaxed_edges = 0UL
  let mut repeated_internal_edges = 0UL
  let mut multi_source_cells = 0
  let mut shared_cells = 0
  for stat in stats {
    visited_nodes += stat.visited_nodes
    scanned_edges += stat.scanned_edges
    relaxed_edges += stat.relaxed_edges
    repeated_internal_edges += stat.repeated_internal_edges
    if stat.source_count > 1U {
      multi_source_cells += 1
    }
    if stat.shared_search {
      shared_cells += 1
    }
  }
  println(
    "cell search stats: cells=\{stats.length()}, multi-source=\{multi_source_cells}, shared=\{shared_cells}, visited=\{visited_nodes}, scanned=\{scanned_edges}, relaxed=\{relaxed_edges}, repeated=\{repeated_internal_edges}",
  )
  assert_true(multi_source_cells > 0)
  assert_true(
    metric_fingerprint == 0xeb134246947c3d6dUL,
    msg="fixed-seed metric bytes differ from the baseline",
  )
}
