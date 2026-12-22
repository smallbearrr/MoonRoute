// MoonRoute infrastructure, no OSRM source.

///|
test "cell queue preserves slot order through secondary ties and clear" {
  let q = CellQueue::new(4)
  relax_target(q, 3U, 5, 10, 7.0F, from_clique=false)
  relax_target(q, 0U, 5, 1, 1.0F, from_clique=false)
  relax_target(q, 3U, 5, 9, 8.0F, from_clique=false)
  relax_target(q, 3U, 5, 9, 7.5F, from_clique=true)
  relax_target(q, 3U, 5, 9, 8.0F, from_clique=false)
  assert_eq(SearchQueue::delete_min_index(q), 0)
  let data = SearchQueue::data_at(q, 0)
  assert_true(data.from_clique)
  assert_eq(data.duration, 9)
  assert_eq(data.distance, 7.5F)
  assert_eq(SearchQueue::index_if_was_inserted(q, 3U), 0)
  SearchQueue::clear(q)
  assert_true(SearchQueue::empty(q))
  assert_eq(SearchQueue::index_if_was_inserted(q, 0U), @ds.INVALID_HANDLE)
  SearchQueue::insert(q, 0U, 2147483647, data)
  assert_eq(SearchQueue::index_if_was_inserted(q, 3U), @ds.INVALID_HANDLE)
  SearchQueue::insert(q, 3U, 0, data)
  SearchQueue::insert(q, 1U, -2147483648, data)
  SearchQueue::insert(q, 2U, -1, data)
  for slot in [2, 3, 1, 0] {
    assert_eq(SearchQueue::delete_min_index(q), slot)
  }
  assert_true(SearchQueue::empty(q))
  assert_eq(SearchQueue::weight_at(q, 2), -2147483648)
}

///|
test "cell queue matches query heap through promotion, sparse reuse and settlement" {
  let q = CellQueue::new(65536)
  let reference : CellHeap[Int32] = @ds.QueryHeap::new(65536)
  fn pop() -> Unit raise {
    let slot = reference.delete_min_index()
    assert_eq(SearchQueue::delete_min_index(q), slot)
    let node = reference.node_at(slot)
    assert_eq(SearchQueue::node_at(q, slot), node)
    assert_eq(SearchQueue::index_if_was_inserted(q, node), slot)
    assert_eq(SearchQueue::weight_at(q, slot), reference.weight_at(slot))
    let actual = SearchQueue::data_at(q, slot)
    let expected = reference.data_at(slot)
    assert_eq(actual.duration, expected.duration)
    assert_eq(
      actual.distance.reinterpret_as_uint(),
      expected.distance.reinterpret_as_uint(),
    )
    assert_eq(actual.from_clique, expected.from_clique)
  }
  for count in [32, 33, 34, 4096, 31] {
    reference.clear()
    SearchQueue::clear(q)
    for i in 0..<count {
      let node = (65535 - i * 13).reinterpret_as_uint()
      let weight = i * 17 % 23
      let distance = Float::from_int(i) / 7.0F
      assert_eq(SearchQueue::index_if_was_inserted(q, node), @ds.INVALID_HANDLE)
      relax_target(reference, node, weight, i, distance, from_clique=false)
      relax_target(q, node, weight, i, distance, from_clique=false)
      if i % 3 == 1 {
        relax_target(reference, node, -2, i, distance, from_clique=true)
        relax_target(q, node, -2, i, distance, from_clique=true)
      }
      if i == 33 {
        // Decrease a key already present when the heap was built.
        relax_target(
          reference,
          65535U,
          -2147483648,
          i,
          distance,
          from_clique=false,
        )
        relax_target(q, 65535U, -2147483648, i, distance, from_clique=false)
      }
      if i == 7 || (i > 40 && i % 5 == 0) {
        pop()
      }
    }
    if count == 34 {
      // Finish early with a promoted heap, as when the last target settles.
      pop()
      continue
    }
    while !reference.empty() {
      pop()
    }
    assert_true(SearchQueue::empty(q))
  }
}

