// MoonRoute infrastructure, no OSRM source.

///|
test "contractor graph storage replay allocation counters" {
  let node_count = 96U
  let edges : Array[ContractorEdge] = []
  let mut seed = 0x5eed1234U
  for node in 0U..<node_count {
    let target = (node + 1U) % node_count
    let weight = 80 + node.reinterpret_as_int() % 40
    let data = ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(weight + 3),
      @base.to_alias(1.25F),
      1,
      10000U + node,
      false,
      true,
      true,
    )
    edges.push({ source: node, target, data, })
  }
  for index in 0..<520 {
    seed = seed * 1664525U + 1013904223U
    let source = seed % node_count
    seed = seed * 1664525U + 1013904223U
    let target = seed % node_count
    let weight = ((seed >> 8) % 500U).reinterpret_as_int() + 1
    let data = ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(weight + 3),
      @base.to_alias(1.25F),
      1,
      index.reinterpret_as_uint(),
      false,
      true,
      true,
    )
    edges.push({ source, target, data, })
  }
  let graph = to_contractor_graph(node_count, edges[:])
  let policy = @base.get_instance()
  let was_muted = policy.is_mute()
  let old_level = policy.get_level()
  defer {
    policy.set_level(old_level)
    if was_muted {
      policy.mute()
    }
  }
  policy.unmute()
  policy.set_level(LogInfo)
  let start = @bench.monotonic_clock_start()
  ignore(contract_graph(graph))
  let elapsed_us = @bench.monotonic_clock_end(start)
  let result : Array[@ch_data.QueryEdge] = to_edges(graph)
  let mut fingerprint = 14695981039346656037UL
  for edge in result {
    let data = edge.data
    for
      word in [
        edge.source,
        edge.target,
        data.turn_id,
        @base.from_alias(data.weight).reinterpret_as_uint(),
        data.duration.reinterpret_as_uint(),
        @base.from_alias(data.distance).reinterpret_as_uint(),
        data.forward,
        data.backward,
        if data.shortcut {
          1U
        } else {
          0U
        },
      ] {
      fingerprint = (fingerprint ^ word.to_uint64()) * 1099511628211UL
    }
  }
  assert_eq(fingerprint, 4362016357341265432UL)
  @base.Log::new(LogInfo)
  .write(
    "fixed-seed contraction: 96 nodes, 616 input edges, \{elapsed_us} us, \{result.length()} output edges, fingerprint \{fingerprint}, legacy replay allocations \{graph.legacy_relocation_count}, reserved storage allocations \{graph.edge_storage_allocation_count}, relocated edges \{graph.relocated_edge_count}",
  )
  .flush()
}

///|
test "one worker budget splits ranges across five contractions" {
  // The neighbour list can be shorter than the remaining graph.
  let node_count = 8_192
  let (ranges, workers, _) = split_contraction_ranges(
    Array::make(5, node_count),
    _ => true,
    32,
  )
  assert_eq(workers, 32)
  assert_eq(ranges.length(), workers)
  let chunks = Array::make(5, 0)
  let offsets = Array::make(5, 0)
  for range in ranges {
    let index = range.contraction_index
    assert_eq(range.start, offsets[index])
    assert_true(range.end > range.start)
    chunks[index] += 1
    offsets[index] = range.end
  }
  for index in 0..<5 {
    assert_true(chunks[index] > 1)
    assert_eq(offsets[index], node_count)
  }
}

///|
test "five equal large contractions use all eight workers" {
  let node_count = 100_000
  let (ranges, workers, largest) = split_contraction_ranges(
    Array::make(5, node_count),
    _ => true,
    8,
  )
  assert_eq(workers, 8)
  assert_eq(ranges.length(), workers)
  assert_eq(largest, node_count)
  let chunks = Array::make(5, 0)
  let offsets = Array::make(5, 0)
  for range in ranges {
    let index = range.contraction_index
    assert_eq(range.start, offsets[index])
    assert_true(range.end > range.start)
    chunks[index] += 1
    offsets[index] = range.end
  }
  assert_eq(chunks, [2, 2, 2, 1, 1])
  assert_eq(offsets, Array::make(5, node_count))
}

