// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/static_graph.hpp, unit_tests/partitioner/remove_unconnected.cpp

///|
struct RemoveUnconnectedEdgeData {
  forward : Bool
  backward : Bool
}

///|
pub impl @partition.BoundaryEdgeData for RemoveUnconnectedEdgeData with fn forward(
  self,
) {
  self.forward
}

///|
pub impl @partition.BoundaryEdgeData for RemoveUnconnectedEdgeData with fn backward(
  self,
) {
  self.backward
}

///|
struct RemoveUnconnectedGraph {
  graph : @ds.StaticGraph[RemoveUnconnectedEdgeData]
}

///|
pub impl @partition.BoundaryGraph for RemoveUnconnectedGraph with fn get_number_of_nodes(
  self,
) {
  self.graph.get_number_of_nodes()
}

///|
pub impl @partition.BoundaryGraph for RemoveUnconnectedGraph with fn get_adjacent_edge_range(
  self,
  node,
) {
  self.graph.get_adjacent_edge_range(node)
}

///|
pub impl @partition.BoundaryGraph for RemoveUnconnectedGraph with fn get_edge_data(
  self,
  edge,
) {
  let data : &@partition.BoundaryEdgeData = self.graph.get_edge_data(
    edge.to_uint(),
  )
  data
}

///|
pub impl @partition.BoundaryGraph for RemoveUnconnectedGraph with fn get_target(
  self,
  edge,
) {
  self.graph.get_target(edge.to_uint())
}

///|
test "unit_tests/partitioner/remove_unconnected.cpp::remove_unconnected_tests/remove_minimum_border_eges" {
  let pairs = [
    (0U, 1U),
    (1U, 2U),
    (2U, 0U),
    (3U, 4U),
    (4U, 5U),
    (5U, 3U),
    (6U, 7U),
    (7U, 8U),
    (8U, 6U),
    (10U, 11U),
    (11U, 12U),
    (12U, 11U),
    (3U, 6U),
    (2U, 10U),
  ]
  let input : Array[@ds.InputEdge[RemoveUnconnectedEdgeData]] = []
  for (source, target) in pairs {
    input.push({ source, target, data: { forward: true, backward: false, }, })
    input.push({
      source: target,
      target: source,
      data: { forward: false, backward: true, },
    })
  }
  input.sort_by((left, right) => {
    let source_order = left.source.compare(right.source)
    if source_order == 0 {
      left.target.compare(right.target)
    } else {
      source_order
    }
  })
  let graph = RemoveUnconnectedGraph::{
    graph: @ds.StaticGraph::new(13U, input),
  }
  let partitions : Array[@partition.Partition] = [
    [0U, 0U, 0U, 0U, 1U, 1U, 2U, 2U, 2U, 2U, 2U, 3U, 3U],
    [0U, 0U, 0U, 0U, 0U, 0U, 1U, 1U, 1U, 1U, 1U, 2U, 2U],
    [0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 1U, 1U],
  ]
  let num_unconnected = @partition.remove_unconnected_boundary_nodes(
    graph, partitions,
  )
  assert_eq(num_unconnected, 2)
  assert_eq(partitions[0], [0U, 0U, 0U, 1U, 1U, 1U, 2U, 2U, 2U, 2U, 0U, 3U, 3U])
  assert_eq(partitions[1], [0U, 0U, 0U, 0U, 0U, 0U, 1U, 1U, 1U, 1U, 0U, 2U, 2U])
  assert_eq(partitions[2], [0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 0U, 1U, 1U])
}
