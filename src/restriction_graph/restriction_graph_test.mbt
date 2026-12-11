// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/extractor/restriction_graph.cpp

///|
#derive(Eq, Compare)
struct Instruction {
  to : @base.NodeID
  is_only : Bool
}

///|
fn make_way_restriction(
  from : @base.NodeID,
  via : Array[@base.NodeID],
  to : @base.NodeID,
  is_only : Bool,
) -> @model.TurnRestriction {
  @model.TurnRestriction::new(
    @model.TurnPath::WayPath({ from, via, to, }),
    is_only~,
  )
}

///|
fn make_node_restriction(
  from : @base.NodeID,
  via : @base.NodeID,
  to : @base.NodeID,
  is_only : Bool,
) -> @model.TurnRestriction {
  @model.TurnRestriction::new(
    @model.TurnPath::NodePath({ from, via, to, }),
    is_only~,
  )
}

///|
fn check_instructions(
  restrictions : @restriction_graph.RestrictionRange,
  expected : Array[Instruction],
) -> Unit {
  let actual : Array[Instruction] = []
  for restriction in restrictions {
    actual.push({
      to: restriction.turn_path.to(),
      is_only: restriction.is_only,
    })
  }
  actual.sort()
  let expected = expected.copy()
  expected.sort()
  if actual != expected {
    abort("restriction instructions mismatch")
  }
}

///|
fn check_edges(
  edges : @restriction_graph.EdgeRange,
  expected : Array[@base.NodeID],
) -> Unit {
  let actual : Array[@base.NodeID] = []
  for edge in edges {
    actual.push(edge.node_based_to)
  }
  actual.sort()
  let expected = expected.copy()
  expected.sort()
  if actual != expected {
    abort("restriction edges mismatch")
  }
}

///|
fn next_edges(
  edges : @restriction_graph.EdgeRange,
) -> Map[@base.NodeID, @base.RestrictionID] {
  let result : Map[@base.NodeID, @base.RestrictionID] = {}
  for edge in edges {
    result[edge.node_based_to] = edge.target
  }
  result
}

///|
fn check_node(
  graph : @restriction_graph.RestrictionGraph,
  id : @base.RestrictionID,
  expected_instructions : Array[Instruction],
  expected_edges : Array[@base.NodeID],
) -> Map[@base.NodeID, @base.RestrictionID] {
  check_instructions(graph.get_restrictions(id), expected_instructions)
  check_edges(graph.get_edges(id), expected_edges)
  next_edges(graph.get_edges(id))
}

///|
fn validate_start_node(
  graph : @restriction_graph.RestrictionGraph,
  from : @base.NodeID,
  to : @base.NodeID,
  expected_instructions : Array[Instruction],
  expected_edges : Array[@base.NodeID],
) -> Map[@base.NodeID, @base.RestrictionID] {
  let id = match graph.start_edge_to_node.get((from, to)) {
    Some(id) => id
    None => abort("missing start restriction node")
  }
  if !(id >= graph.num_via_nodes.to_uint64() &&
    id < graph.nodes.length().to_uint64()) {
    abort("invalid start restriction node")
  }
  check_node(graph, id, expected_instructions, expected_edges)
}

