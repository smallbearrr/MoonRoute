// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/contractor/graph_contractor.cpp

///|
fn graph_for_test(
  edges : Array[(UInt32, UInt32, Int32)],
) -> @contract.ContractorGraph {
  let inputs : Array[@contract.ContractorEdge] = []
  let mut number_of_nodes = 0U
  let mut edge_id = 0U
  for (source, target, weight) in edges {
    number_of_nodes = number_of_nodes.max(source + 1).max(target + 1)
    let data = @contract.ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(weight * 2),
      @base.to_alias(1.0),
      0,
      edge_id,
      false,
      true,
      true,
    )
    edge_id += 1
    inputs.push({ source, target, data, })
    let reverse = { ..data, id: edge_id, }
    edge_id += 1
    inputs.push({ source: target, target: source, data: reverse, })
  }
  inputs.sort_by((left, right) => {
    if left.source != right.source {
      left.source.compare(right.source)
    } else {
      left.target.compare(right.target)
    }
  })
  @contract.ContractorGraph::from_edges(number_of_nodes, inputs[:])
}

///|
#derive(Eq, Compare)
priv struct QueryEdgeFields {
  source : UInt32
  target : UInt32
  weight : Int32
  duration : UInt32
  distance : Float
  turn_id : UInt32
  shortcut : Bool
  forward : UInt32
  backward : UInt32
}

///|
fn query_edge_fields(edge : @ch_data.QueryEdge) -> QueryEdgeFields {
  {
    source: edge.source,
    target: edge.target,
    weight: edge.data.weight.value(),
    duration: edge.data.duration.reinterpret_as_uint(),
    distance: edge.data.distance.value(),
    turn_id: edge.data.turn_id,
    shortcut: edge.data.shortcut,
    forward: edge.data.forward,
    backward: edge.data.backward,
  }
}

///|
fn check_edges(
  find : (UInt32, UInt32) -> UInt32,
  present : Array[(UInt32, UInt32)],
  absent : Array[(UInt32, UInt32)],
) -> Unit raise {
  for (source, target) in present {
    assert_true(find(source, target) != @base.SPECIAL_EDGEID)
  }
  for (source, target) in absent {
    assert_eq(find(source, target), @base.SPECIAL_EDGEID)
  }
}

///|
test "unit_tests/contractor/graph_contractor.cpp::graph_contractor/contract_graph" {
  let graph = graph_for_test([(0, 1, 1)])
  ignore(@contract.contract_graph(graph))
  check_edges((a, b) => graph.find_edge(a, b), [(0, 1)], [(1, 0)])

  let graph = graph_for_test([(0, 1, 1), (1, 2, 1)])
  ignore(@contract.contract_graph(graph))
  check_edges((a, b) => graph.find_edge(a, b), [(0, 1), (2, 1)], [
    (1, 0),
    (1, 2),
    (2, 0),
    (0, 2),
  ])
  let small_edges : Array[@ch_data.QueryEdge] = @contract.to_edges(graph)
  assert_true(
    small_edges.map(query_edge_fields) ==
    [
      QueryEdgeFields::{
        source: 0,
        target: 1,
        weight: 1,
        duration: 2U,
        distance: 1.0F,
        turn_id: 0,
        shortcut: false,
        forward: 1,
        backward: 1,
      },
      QueryEdgeFields::{
        source: 1,
        target: 1,
        weight: 2,
        duration: 4U,
        distance: 2.0F,
        turn_id: 2,
        shortcut: true,
        forward: 1,
        backward: 0,
      },
      QueryEdgeFields::{
        source: 2,
        target: 1,
        weight: 1,
        duration: 2U,
        distance: 1.0F,
        turn_id: 3,
        shortcut: false,
        forward: 1,
        backward: 1,
      },
    ],
  )

  let graph = graph_for_test([(0, 1, 1), (1, 2, 1), (0, 2, 1)])
  ignore(@contract.contract_graph(graph))
  check_edges((a, b) => graph.find_edge(a, b), [(0, 1), (0, 2), (1, 2)], [
    (1, 0),
    (2, 0),
    (2, 1),
  ])

  let graph = graph_for_test([(0, 1, 1), (1, 2, 1), (2, 3, 1), (3, 0, 1)])
  ignore(@contract.contract_graph(graph))
  check_edges(
    (a, b) => graph.find_edge(a, b),
    [(0, 1), (0, 3), (2, 1), (2, 3), (1, 3), (3, 3), (1, 1)],
    [(0, 0), (2, 2), (1, 0), (3, 0), (1, 2), (3, 2), (3, 1), (0, 2), (2, 0)],
  )
}

