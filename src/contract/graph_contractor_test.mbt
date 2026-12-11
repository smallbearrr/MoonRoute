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
  @ds.DynamicGraph::from_edges(number_of_nodes, inputs[:])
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
