// MoonRoute infrastructure, no OSRM source.

///|
test "DynamicGraph from_edges matches the per-node scan" {
  let nodes = 6
  let input : Array[@ds.InputEdge[Int32]] = [
    { source: 3, target: 4, data: 10, },
    { source: 0, target: 3, data: 20, },
    { source: 6, target: 0, data: 30, },
    { source: 3, target: 0, data: 40, },
    { source: 4, target: 3, data: 50, },
    { source: @base.SPECIAL_NODEID, target: 3, data: 60, },
    { source: 0, target: 6, data: 70, },
    { source: 3, target: 4, data: 80, },
  ]
  let expected_nodes : Array[(Int32, Int32)] = []
  let expected_edges : Array[(UInt32, Int32?)] = []
  for node in 0..<nodes {
    let first_edge = expected_edges.length()
    for edge in input {
      if edge.source.reinterpret_as_int() == node {
        expected_edges.push((edge.target, Some(edge.data)))
      }
    }
    expected_nodes.push((first_edge, expected_edges.length() - first_edge))
  }

  let graph = @ds.DynamicGraph::from_edges(nodes.reinterpret_as_uint(), input)
  assert_eq(graph.get_number_of_nodes(), nodes)
  assert_eq(graph.get_number_of_edges(), expected_edges.length())
  assert_eq(graph.node_array.length(), expected_nodes.length())
  assert_eq(graph.edge_list.length(), expected_edges.length())
  for index, node in graph.node_array {
    assert_eq((node.first_edge, node.edges), expected_nodes[index])
  }
  for index, edge in graph.edge_list {
    assert_eq((edge.target, edge.data), expected_edges[index])
  }
}

///|
test "DynamicGraph from_edges builds a million edges" {
  let nodes = 200_000
  let edges_per_node = 5
  let input = Array::makei(nodes * edges_per_node, index => {
    let source = nodes - 1 - index % nodes
    let offset = index / nodes
    @ds.InputEdge::{
      source: source.reinterpret_as_uint(),
      target: ((source + offset + 1) % nodes).reinterpret_as_uint(),
      data: offset,
    }
  })
  let graph = @ds.DynamicGraph::from_edges(nodes.reinterpret_as_uint(), input)
  assert_eq(graph.get_number_of_edges(), input.length())
  for source in [0, nodes / 2, nodes - 1] {
    let node = source.reinterpret_as_uint()
    let range = graph.get_adjacent_edge_range(node)
    assert_eq(range.front(), source * edges_per_node)
    assert_eq(range.size(), edges_per_node)
    for offset in 0..<edges_per_node {
      let edge = (range.front() + offset).reinterpret_as_uint()
      assert_eq(
        graph.get_target(edge),
        ((source + offset + 1) % nodes).reinterpret_as_uint(),
      )
      assert_eq(graph.get_edge_data(edge), offset)
    }
  }
}
