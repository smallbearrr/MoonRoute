// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/edge_based_graph.hpp

///|
test "edge data forwards direction to its base" {
  let data = @mld_data.EdgeBasedGraphEdgeData::with_values(
    7,
    @base.to_alias(13),
    @base.to_alias(2.5),
    @base.to_alias(19),
    true,
    false,
  )
  assert_true(data.is_unidirectional())
  data.base.backward = true
  assert_false(data.is_unidirectional())

  let copied = @mld_data.EdgeBasedGraphEdgeData::from_base(data.base)
  data.base.forward = false
  assert_true(data.is_unidirectional())
  assert_false(copied.is_unidirectional())
}

///|
test "graph constructors with and without a checksum" {
  let empty = @mld_data.DynamicEdgeBasedGraph::new()
  assert_eq(empty.get_number_of_nodes(), 0)
  assert_eq(empty.connectivity_checksum, 0)

  let with_nodes = @mld_data.DynamicEdgeBasedGraph::with_nodes(2)
  assert_eq(with_nodes.get_number_of_nodes(), 2)
  assert_eq(with_nodes.get_number_of_edges(), 0)
  assert_eq(with_nodes.connectivity_checksum, 0)
  let checksummed_nodes = @mld_data.DynamicEdgeBasedGraph::with_nodes(
    2,
    connectivity_checksum=17,
  )
  assert_eq(checksummed_nodes.connectivity_checksum, 17)

  let edge = @mld_data.dynamic_edge_based_graph_edge(0, 1)
  let graph = @mld_data.DynamicEdgeBasedGraph::from_edges(2, [edge])
  assert_eq(graph.get_number_of_nodes(), 2)
  assert_eq(graph.get_number_of_edges(), 1)
  assert_eq(graph.find_edge(0, 1), 0)
  assert_eq(graph.connectivity_checksum, 0)
  edge.data.base.turn_id = 7
  assert_eq(graph.get_edge_data(0).base.turn_id, 0)

  let checksummed_edges = @mld_data.DynamicEdgeBasedGraph::from_edges(
    2,
    [edge],
    connectivity_checksum=123,
  )
  assert_eq(checksummed_edges.connectivity_checksum, 123)
  assert_eq(checksummed_edges.get_edge_data(0).base.turn_id, 7)
}

///|
test "input edges order by endpoints and graph searches use distance" {
  let default = @mld_data.default_dynamic_edge_based_graph_edge()
  assert_eq(default.source, @base.SPECIAL_NODEID)
  assert_eq(default.target, @base.SPECIAL_NODEID)

  let first = @mld_data.dynamic_edge_based_graph_edge(0, 1)
  first.data.base.distance = @base.to_alias(1.9)
  first.data.base.weight = @base.to_alias(1)
  let second = @mld_data.dynamic_edge_based_graph_edge(0, 1)
  second.data.base.distance = @base.to_alias(1.1)
  second.data.base.weight = @base.to_alias(2)
  second.data.base.forward = true
  assert_false(@mld_data.dynamic_edge_based_graph_edge_less(first, second))
  assert_false(@mld_data.dynamic_edge_based_graph_edge_less(second, first))
  assert_true(@mld_data.dynamic_edge_based_graph_edge_less(first, default))

  let graph = @mld_data.DynamicEdgeBasedGraph::from_edges(2, [first, second])
  assert_eq(graph.get_directed_out_degree(0), 1)
  assert_eq(graph.find_smallest_edge(0, 1), 1)
  assert_eq(graph.find_smallest_edge(1, 0), @base.SPECIAL_EDGEID)
}

///|
test "edge preparation supports caller-selected output edge type" {
  let edge = @model.EdgeBasedEdge::with_values(
    1,
    2,
    7,
    @base.to_alias(5),
    @base.to_alias(9),
    @base.to_alias(1.5),
    true,
    false,
  )
  let prepared : Array[@model.EdgeBasedEdge] = @mld_data.prepare_edges_for_usage_in_graph([
      edge,
    ],
  )
  assert_eq(prepared.length(), 1)
  assert_eq(prepared[0].source, 1U)
  assert_eq(prepared[0].target, 2U)
  assert_eq(@base.from_alias(prepared[0].data.weight), 5)
  assert_true(prepared[0].data.forward)
  assert_false(prepared[0].data.backward)
}
