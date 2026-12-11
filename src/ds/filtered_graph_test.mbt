// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/filtered_graph.hpp

///|
test "filtered_graph constructor copies filter state" {
  let graph = StaticGraph::new(2U, [
    InputEdge::{ source: 0U, target: 1U, data: NoEdgeData::NoEdgeData, },
  ])
  let filter = [false]
  let filtered = FilteredGraphImpl::new(graph, filter)
  filter[0] = true
  assert_eq(filtered.get_out_degree(0U), 0)
}
