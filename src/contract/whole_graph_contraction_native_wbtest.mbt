// MoonRoute infrastructure, no OSRM source.

///|
fn grouped_fixture() -> Array[Contraction] {
  [
    uneven_contraction(60, 30),
    uneven_contraction(64, 26),
    uneven_contraction(68, 22),
  ]
}

///|
fn grouped_signatures(contractions : Array[Contraction]) -> Array[Bytes] raise {
  contractions.map(contraction => {
    let edges : Array[@ch_data.QueryEdge] = contraction.completed_edges.unwrap_or(
      to_edges(contraction.graph),
    )
    let bytes = FixedArray::make(
      edges.length() * WHOLE_GRAPH_EDGE_WIDTH,
      b'\x00',
    )
    for index, edge in edges {
      whole_graph_write_edge(bytes, index * WHOLE_GRAPH_EDGE_WIDTH, edge)
    }
    Bytes::from_array(bytes[:])
  })
}

///|
test "balanced independent graphs match the serial oracle and report actual work" {
  guard @sys.operating_system() == 1 else { return }
  let policy = @base.get_instance()
  let level = policy.get_level()
  defer policy.set_level(level)
  policy.set_level(LogDebug)
  let expected = grouped_fixture()
  for contraction in expected {
    run_contractions([contraction], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  }
  let signatures = grouped_signatures(expected)
  for trial in 0..<3 {
    let baseline = grouped_fixture()
    let candidate = grouped_fixture()
    let parent = candidate.map(search_schedule_signature)
    let elapsed : Array[Double] = []
    let cpu : Array[Int64] = []
    let measure = (contractions, grouped) => {
      let start_cpu = @sys.spmd_cpu_time_microseconds().unwrap()
      let start = @bench.monotonic_clock_start()
      assert_true(
        run_contractions_whole_graph(
          contractions,
          12,
          DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
          grouped~,
        ),
      )
      elapsed.push(@bench.monotonic_clock_end(start))
      cpu.push(@sys.spmd_cpu_time_microseconds().unwrap() - start_cpu)
    }
    if trial % 2 == 0 {
      measure(baseline, false)
      measure(candidate, true)
    } else {
      measure(candidate, true)
      measure(baseline, false)
      elapsed.swap(0, 1)
      cpu.swap(0, 1)
    }
    assert_eq(grouped_signatures(baseline), signatures)
    assert_eq(grouped_signatures(candidate), signatures)
    assert_eq(candidate.map(search_schedule_signature), parent)
    let rounds = candidate.map(c => c.timings.parallel_rounds)
    for index, contraction in candidate {
      assert_eq(baseline[index].timings.parallel_rounds, 0)
      assert_true(rounds[index] > 0)
      assert_eq(contraction.timings.work.get("group_workers"), Some(4L))
      assert_eq(contraction.timings.work.get("spmd_fallback_rounds"), Some(0L))
      for
        key in [
          "priority_calculations", "priority_arc_relaxations", "witness_arc_relaxations",
        ] {
        assert_eq(
          contraction.timings.work.get(key),
          expected[index].timings.work.get(key),
        )
      }
    }
    println(
      "grouped contraction trial \{trial + 1} wall_us=\{elapsed} cpu_us=\{cpu} parallel_rounds=\{rounds}",
    )
  }
}

///|
test "a late grouped witness failure replays the full priority round" {
  guard @sys.operating_system() == 1 else { return }
  let policy = @base.get_instance()
  let level = policy.get_level()
  defer policy.set_level(level)
  policy.set_level(LogDebug)
  let fixture = () => {
    [4096, 4128].map(count => new_round_contraction(filter_test_graph(count)))
  }
  let expected = fixture()
  let candidate = fixture()
  let initial = candidate.map(search_schedule_signature)
  for contraction in expected {
    run_contractions([contraction], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  }
  let observed = @sys.ForkJoinBuffer::new(2, 4)
  defer observed.close()
  let mut phases = 0
  let crashed = (index : Int32, worker : Int32) => {
    if worker == 1 {
      phases += 1
      if phases == 2 {
        observed.set_int(index, 1)
        raise @base.exception("injected witness failure")
      }
    }
  }
  assert_true(
    run_contractions_whole_graph(
      candidate,
      4,
      DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
      after_worker_phase=crashed,
    ),
  )
  assert_eq(grouped_signatures(candidate), grouped_signatures(expected))
  assert_eq(candidate.map(search_schedule_signature), initial)
  for index, contraction in candidate {
    assert_eq(observed.get_int(index), 1)
    assert_eq(contraction.timings.work.get("spmd_fallback_rounds"), Some(1L))
    let serial = expected[index].timings.work
      .get("priority_calculations")
      .unwrap()
    assert_eq(
      contraction.timings.work.get("priority_calculations"),
      Some(serial + initial_node_count(contraction)),
    )
  }
}

///|
fn initial_node_count(contraction : Contraction) -> Int64 {
  contraction.graph.get_number_of_nodes().to_int64()
}

///|
test "production filter groups match independent hierarchy archives on a skewed graph" {
  guard @sys.operating_system() == 1 else { return }
  let policy = @base.get_instance()
  let level = policy.get_level()
  defer policy.set_level(level)
  policy.set_level(LogDebug)
  let count = 4608
  let edges : Array[ContractorEdge] = []
  let mut seed = 0xa76e595bU
  for node in 0..<count {
    let dense = node < 36 * 32
    let width = if dense { 32 } else { 4 }
    let degree = if dense { 9 } else { 1 }
    for k in 0..<degree {
      seed = seed * 1664525U + 1013904223U
      let step = if k == 0 { 1 } else { k + 1 + ((seed >> 24) % 7U).to_int() }
      let target = node / width * width + (node + step) % width
      let weight = 1 + ((seed >> 16) % 41U).to_int()
      let data = {
        ..unit_edge(edges.length().reinterpret_as_uint(), true),
        weight: @base.to_alias(weight),
      }
      edges.push({ source: node.to_uint(), target: target.to_uint(), data, })
    }
  }
  let graph = to_contractor_graph(count.to_uint(), edges[:])
  assert_true(
    graph.get_out_degree(0U) > graph.get_out_degree((count - 1).to_uint()) * 4,
  )
  let masks = ring_filters(96 * 32, count)
  let filters = [masks[0], masks[1], masks[0].copy(), masks[2]]

  let shared = graph.filter(_ => true)
  let core = contract_graph(
    shared,
    node_is_contractible=Array::makei(count, i => filters.all(mask => mask[i])),
    core_factor=0.9F.to_double(),
    workers=1,
  )
  let expected = initial_container(shared, core, filters)
  let shared_core = shared.filter(node => core[node.reinterpret_as_int()])
  ignore(contract_each_filter(shared_core, core, filters, expected))
  let expected_graph = make_query_graph(count.to_uint(), expected.edges)
  let expected_flags = expected.make_edge_filters()

  let timings : Array[ContractTimings] = []
  let (actual, flags) = contract_excludable_graph_impl(graph, filters, 12, timing => {
    timings.push(timing)
  })
  assert_eq(timings.length(), 3)
  for timing in timings {
    assert_eq(timing.work.get("group_workers"), Some(4L))
    assert_eq(timing.work.get("spmd_fallback_rounds"), Some(0L))
    assert_true(timing.work.get("priority_block_rounds").unwrap_or(0L) > 0L)
    assert_true(timing.work.get("parallel_witness_rounds").unwrap_or(0L) > 0L)
  }
  assert_eq(flags, expected_flags)
  let expected_archive = filter_archive(expected_graph, expected_flags)
  assert_true(filter_archive(actual, flags) == expected_archive)
  let (public_graph, public_flags) = contract_excludable_graph(
    graph,
    filters,
    workers=12,
  )
  assert_eq(public_flags, expected_flags)
  assert_true(filter_archive(public_graph, public_flags) == expected_archive)
}

///|
test "a filtered graph that cannot publish makes the whole batch fall back" {
  guard @sys.operating_system() == 1 else { return }
  let policy = @base.get_instance()
  let level = policy.get_level()
  defer policy.set_level(level)
  policy.set_level(LogDebug)
  let fixture = () => {
    [4096, 4128].map(count => new_round_contraction(filter_test_graph(count)))
  }
  let candidate = fixture()
  let initial = candidate.map(search_schedule_signature)
  let expected = fixture()
  for contraction in expected {
    run_contractions([contraction], 1, DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD)
  }
  assert_true(
    run_contractions_whole_graph(
      candidate,
      4,
      DEFAULT_EDGE_LIST_COMPACTION_THRESHOLD,
      after_worker_phase=(index, worker) => {
        if index == 0 && worker == 0 {
          abort("injected grouped owner failure")
        }
      },
    ),
  )
  assert_eq(grouped_signatures(candidate), grouped_signatures(expected))
  assert_eq(candidate.map(search_schedule_signature), initial)
  for contraction in candidate {
    assert_eq(contraction.timings.parallel_rounds, 0)
    assert_eq(contraction.timings.work.get("group_workers"), Some(1L))
  }
}