///|
test "unit_tests/contractor/graph_contractor.cpp::graph_contractor/contract_excludable_graph" {
  let graph = graph_for_test([(0, 1, 1), (1, 2, 1), (2, 3, 1), (3, 0, 1)])
  let (result, filters) = @contract.contract_excludable_graph(graph, [
    [true, true, true, true],
    [false, true, true, true],
  ])
  check_edges(
    (a, b) => result.find_edge(a, b),
    [(1, 0), (1, 2), (3, 0), (3, 2), (2, 0), (0, 2)],
    [(0, 1), (2, 1), (0, 3), (2, 3), (1, 3), (3, 1)],
  )
  let shared_edge = result.find_edge(1, 2).reinterpret_as_int()
  let excluded_edge = result.find_edge(1, 0).reinterpret_as_int()
  assert_eq(filters.length(), 2)
  assert_eq(filters[0].length(), result.get_number_of_edges())
  assert_eq(filters[1].length(), result.get_number_of_edges())
  assert_true(filters[0][shared_edge])
  assert_true(filters[1][shared_edge])
  assert_true(filters[0][excluded_edge])
  assert_false(filters[1][excluded_edge])
  assert_eq(graph.get_number_of_edges(), 8)
}

///|
test "unit_tests/contractor/graph_contractor.cpp::graph_contractor/compaction_leaves_the_contracted_graph_unchanged" {
  let edges : Array[(UInt32, UInt32, Int32)] = []
  let width = 20
  for y in 0..<20 {
    for x in 0..<20 {
      let node = (y * width + x).reinterpret_as_uint()
      if x + 1 < width {
        edges.push((node, node + 1, 1))
      }
      if y + 1 < 20 {
        edges.push((node, node + width.reinterpret_as_uint(), 1))
      }
    }
  }
  let compacted = graph_for_test(edges)
  let reference = graph_for_test(edges)
  ignore(
    @contract.contract_graph(compacted, edge_list_compaction_threshold=4500UL),
  )
  ignore(@contract.contract_graph(reference))
  let compacted_edges : Array[@ch_data.QueryEdge] = @contract.to_edges(
    compacted,
  )
  let reference_edges : Array[@ch_data.QueryEdge] = @contract.to_edges(
    reference,
  )
  compacted_edges.sort_by((left, right) => {
    Compare::compare(query_edge_fields(left), query_edge_fields(right))
  })
  reference_edges.sort_by((left, right) => {
    Compare::compare(query_edge_fields(left), query_edge_fields(right))
  })
  assert_eq(compacted_edges.length(), reference_edges.length())
  assert_true(compacted_edges == reference_edges)
}

///|
test "unit_tests/contractor/graph_contractor.cpp::graph_contractor/compaction_that_cannot_free_enough_space_throws" {
  let graph = graph_for_test([(0, 1, 1), (1, 2, 1), (2, 3, 1), (3, 0, 1)])
  let threw = try {
    ignore(@contract.contract_graph(graph, edge_list_compaction_threshold=1UL))
    false
  } catch {
    @base.Exception(_) => true
  }
  assert_true(threw)
}

