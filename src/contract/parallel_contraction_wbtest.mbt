// MoonRoute infrastructure, no OSRM source.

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
