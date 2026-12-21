// MoonRoute infrastructure, no OSRM source.

///|
fn uneven_contraction(dense : Int32, sparse : Int32) -> Contraction {
  let count = (dense + sparse) * 96
  let edges : Array[ContractorEdge] = []
  let mut seed = 0x5eed1234U
  for i in 0..<count {
    let degree = if i < dense * 96 { 5 } else { 1 }
    for k in 0..<degree {
      seed = seed * 1664525U + 1013904223U
      let step = if k == 0 { 1 } else { (seed >> 16).to_int() % 94 + 2 }
      let weight = (seed >> 8).to_int() % 71 + 1
      let data = {
        ..unit_edge(edges.length().to_uint(), true),
        weight: @base.to_alias(weight),
      }
      edges.push({
        source: i.to_uint(),
        target: (i / 96 * 96 + (i + step) % 96).to_uint(),
        data,
      })
    }
  }
  new_round_contraction(to_contractor_graph(count.to_uint(), edges[:]))
}

///|
fn search_schedule_signature(contraction : Contraction) -> Bytes {
  let graph = contraction.graph
  let node_count = graph.get_number_of_nodes()
  let bytes = @io.BufferWriter::new()
  bytes.write_from(node_count)
  for node in 0..<node_count {
    let id = node.to_uint()
    bytes.write_from(contraction.node_data.priorities[node])
    bytes.write_from(contraction.node_data.is_core[node])
    bytes.write_from(graph.get_out_degree(id))
    for edge in graph.begin_edges(id)..<graph.end_edges(id) {
      let data = graph.get_edge_data(edge.to_uint())
      bytes.write_from(graph.get_target(edge.to_uint()))
      bytes.write_from(data.weight.value())
      bytes.write_from(data.duration.value())
      bytes.write_from(data.distance.value())
      bytes.write_from(data.id)
      bytes.write_from(data.original_edges)
      bytes.write_from(data.shortcut)
      bytes.write_from(data.forward)
      bytes.write_from(data.backward)
    }
  }
  bytes.get_buffer()
}

///|
test "search schedule agrees across worker counts without diagnostics" {
  let policy = @base.get_instance()
  let old_level = policy.get_level()
  defer policy.set_level(old_level)
  policy.set_level(LogInfo)
  let expected = uneven_contraction(8, 8)
  run_contractions([expected], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  let expected_signature = search_schedule_signature(expected)
  for workers in [2, 4, 12] {
    let actual = uneven_contraction(8, 8)
    run_contractions([actual], workers, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
    assert_true(search_schedule_signature(actual) == expected_signature)
  }
}

///|
test "search load samples" {
  let policy = @base.get_instance()
  let old_level = policy.get_level()
  defer policy.set_level(old_level)
  policy.set_level(LogDebug)
  for (dense, sparse) in [(6, 0), (8, 8)] {
    for workers in [1, 2, 4, 12] {
      let c = uneven_contraction(dense, sparse)
      let samples : Array[(Int32, String, Int32, Int32, Int64, Int64)] = []
      let timing = c.timings
      c.timings.sample.val = Some((stage, w, n, arcs, us) => {
        samples.push((timing.rounds, stage, w, n, arcs, us))
      })
      let cpu = @sys.spmd_cpu_time_microseconds().unwrap_or(0L)
      let start = @bench.monotonic_clock_start()
      run_contractions([c], workers, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
      let wall = @bench.monotonic_clock_end(start).to_int64()
      let used = @sys.spmd_cpu_time_microseconds().unwrap_or(0L) - cpu
      c.timings.sample.val = None
      println(
        "PROFILE \{dense} \{workers} rounds \{c.timings.rounds} par \{c.timings.parallel_rounds} wall \{wall} cpu \{used} work \{c.timings.work}",
      )
      if workers == 12 {
        for row in samples {
          println("S \{row}")
        }
      }
    }
  }
}