///|
fn validate_via_node(
  graph : @restriction_graph.RestrictionGraph,
  id : @base.RestrictionID,
  from : @base.NodeID,
  to : @base.NodeID,
  expected_instructions : Array[Instruction],
  expected_edges : Array[@base.NodeID],
) -> Map[@base.NodeID, @base.RestrictionID] {
  let ids = match graph.via_edge_to_node.get((from, to)) {
    Some(ids) => ids
    None => abort("missing via restriction edge")
  }
  if !ids.any(item => item == id) || id >= graph.num_via_nodes.to_uint64() {
    abort("invalid via restriction node")
  }
  check_node(graph, id, expected_instructions, expected_edges)
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/empty_restrictions" {
  let graph = @restriction_graph.construct_restriction_graph([])
  assert_true(graph.nodes.is_empty())
  assert_eq(graph.num_via_nodes, 0)
  assert_true(graph.edges.is_empty())
  assert_true(graph.start_edge_to_node.is_empty())
  assert_true(graph.via_edge_to_node.is_empty())
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/node_restriction" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_node_restriction(0, 1, 2, true),
  ])
  assert_eq(graph.nodes.length(), 1)
  assert_eq(graph.num_via_nodes, 0)
  assert_eq(graph.start_edge_to_node.length(), 1)
  assert_eq(graph.via_edge_to_node.length(), 0)
  assert_eq(graph.edges.length(), 0)
  let _ = validate_start_node(graph, 0, 1, [{ to: 2, is_only: true, }], [])
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/way_restriction" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, true),
  ])
  assert_eq(graph.nodes.length(), 3)
  assert_eq(graph.num_via_nodes, 2)
  assert_eq(graph.start_edge_to_node.length(), 1)
  assert_eq(graph.via_edge_to_node.length(), 2)
  assert_eq(graph.edges.length(), 2)
  let start_edges = validate_start_node(graph, 0, 1, [], [2])
  let via_edges = validate_via_node(graph, start_edges[2], 1, 2, [], [3])
  let _ = validate_via_node(
    graph,
    via_edges[3],
    2,
    3,
    [{ to: 4, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/disconnected_restrictions" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, true),
    make_way_restriction(5, [6, 7, 8], 9, true),
  ])
  assert_eq(graph.nodes.length(), 6)
  assert_eq(graph.num_via_nodes, 4)
  assert_eq(graph.edges.length(), 4)
  assert_eq(graph.start_edge_to_node.length(), 2)
  assert_eq(graph.via_edge_to_node.length(), 4)
  let start_edges_1 = validate_start_node(graph, 0, 1, [], [2])
  let start_edges_2 = validate_start_node(graph, 5, 6, [], [7])
  let via_edges_1 = validate_via_node(graph, start_edges_1[2], 1, 2, [], [3])
  let _ = validate_via_node(
    graph,
    via_edges_1[3],
    2,
    3,
    [{ to: 4, is_only: true, }],
    [],
  )
  let via_edges_2 = validate_via_node(graph, start_edges_2[7], 6, 7, [], [8])
  let _ = validate_via_node(
    graph,
    via_edges_2[8],
    7,
    8,
    [{ to: 9, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/same_prefix_restrictions" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, true),
    make_way_restriction(0, [1, 2, 5], 6, true),
  ])
  assert_eq(graph.nodes.length(), 4)
  assert_eq(graph.num_via_nodes, 3)
  assert_eq(graph.edges.length(), 3)
  assert_eq(graph.start_edge_to_node.length(), 1)
  assert_eq(graph.via_edge_to_node.length(), 3)
  let start_edges = validate_start_node(graph, 0, 1, [], [2])
  let via_edges = validate_via_node(graph, start_edges[2], 1, 2, [], [3, 5])
  let _ = validate_via_node(
    graph,
    via_edges[3],
    2,
    3,
    [{ to: 4, is_only: true, }],
    [],
  )
  let _ = validate_via_node(
    graph,
    via_edges[5],
    2,
    5,
    [{ to: 6, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/duplicate_edges" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, true),
    make_way_restriction(5, [1, 2, 3], 6, true),
  ])
  assert_eq(graph.nodes.length(), 6)
  assert_eq(graph.num_via_nodes, 4)
  assert_eq(graph.edges.length(), 4)
  assert_eq(graph.start_edge_to_node.length(), 2)
  assert_eq(graph.via_edge_to_node.length(), 2)
  assert_eq(
    graph.via_edge_to_node.get((1, 2)).unwrap().length() +
    graph.via_edge_to_node.get((2, 3)).unwrap().length(),
    4,
  )
  assert_eq(graph.via_edge_to_node.get((1, 2)).unwrap().length(), 2)
  assert_eq(graph.via_edge_to_node.get((2, 3)).unwrap().length(), 2)
  let start_edges_1 = validate_start_node(graph, 0, 1, [], [2])
  let start_edges_2 = validate_start_node(graph, 5, 1, [], [2])
  let via_edges_1 = validate_via_node(graph, start_edges_1[2], 1, 2, [], [3])
  let _ = validate_via_node(
    graph,
    via_edges_1[3],
    2,
    3,
    [{ to: 4, is_only: true, }],
    [],
  )
  let via_edges_2 = validate_via_node(graph, start_edges_2[2], 1, 2, [], [3])
  let _ = validate_via_node(
    graph,
    via_edges_2[3],
    2,
    3,
    [{ to: 6, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/nested_restriction" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, true),
    make_node_restriction(1, 2, 4, true),
  ])
  assert_eq(graph.nodes.length(), 4)
  assert_eq(graph.num_via_nodes, 2)
  assert_eq(graph.edges.length(), 2)
  assert_eq(graph.start_edge_to_node.length(), 2)
  assert_eq(graph.via_edge_to_node.length(), 2)
  let start_edges_1 = validate_start_node(graph, 0, 1, [], [2])
  let _ = validate_start_node(graph, 1, 2, [{ to: 4, is_only: true, }], [])
  let via_edges_1 = validate_via_node(
    graph,
    start_edges_1[2],
    1,
    2,
    [{ to: 4, is_only: true, }],
    [3],
  )
  let _ = validate_via_node(
    graph,
    via_edges_1[3],
    2,
    3,
    [{ to: 4, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/partially_nested_restriction" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, true),
    make_way_restriction(2, [3, 4], 5, true),
  ])
  assert_eq(graph.nodes.length(), 5)
  assert_eq(graph.num_via_nodes, 3)
  assert_eq(graph.edges.length(), 4)
  assert_eq(graph.start_edge_to_node.length(), 2)
  assert_eq(graph.via_edge_to_node.length(), 3)
  let start_edges_1 = validate_start_node(graph, 0, 1, [], [2])
  let start_edges_2 = validate_start_node(graph, 2, 3, [], [4])
  let via_edges_1 = validate_via_node(graph, start_edges_1[2], 1, 2, [], [3])
  let _ = validate_via_node(
    graph,
    via_edges_1[3],
    2,
    3,
    [{ to: 4, is_only: true, }],
    [4],
  )
  let _ = validate_via_node(
    graph,
    start_edges_2[4],
    3,
    4,
    [{ to: 5, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/conflicting_nested_restriction" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, false),
    make_way_restriction(2, [3, 4], 5, true),
  ])
  assert_eq(graph.nodes.length(), 5)
  assert_eq(graph.num_via_nodes, 3)
  assert_eq(graph.edges.length(), 3)
  assert_eq(graph.start_edge_to_node.length(), 2)
  assert_eq(graph.via_edge_to_node.length(), 3)
  let start_edges_1 = validate_start_node(graph, 0, 1, [], [2])
  let start_edges_2 = validate_start_node(graph, 2, 3, [], [4])
  let via_edges_1 = validate_via_node(graph, start_edges_1[2], 1, 2, [], [3])
  let _ = validate_via_node(
    graph,
    via_edges_1[3],
    2,
    3,
    [{ to: 4, is_only: false, }],
    [],
  )
  let _ = validate_via_node(
    graph,
    start_edges_2[4],
    3,
    4,
    [{ to: 5, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/restriction_edge_matches_start" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 2, 3], 4, true),
    make_way_restriction(3, [4, 5], 6, true),
  ])
  assert_eq(graph.nodes.length(), 5)
  assert_eq(graph.num_via_nodes, 3)
  assert_eq(graph.edges.length(), 3)
  assert_eq(graph.start_edge_to_node.length(), 2)
  assert_eq(graph.via_edge_to_node.length(), 3)
  let start_edges_1 = validate_start_node(graph, 0, 1, [], [2])
  let start_edges_2 = validate_start_node(graph, 3, 4, [], [5])
  let via_edges_1 = validate_via_node(graph, start_edges_1[2], 1, 2, [], [3])
  let _ = validate_via_node(
    graph,
    via_edges_1[3],
    2,
    3,
    [{ to: 4, is_only: true, }],
    [],
  )
  let _ = validate_via_node(
    graph,
    start_edges_2[5],
    4,
    5,
    [{ to: 6, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/self_nested_restriction" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [1, 0, 1, 2], 3, true),
  ])
  assert_eq(graph.nodes.length(), 4)
  assert_eq(graph.num_via_nodes, 3)
  assert_eq(graph.edges.length(), 4)
  assert_eq(graph.start_edge_to_node.length(), 1)
  assert_eq(graph.via_edge_to_node.length(), 3)
  let start_edges_1 = validate_start_node(graph, 0, 1, [], [0])
  let via_edges_1 = validate_via_node(graph, start_edges_1[0], 1, 0, [], [1])
  let via_edges_2 = validate_via_node(graph, via_edges_1[1], 0, 1, [], [0, 2])
  let _ = validate_via_node(
    graph,
    via_edges_2[2],
    1,
    2,
    [{ to: 3, is_only: true, }],
    [],
  )
}

///|
test "unit_tests/extractor/restriction_graph.cpp::restriction_graph/single_node_restriction" {
  let graph = @restriction_graph.construct_restriction_graph([
    make_way_restriction(0, [0, 0, 0, 0], 0, true),
  ])
  assert_eq(graph.nodes.length(), 4)
  assert_eq(graph.num_via_nodes, 3)
  assert_eq(graph.edges.length(), 4)
  assert_eq(graph.start_edge_to_node.length(), 1)
  assert_eq(graph.via_edge_to_node.length(), 1)
  assert_eq(graph.via_edge_to_node.get((0, 0)).unwrap().length(), 3)
  let start_edges_1 = validate_start_node(graph, 0, 0, [], [0])
  let via_edges_1 = validate_via_node(graph, start_edges_1[0], 0, 0, [], [0])
  let via_edges_2 = validate_via_node(graph, via_edges_1[0], 0, 0, [], [0])
  let _ = validate_via_node(
    graph,
    via_edges_2[0],
    0,
    0,
    [{ to: 0, is_only: true, }],
    [0],
  )
}
