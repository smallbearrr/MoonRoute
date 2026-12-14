// Ported from osrm-backend v26.11.0 (BSD-2-Clause): unit_tests/partitioner/dinic.cpp

///|
test "unit_tests/partitioner/dinic.cpp::dinic_algorithm/horizontal_cut_between_two_grids" {
  let step = 0.01
  let rows = 10
  let cols = 10
  let coordinates = []
  let edges = []
  append_partition_test_grid(coordinates, edges, rows, cols, step)
  append_partition_test_grid(
    coordinates,
    edges,
    10 * rows,
    cols,
    step,
    lat_base=rows.to_double() * step,
  )
  for (from, to) in [(45, 1001), (55, 800), (65, 600), (75, 200)] {
    push_partition_test_edge(edges, from, to)
    push_partition_test_edge(edges, to, from)
  }
  let graph = make_partition_test_graph(coordinates, edges)
  let _state = @partition.RecursiveBisectionState::new(graph)
  let view = @partition.BisectionGraphView::new(graph)
  let sources = @partition.SourceSinkNodes::new(view.number_of_nodes())
  let sinks = @partition.SourceSinkNodes::new(view.number_of_nodes())
  for i in 0..<10 {
    sources.insert(i.reinterpret_as_uint())
    sinks.insert((1000 + i).reinterpret_as_uint())
  }
  let cut = @partition.DinicMaxFlow::new().call(view, sources, sinks)
  assert_true(cut.num_edges == 4)
}