///|
test "unused shares go to splittable contractions" {
  let (ranges, workers, _) = split_contraction_ranges(
    [32_000, 16_000, 0],
    index => index == 0,
    8,
  )
  assert_eq(workers, 8)
  assert_eq(ranges.length(), workers)
  let chunks = Array::make(3, 0)
  for range in ranges {
    chunks[range.contraction_index] += 1
  }
  assert_eq(chunks, [7, 1, 0])
}

///|
test "large filter ranges split into bounded shortcut batches" {
  let (ranges, workers, largest) = split_contraction_ranges(
    Array::make(5, 13_000_000),
    _ => true,
    32,
  )
  assert_eq(workers, 32)
  assert_eq(ranges.length(), workers)
  assert_eq(largest, 2_166_667)
  assert_eq(bitmap_size(largest), 270_834)
  let capacity = ((MAX_EDGE_RESULT_BYTES / workers - EDGE_RESULT_HEADER) /
  EDGE_RESULT_WIDTH).to_int64()
  // One selected node per retained four-node cycle, with four out of five
  // cycles retained. Each selected node emits two shortcut records.
  let nodes = Array::make(largest / 5, 0U)
  let jobs = []
  append_shortcut_ranges(jobs, 0, nodes[:], capacity, _ => 2L)
  assert_eq(jobs.length(), 3)
  assert_true(jobs.all(job => job.capacity <= capacity))
  assert_eq(
    jobs.fold(init=0L, (sum, job) => sum + job.capacity),
    nodes.length().to_int64() * 2L,
  )
}

///|
fn assert_same_contraction_round(
  actual : (Array[@base.NodeID], Array[ContractorEdge]),
  expected : (Array[@base.NodeID], Array[ContractorEdge]),
) -> Unit raise {
  let (actual_nodes, actual_edges) = actual
  let (expected_nodes, expected_edges) = expected
  assert_true(actual_nodes == expected_nodes)
  assert_eq(actual_edges.length(), expected_edges.length())
  for index, actual_edge in actual_edges {
    let expected_edge = expected_edges[index]
    let actual_data = actual_edge.data
    let expected_data = expected_edge.data
    assert_eq(actual_edge.source, expected_edge.source)
    assert_eq(actual_edge.target, expected_edge.target)
    assert_true(actual_data.weight == expected_data.weight)
    assert_true(actual_data.duration == expected_data.duration)
    assert_eq(
      actual_data.distance.value().reinterpret_as_uint(),
      expected_data.distance.value().reinterpret_as_uint(),
    )
    assert_eq(actual_data.id, expected_data.id)
    assert_eq(actual_data.original_edges, expected_data.original_edges)
    assert_eq(actual_data.shortcut, expected_data.shortcut)
    assert_eq(actual_data.forward, expected_data.forward)
    assert_eq(actual_data.backward, expected_data.backward)
  }
}

///|
fn unit_edge(id : UInt32, backward : Bool) -> ContractorEdgeData {
  ContractorEdgeData::new(
    @base.to_alias(1),
    @base.to_alias(1),
    @base.to_alias(1.0F),
    1U,
    id,
    false,
    true,
    backward,
  )
}

///|
fn cached_independence_reference(
  node : @base.NodeID,
  priorities : Array[Float],
  cache : Array[Array[@base.NodeID]],
) -> Bool {
  let priority = priorities[node.reinterpret_as_int()]
  for hop1 in cache[node.reinterpret_as_int()] {
    let first_priority = priorities[hop1.reinterpret_as_int()]
    if first_priority < priority || (first_priority == priority && hop1 < node) {
      return false
    }
    for hop2 in cache[hop1.reinterpret_as_int()] {
      if hop2 == node {
        continue
      }
      let second_priority = priorities[hop2.reinterpret_as_int()]
      if second_priority < priority ||
        (second_priority == priority && hop2 < node) {
        return false
      }
    }
  }
  true
}

///|
test "direct independence scan preserves ties duplicates and two-hop rejection" {
  let edges : Array[ContractorEdge] = []
  for (source, target) in [(0U, 1U), (0U, 1U), (1U, 2U), (2U, 2U)] {
    edges.push({
      source,
      target,
      data: unit_edge(edges.length().reinterpret_as_uint(), true),
    })
  }
  let graph = ContractorGraph::from_edges(3U, edges[:])
  let cache = Array::makei(3, i => {
    get_neighbours(graph, i.reinterpret_as_uint())
  })
  assert_eq(graph.get_out_degree(0U), 2)
  assert_false(is_node_independent(graph, 0U, [10.0F, 11.0F, 9.0F]))
  for priorities in [[10.0F, 10.0F, 10.0F], [10.0F, 11.0F, 9.0F]] {
    for node in 0U..<3U {
      assert_eq(
        is_node_independent(graph, node, priorities),
        cached_independence_reference(node, priorities, cache),
      )
    }
  }
}

