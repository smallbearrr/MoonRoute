// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/query_graph.hpp

///|
test "query graph owns its input data" {
  let data = @ch_data.EdgeData::default()
  data.weight = @base.to_alias(3)
  let nodes : Array[@ds.NodeArrayEntry] = [
    { first_edge: 0U, },
    { first_edge: 1U, },
    { first_edge: 1U, },
  ]
  let edges : Array[@ds.EdgeArrayEntry[@ch_data.EdgeData]] = [
    { target: 1U, data, },
  ]
  let from_arrays = @ch_data.QueryGraph::from_arrays(nodes, edges)
  let from_sorted = @ch_data.QueryGraph::new(2U, [
    { source: 0U, target: 1U, data, },
  ])
  data.weight = @base.to_alias(10)
  nodes[1] = { first_edge: 0U, }
  edges[0] = { target: 0U, data, }
  assert_eq(from_arrays.get_out_degree(0U), 1)
  assert_eq(from_arrays.get_target(0U), 1U)
  assert_eq(from_arrays.get_edge_data(0U).weight.value(), 3)
  assert_eq(from_sorted.get_edge_data(0U).weight.value(), 3)
}

///|
test "query graph view shares the supplied slices" {
  let heavy = @ch_data.EdgeData::default()
  heavy.weight = @base.to_alias(5)
  let light = @ch_data.EdgeData::default()
  light.weight = @base.to_alias(2)
  let nodes : Array[@ds.NodeArrayEntry] = [
    { first_edge: 99U, },
    { first_edge: 0U, },
    { first_edge: 2U, },
    { first_edge: 2U, },
  ]
  let edges : Array[@ds.EdgeArrayEntry[@ch_data.EdgeData]] = [
    { target: 0U, data: heavy, },
    { target: 1U, data: heavy, },
    { target: 1U, data: light, },
  ]
  let node_view = @base.VectorView::new(nodes, offset=1)
  let edge_view = @base.VectorView::new(edges, offset=1)
  let graph = @ch_data.QueryGraphView::from_views(node_view, edge_view)
  node_view.reset_all([{ first_edge: 0U, }], 1)
  edge_view.reset_all([], 0)
  assert_eq(graph.get_number_of_nodes(), 2)
  assert_eq(graph.find_smallest_edge(0U, 1U, _ => true), 1U)
  nodes[2] = { first_edge: 1U, }
  assert_eq(graph.end_edges(0U), 1U)
  graph.set_edge_data(0U, light)
  assert_eq(edges[1].data.weight.value(), 2)
  assert_eq(edges[0].data.weight.value(), 5)
  edges[1] = { target: 0U, data: heavy, }
  assert_eq(graph.get_target(0U), 0U)
}

///|
test "query graph view renumbers the shared slices" {
  let data = @ch_data.EdgeData::default()
  let nodes : Array[@ds.NodeArrayEntry] = [
    { first_edge: 99U, },
    { first_edge: 0U, },
    { first_edge: 2U, },
    { first_edge: 2U, },
    { first_edge: 3U, },
    { first_edge: 99U, },
  ]
  let edges : Array[@ds.EdgeArrayEntry[@ch_data.EdgeData]] = [
    { target: 99U, data, },
    { target: 1U, data: { ..data, turn_id: 10U, }, },
    { target: 2U, data: { ..data, turn_id: 20U, }, },
    { target: 0U, data: { ..data, turn_id: 30U, }, },
    { target: 99U, data, },
  ]
  let graph = @ch_data.QueryGraphView::from_views(
    @base.VectorView::new(nodes, offset=1, length=4),
    @base.VectorView::new(edges, offset=1, length=3),
  )
  graph.renumber([2U, 0U, 1U])
  assert_eq(graph.get_out_degree(0U), 0)
  assert_eq(graph.find_edge(1U, 2U), 0U)
  assert_eq(graph.find_edge(2U, 0U), 1U)
  assert_eq(graph.find_edge(2U, 1U), 2U)
  assert_eq(nodes.map(node => node.first_edge), [99U, 0U, 0U, 1U, 3U, 99U])
  assert_eq(edges.map(edge => edge.target), [99U, 2U, 0U, 1U, 99U])
  assert_eq(edges[1:4].map(edge => edge.data.turn_id), [30U, 10U, 20U])
  nodes[2] = { first_edge: 1U, }
  assert_eq(graph.get_out_degree(0U), 1)
}