///|
test "multi-source grid metrics match the query heap at every level and filter" {
  let n = 8192
  let levels = [256, 1024, 4096].map(size => {
    Array::makei(n, i => (i / size).reinterpret_as_uint())[:]
  })
  let partition = @mld_data.MultiLevelPartitionImpl::from_partitions(
    levels[:],
    [32U, 8U, 2U],
  )
  let edges : Array[@mld_data.DynamicEdgeBasedGraphEdge] = []
  fn connect(i : Int32, j : Int32, w : Int32) -> Unit {
    let data = @mld_data.EdgeBasedGraphEdgeData::with_values(
      edges.length().reinterpret_as_uint(),
      @base.to_alias(w),
      @base.to_alias(Float::from_int(i % 300 + 1) / 7.0F),
      @base.to_alias(w + i % 3),
      true,
      true,
    )
    let a = i.reinterpret_as_uint()
    let b = j.reinterpret_as_uint()
    edges.push({ source: a, target: b, data, })
    edges.push({ source: b, target: a, data, })
  }
  // Each 16 by 16 grid has sixteen boundary nodes facing the next grid.
  for i in 0..<n {
    if i % 16 != 15 {
      connect(i, i + 1, 1 + (i * 71 + i / 13) % 31)
    }
    if i % 256 < 240 {
      connect(i, i + 16, 1 + (i * 37 + i / 17) % 29)
    }
    if i % 16 == 0 {
      connect(i, (i + 256) % n, 7 + i % 43)
    }
  }
  let node_count = n.reinterpret_as_uint()
  let storage = @mld_data.CellStorageImpl::from_partition(
    partition,
    @mld_data.DynamicEdgeBasedGraph::from_edges(node_count, edges[:]),
  )
  let graph = @mld_data.MultiLevelGraph::new(partition, node_count, edges[:])
  let adapter : PartitionGraphAdapter = { graph, }
  let customizer = CellCustomizer::new(partition)
  let filters = [Array::make(n, true), Array::makei(n, i => i % 13 != 0)]
  // Match the sequential worker's allocation and traversal order. In particular,
  // both filters share one heap, one stamp array and one index per level.
  fn reference_search() -> Array[@mld_data.CellMetric] raise {
    let metrics = filters.map(_ => storage.make_metric())
    let heap : CellHeap[Int32] = @ds.QueryHeap::new(n)
    let stamps = DestinationStamps::new(n)
    let indices = Array::makei(3, i => {
      customizer.make_subcell_index(adapter, (i + 1).to_byte())
    })
    for filter_index, filter in filters {
      for level in 1..<=3 {
        let id = level.to_byte()
        customizer.customize_level(
          adapter,
          heap,
          stamps,
          storage,
          filter[:],
          metrics[filter_index],
          id,
          partition.get_number_of_cells(id).reinterpret_as_int(),
          indices[level - 1][:],
        )
      }
    }
    metrics
  }
  let expected = reference_search()
  fn check_metrics(actual : Array[@mld_data.CellMetric]) -> Unit raise {
    assert_eq(actual.length(), expected.length())
    for i, ref_metric in expected {
      let metric = actual[i]
      for j in 0..<ref_metric.weights().size() {
        assert_eq(metric.weights()[j].value(), ref_metric.weights()[j].value())
        assert_eq(
          metric.durations()[j].value(),
          ref_metric.durations()[j].value(),
        )
        assert_eq(
          metric.distances()[j].value().reinterpret_as_uint(),
          ref_metric.distances()[j].value().reinterpret_as_uint(),
        )
      }
    }
  }
  for workers in [1U, 2U] {
    check_metrics(
      customize_filtered_metrics(graph, storage, customizer, filters, workers),
    )
  }
  // Alternate execution order. Keep comparisons and graph creation outside
  // timed regions. Timings are observations, never correctness thresholds.
  for round in 0..<3 {
    for step in 0..<2 {
      let baseline = (round + step) % 2 == 0
      let wall = @bench.monotonic_clock_start()
      let cpu = @sys.spmd_cpu_time_microseconds()
      let metrics = if baseline {
        reference_search()
      } else {
        customize_filtered_metrics(graph, storage, customizer, filters, 1)
      }
      let elapsed = benchmark_cpu_elapsed(
        cpu,
        @sys.spmd_cpu_time_microseconds(),
      )
      let micros = @bench.monotonic_clock_end(wall).to_int64()
      check_metrics(metrics)
      let queue = if baseline { "QueryHeap" } else { "CellQueue" }
      println(
        "QUEUE grid round=\{round} \{queue} wall_us=\{micros} cpu_us=\{elapsed.unwrap_or(-1L)} metric=\{cell_metric_fingerprint(metrics)}",
      )
    }
  }
  profile_grid_search(customizer, adapter, storage, filters)
}