///|
test "rebuilt snapshots match sorted neighbours through nested shortcuts" {
  let edges : Array[ContractorEdge] = []
  for node in 0U..<16U {
    edges.push({
      source: node,
      target: (node + 1U) % 16U,
      data: unit_edge(node, false),
    })
  }
  let graph = to_contractor_graph(16U, edges[:])
  let contraction = new_round_contraction(graph)
  update_priorities_serial({ contraction, nodes: contraction.remaining, })
  let mut nested = false
  while !contraction.remaining.is_empty() {
    let cache = Array::makei(16, i => {
      get_neighbours(graph, i.reinterpret_as_uint())
    })
    let priorities = contraction.node_data.priorities
    let expected = contraction.remaining.filter(node => {
      cached_independence_reference(node, priorities, cache)
    })
    let (selected, shortcuts) = contract_round_serial(contraction)
    assert_eq(selected, expected)
    assert_false(selected.is_empty())
    for edge in shortcuts {
      if edge.data.original_edges > 2U {
        nested = true
        assert_eq(
          edge.data.weight.value(),
          edge.data.original_edges.reinterpret_as_int(),
        )
      }
    }
    if selected.length() < contraction.remaining.length() {
      let snapshot = contraction.neighbour_cache.unwrap()
      for position, node in selected {
        assert_eq(
          snapshot.view(position, contraction.timings).to_owned(),
          cache[node.reinterpret_as_int()],
        )
      }
    } else {
      assert_true(contraction.neighbour_cache is None)
    }
    contraction.apply_round(selected, shortcuts)
    ignore(contraction.update_neighbours(selected, 1))
  }
  assert_true(nested)
}

///|
test "witnessed targets still carry paths and skip remaining high degree work" {
  let edges : Array[ContractorEdge] = []
  for target in 2U..<68U {
    if target != 3U {
      edges.push({ source: 1U, target, data: unit_edge(target, false), })
    }
  }
  edges.push({ source: 2U, target: 3U, data: unit_edge(3U, false), })
  for source in 4U..<68U {
    edges.push({ source, target: 68U, data: unit_edge(source, false), })
  }
  let graph = ContractorGraph::from_edges(69U, edges[:])
  let generic_heap : ContractorHeap = @ds.QueryHeap::new(69)
  let witness_heap = WitnessHeap::new(69)
  let generic_work : Array[Int64] = []
  let witness_work : Array[Int64] = []
  // Empty limits give the original settle-all-targets search.
  for limits in [[], [1, 2]] {
    generic_heap.clear()
    witness_heap.clear()
    generic_heap.insert(2U, @base.invalid_edge_weight, true)
    generic_heap.insert(3U, @base.invalid_edge_weight, true)
    witness_heap.insert(2U, @base.invalid_edge_weight.value(), true)
    witness_heap.insert(3U, @base.invalid_edge_weight.value(), true)
    let generic_counter = @ref.Ref(0L)
    let witness_counter = @ref.Ref(0L)
    let generic_targets = { limits, remaining: 2U, }
    let witness_targets = { limits, remaining: 2U, }
    search_with_counter(
      generic_heap,
      graph,
      1U,
      Array::make(69, true),
      generic_targets,
      FULL_SEARCH_SPACE_SIZE,
      @base.to_alias(2),
      0U,
      Some(generic_counter),
    )
    witness_search_with_counter(
      witness_heap,
      graph,
      1U,
      Array::make(69, true),
      witness_targets,
      FULL_SEARCH_SPACE_SIZE,
      2,
      0U,
      Some(witness_counter),
    )
    assert_eq(generic_heap.get_key(2U).value(), 1)
    assert_eq(generic_heap.get_key(3U).value(), 2)
    assert_eq(witness_heap.get_key(2U), generic_heap.get_key(2U).value())
    assert_eq(witness_heap.get_key(3U), generic_heap.get_key(3U).value())
    assert_eq(witness_targets.remaining, generic_targets.remaining)
    generic_work.push(generic_counter.val)
    witness_work.push(witness_counter.val)
  }
  assert_eq(generic_work, [130L, 66L])
  assert_eq(witness_work, generic_work)
}

