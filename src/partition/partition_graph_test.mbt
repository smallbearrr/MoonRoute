// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/partition_graph.hpp

///|
test "partition_graph_node_and_edge_entry_ids" {
  let nodes = [
    NodeEntryWrapper::new(0, 1, "first"),
    NodeEntryWrapper::new(1, 2, "second"),
  ]
  let edges = [EdgeT::new("a"), EdgeT::new("b")]
  let graph = RemappableGraph::new(nodes, edges)
  let node = graph.nodes()[1]

  assert_eq(graph.edges(node).length(), 1)
  assert_eq(graph.edges(1U).length(), 1)
  assert_eq(graph.begin_edges(node), 1)
  assert_eq(graph.begin_edges(1U), 1)
  assert_eq(graph.end_edges(node), 2)
  assert_eq(graph.end_edges(1U), 2)
  assert_eq(graph.get_id(node), 1U)
  assert_eq(graph.get_id(graph.edge(1U)), 1U)
}
