// MoonRoute infrastructure, no OSRM source.

///|
// Random local roads in small components keep witness searches representative
// while bounding the cost of running the full contraction several times.
fn parallel_test_graph(
  node_count : UInt32,
  connected_nodes~ : UInt32 = node_count,
) -> @contract.ContractorGraph {
  let edges : Array[@contract.ContractorEdge] = []
  let mut seed = 0x5eed1234U
  for source in 0U..<connected_nodes {
    for step in [1U, 8U, 9U] {
      seed = seed * 1664525U + 1013904223U
      if step > 1U && seed >> 30 == 0U {
        continue
      }
      let target = source / 64U * 64U + (source + step) % 64U
      let weight = (seed >> 16).reinterpret_as_int() % 32 + 1
      let data = @contract.ContractorEdgeData::new(
        @base.to_alias(weight),
        @base.to_alias(weight + 3),
        @base.to_alias(Float::from_int(weight) * 0.75F),
        1U,
        edges.length().reinterpret_as_uint(),
        false,
        true,
        step == 1U || ((seed >> 29) & 1U) != 0U,
      )
      edges.push({ source, target, data, })
    }
  }
  @contract.to_contractor_graph(node_count, edges[:])
}

///|
test "round contraction is identical with 1, 2, 8 and 32 workers" {
  let node_count = 32_768U
  let policy = @base.get_instance()
  let old_level = policy.get_level()
  let muted = policy.is_mute()
  defer {
    policy.set_level(old_level)
    if muted {
      policy.mute()
    }
  }
  policy.unmute()
  policy.set_level(LogDebug)
  let baseline = parallel_test_graph(node_count)
  let timer = @bench.monotonic_clock_start()
  let baseline_cpu_start = @sys.spmd_cpu_time_microseconds()
  let expected_core = @contract.contract_graph(baseline, workers=1)
  let elapsed = @bench.monotonic_clock_end(timer) / 1000.0
  let baseline_cpu = match baseline_cpu_start {
    Some(start) => @sys.spmd_cpu_time_microseconds().map(end => end - start)
    None => None
  }
  println("contraction of \{node_count} nodes with 1 worker took \{elapsed} ms")
  for workers in [2, 4, 8, 12] {
    let graph = parallel_test_graph(node_count)
    let timer = @bench.monotonic_clock_start()
    let cpu_start = @sys.spmd_cpu_time_microseconds()
    let core = @contract.contract_graph(graph, workers~)
    let elapsed = @bench.monotonic_clock_end(timer) / 1000.0
    let cpu_used = match cpu_start {
      Some(start) => @sys.spmd_cpu_time_microseconds().map(end => end - start)
      None => None
    }
    println(
      "contraction of \{node_count} nodes with \{workers} workers took \{elapsed} ms",
    )
    match (baseline_cpu, cpu_used) {
      (Some(baseline_cpu), Some(cpu_used)) => {
        println(
          "CPU time with \{workers} requested workers was \{cpu_used} us vs \{baseline_cpu} us with one worker (\{(cpu_used.to_double() / baseline_cpu.to_double()) * 100.0}%)",
        )
        assert_true(cpu_used * 2L <= baseline_cpu * 3L)
      }
      _ => ()
    }
    assert_true(core == expected_core)
    assert_eq(graph.get_number_of_edges(), baseline.get_number_of_edges())
    for node in 0U..<node_count {
      let first = graph.begin_edges(node)
      let end = graph.end_edges(node)
      assert_eq(first, baseline.begin_edges(node))
      assert_eq(end, baseline.end_edges(node))
      for index in first..<end {
        let edge = index.reinterpret_as_uint()
        let actual = graph.get_edge_data(edge)
        let expected = baseline.get_edge_data(edge)
        assert_eq(graph.get_target(edge), baseline.get_target(edge))
        assert_true(actual.weight == expected.weight)
        assert_true(actual.duration == expected.duration)
        assert_eq(
          actual.distance.value().reinterpret_as_uint(),
          expected.distance.value().reinterpret_as_uint(),
        )
        assert_eq(actual.id, expected.id)
        assert_eq(actual.original_edges, expected.original_edges)
        assert_eq(actual.shortcut, expected.shortcut)
        assert_eq(actual.forward, expected.forward)
        assert_eq(actual.backward, expected.backward)
      }
    }
  }
}

///|
fn filtered_hierarchy_bytes(
  graph : @ch_data.QueryGraph,
  edge_filters : Array[Array[Bool]],
) -> Bytes raise {
  let metrics : Map[String, @ch_data.ContractedMetric] = Map([
    (
      "duration",
      {
        graph,
        edge_filter: @base.Vector::new(
          data=edge_filters.map(filter => @base.Vector::new(data=filter)),
        ),
      },
    ),
  ])
  let path = "parallel_contraction_test.osrm.hsgr"
  defer (@sys.fileio_remove(path) catch { _ => () })
  @ch_data.write_graph(path, metrics, 0x5eed1234U)
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  reader.read_bytes(reader.get_size().to_int())
}

///|
fn assert_same_query_graph(
  actual : @ch_data.QueryGraph,
  expected : @ch_data.QueryGraph,
) -> Unit raise {
  assert_eq(actual.get_number_of_nodes(), expected.get_number_of_nodes())
  assert_eq(actual.get_number_of_edges(), expected.get_number_of_edges())
  for index in 0..<actual.get_number_of_nodes() {
    let node = index.reinterpret_as_uint()
    let first = actual.begin_edges(node)
    let end = actual.end_edges(node)
    assert_eq(first, expected.begin_edges(node))
    assert_eq(end, expected.end_edges(node))
    for edge in first..<end {
      let actual_data = actual.get_edge_data(edge)
      let expected_data = expected.get_edge_data(edge)
      assert_eq(actual.get_target(edge), expected.get_target(edge))
      assert_true(actual_data.weight == expected_data.weight)
      assert_eq(actual_data.duration, expected_data.duration)
      assert_eq(
        actual_data.distance.value().reinterpret_as_uint(),
        expected_data.distance.value().reinterpret_as_uint(),
      )
      assert_eq(actual_data.turn_id, expected_data.turn_id)
      assert_eq(actual_data.shortcut, expected_data.shortcut)
      assert_eq(actual_data.forward, expected_data.forward)
      assert_eq(actual_data.backward, expected_data.backward)
    }
  }
}

///|
test "five filter contractions produce identical hierarchies" {
  let node_count = 20_480U
  let graph = parallel_test_graph(node_count, connected_nodes=8_192U)
  // Every node is excluded by one filter, so all nodes reach the filter passes.
  let filters = Array::makei(5, excluded => {
    Array::makei(node_count.reinterpret_as_int(), node => node % 5 != excluded)
  })
  let (expected_graph, expected_filters) = @contract.contract_excludable_graph(
    graph,
    filters,
    workers=1,
  )
  // Avoid rewriting the whole virtual file for every streamed record.
  let expected_bytes = if @sys.vfs_enabled() {
    None
  } else {
    Some(filtered_hierarchy_bytes(expected_graph, expected_filters))
  }
  for workers in [2, 4, 8] {
    let (actual_graph, actual_filters) = @contract.contract_excludable_graph(
      graph,
      filters,
      workers~,
    )
    match expected_bytes {
      Some(expected) => {
        let actual = filtered_hierarchy_bytes(actual_graph, actual_filters)
        assert_eq(actual.length(), expected.length())
        assert_true(actual == expected)
      }
      None => {
        assert_same_query_graph(actual_graph, expected_graph)
        assert_true(actual_filters == expected_filters)
      }
    }
  }
}