///|
test "parallel through edges use their smallest witness threshold" {
  let edges : Array[ContractorEdge] = []
  for
    (source, target, weight) in [
      (1U, 0U, 1),
      (0U, 2U, 5),
      (0U, 2U, 1),
      (0U, 3U, 1),
      (1U, 2U, 3),
      (1U, 3U, 1),
      (3U, 2U, 1),
    ] {
    let data = { ..unit_edge(0U, false), weight: @base.to_alias(weight), }
    edges.push({ source, target, data, })
    edges.push({
      source: target,
      target: source,
      data: { ..data, forward: false, backward: true, },
    })
  }
  let contraction = new_round_contraction(
    ContractorGraph::from_edges(4U, edges[:]),
  )
  let shortcuts = []
  contraction.collect_node_shortcuts(0U, shortcuts, None)
  assert_true(shortcuts.is_empty())
}

///|
test "contraction diagnostics count priority work and witness arc relaxations" {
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

  let edges : Array[ContractorEdge] = []
  for (source, target) in [(0U, 1U), (1U, 2U), (2U, 0U)] {
    edges.push({
      source,
      target,
      data: unit_edge(edges.length().reinterpret_as_uint(), true),
    })
  }
  let contraction = new_round_contraction(to_contractor_graph(3U, edges[:]))
  update_priorities_serial({ contraction, nodes: contraction.remaining, })
  ignore(contract_round_serial(contraction))

  assert_eq(
    contraction.timings.work.get("priority_calculations").unwrap_or(0L),
    3L,
  )
  assert_true(
    contraction.timings.work.get("witness_arc_relaxations").unwrap_or(0L) > 0L,
  )
}

///|
fn new_round_contraction(graph : ContractorGraph) -> Contraction {
  let nodes = graph.get_number_of_nodes()
  Contraction::new(
    graph,
    Array::make(nodes, true),
    Array::make(nodes, true),
    1.0,
  )
}

///|
test "eight degree-three ranges retain all first-round shortcuts" {
  let edges : Array[ContractorEdge] = []
  for component in 0U..<8U {
    let first = component * 4_096U
    let ring = first + 1_024U
    for i in 0U..<3_072U {
      let data = unit_edge(edges.length().reinterpret_as_uint(), true)
      edges.push({ source: ring + i, target: ring + (i + 1U) % 3_072U, data, })
      let data = unit_edge(edges.length().reinterpret_as_uint(), true)
      edges.push({ source: first + i % 1_024U, target: ring + i, data, })
    }
  }
  let contraction = new_round_contraction(
    to_contractor_graph(32_768U, edges[:]),
  )
  update_priorities([{ contraction, nodes: contraction.remaining, }], 8)
  let expected = contract_round_serial(contraction)
  assert_eq(expected.0.length(), 8 * 1_024)
  assert_eq(expected.1.length(), 8 * 12_288)
  let actual = contract_rounds([contraction], 8)
  assert_same_contraction_round(actual[0], expected)
}

///|
test "five directed-cycle filters retain shortcuts across buffer batches" {
  let node_count = 4_096
  let edges : Array[ContractorEdge] = []
  for source in 0..<node_count {
    let target = source / 4 * 4 + (source + 1) % 4
    let src = source.reinterpret_as_uint()
    edges.push({
      source: src,
      target: target.reinterpret_as_uint(),
      data: unit_edge(src, false),
    })
  }
  let graph = to_contractor_graph(node_count.reinterpret_as_uint(), edges[:])
  let contractions = Array::makei(5, excluded => {
    new_round_contraction(
      graph.filter(node => node.reinterpret_as_int() / 4 % 5 != excluded),
    )
  })
  update_priorities(
    contractions.map(contraction => {
      contraction,
      nodes: contraction.remaining,
    }),
    8,
  )
  let expected = contractions.map(contract_round_serial)
  // The reduced budget forces all five filters to return shortcuts in batches.
  let actual = contract_rounds(contractions, 8, shortcut_buffer_bytes=64 * 1024)
  for index, result in actual {
    let retained = 1_024 - (1_028 - index) / 5
    assert_eq(expected[index].1.length(), 2 * retained)
    assert_same_contraction_round(result, expected[index])
  }
}