///|
test "contractor flat graph agrees with dynamic graph on fixed seed medium graph" {
  let node_count = 96U
  let mut seed = 0x5eed1234U
  let inputs : Array[@contract.ContractorEdge] = []
  for node in 0U..<node_count {
    let target = (node + 1U) % node_count
    let weight = 80 + node.reinterpret_as_int() % 40
    let data = @contract.ContractorEdgeData::new(
      @base.to_alias(weight),
      @base.to_alias(weight + 3),
      @base.to_alias(Float::from_int(weight) * 0.25F),
      1,
      10000U + node,
      false,
      true,
      true,
    )
    inputs.push({ source: node, target, data, })
  }
  for index in 0..<520 {
    seed = seed * 1664525U + 1013904223U
    let source = seed % node_count
    seed = seed * 1664525U + 1013904223U
    let target = seed % node_count
    if source != target {
      let weight = ((seed >> 8) % 500U).to_int() + 1
      let data = @contract.ContractorEdgeData::new(
        @base.to_alias(weight),
        @base.to_alias(weight + 3),
        @base.to_alias(Float::from_int(weight) * 0.25F),
        1,
        index.to_uint(),
        false,
        true,
        true,
      )
      inputs.push({ source, target, data, })
      inputs.push({ source: target, target: source, data, })
    }
  }
  inputs.sort_by((left, right) => {
    if left.source == right.source {
      left.target.compare(right.target)
    } else {
      left.source.compare(right.source)
    }
  })
  let dynamic = @ds.DynamicGraph::from_edges(node_count, inputs[:])
  let flat = @contract.ContractorGraph::from_edges(node_count, inputs[:])
  assert_eq(dynamic.get_number_of_edges(), flat.get_number_of_edges())
  for node in 0U..<node_count {
    let old_range = dynamic.get_adjacent_edge_range(node)
    let first = flat.begin_edges(node)
    assert_eq(old_range.size(), flat.get_out_degree(node))
    for offset in 0..<old_range.size() {
      let old_edge = (old_range.first + offset).reinterpret_as_uint()
      let new_edge = (first + offset).reinterpret_as_uint()
      let old_data = dynamic.get_edge_data(old_edge)
      let new_data = flat.get_edge_data(new_edge)
      assert_eq(dynamic.get_target(old_edge), flat.get_target(new_edge))
      assert_eq(old_data.weight.value(), new_data.weight.value())
      assert_eq(old_data.duration.value(), new_data.duration.value())
      assert_eq(old_data.distance.value(), new_data.distance.value())
      assert_eq(old_data.id, new_data.id)
      assert_eq(old_data.original_edges, new_data.original_edges)
      assert_eq(old_data.shortcut, new_data.shortcut)
      assert_eq(old_data.forward, new_data.forward)
      assert_eq(old_data.backward, new_data.backward)
    }
  }
  let flat_again = @contract.ContractorGraph::from_edges(node_count, inputs[:])
  ignore(@contract.contract_graph(flat))
  ignore(@contract.contract_graph(flat_again))
  let first_result : Array[@ch_data.QueryEdge] = @contract.to_edges(flat)
  let second_result : Array[@ch_data.QueryEdge] = @contract.to_edges(flat_again)
  assert_true(
    first_result.map(query_edge_fields) == second_result.map(query_edge_fields),
  )
}

///|
test "fixed seed connected medium graph contraction matches baseline output" {
  let node_count = 96U
  let edges : Array[@contract.ContractorEdge] = []
  let mut seed = 0x5eed1234U
  for node in 0U..<node_count {
    let target = (node + 1U) % node_count
    let weight = 80 + node.reinterpret_as_int() % 40
    let data = @contract.ContractorEdgeData::new(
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
    let data = @contract.ContractorEdgeData::new(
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
  let graph = @contract.to_contractor_graph(node_count, edges[:])
  ignore(@contract.contract_graph(graph))
  let result : Array[@ch_data.QueryEdge] = @contract.to_edges(graph)
  assert_eq(result.length(), 745)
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
}
