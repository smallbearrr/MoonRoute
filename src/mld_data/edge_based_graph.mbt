// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/edge_based_graph.hpp

///|
pub type Base = @model.EdgeData

///|
pub type EdgeBasedGraphEdgeDataBase = Base

///|
pub(all) struct EdgeBasedGraphEdgeData {
  base : EdgeBasedGraphEdgeDataBase
}

///|
pub fn EdgeBasedGraphEdgeData::new() -> EdgeBasedGraphEdgeData {
  { base: @model.EdgeData::new(), }
}

///|
pub fn EdgeBasedGraphEdgeData::with_values(
  turn_id : @base.NodeID,
  weight : @base.EdgeWeight,
  distance : @base.EdgeDistance,
  duration : @base.EdgeDuration,
  forward : Bool,
  backward : Bool,
) -> EdgeBasedGraphEdgeData {
  {
    base: @model.EdgeData::with_values(
      turn_id, weight, distance, duration, forward, backward,
    ),
  }
}

///|
pub fn EdgeBasedGraphEdgeData::from_base(base : Base) -> EdgeBasedGraphEdgeData {
  { base: { ..base, }, }
}

///|
pub fn EdgeBasedGraphEdgeData::copy(
  self : EdgeBasedGraphEdgeData,
) -> EdgeBasedGraphEdgeData {
  EdgeBasedGraphEdgeData::from_base(self.base)
}

///|
pub fn EdgeBasedGraphEdgeData::is_unidirectional(
  self : EdgeBasedGraphEdgeData,
) -> Bool {
  self.base.is_unidirectional()
}

///|
pub impl @ds.DynamicGraphWeight for EdgeBasedGraphEdgeData with fn distance(
  self,
) {
  let distance = @base.from_alias(self.base.distance)
  if distance < @base.from_alias(@base.invalid_edge_distance) {
    // The graph compares integer keys. Preserve the order of fractional distances.
    let key = if distance < 0.0 {
      -(-distance).reinterpret_as_int()
    } else if distance == 0.0 {
      0
    } else {
      distance.reinterpret_as_int()
    }
    @base.to_alias(key)
  } else {
    @base.invalid_edge_weight
  }
}

///|
pub impl @ds.DynamicGraphDirection for EdgeBasedGraphEdgeData with fn is_reversed(
  self,
) {
  !self.base.forward
}

///|
pub type DynamicEdgeBasedGraphEdge = DynamicEdgeBasedGraphEdgeBase

///|
pub type DynamicEdgeBasedGraphEdgeBase = @ds.InputEdge[EdgeBasedGraphEdgeData]

///|
pub fn default_dynamic_edge_based_graph_edge() -> DynamicEdgeBasedGraphEdge {
  {
    source: @base.SPECIAL_NODEID,
    target: @base.SPECIAL_NODEID,
    data: EdgeBasedGraphEdgeData::new(),
  }
}

///|
pub fn dynamic_edge_based_graph_edge(
  source : @base.NodeID,
  target : @base.NodeID,
  data~ : EdgeBasedGraphEdgeData = EdgeBasedGraphEdgeData::new(),
) -> DynamicEdgeBasedGraphEdge {
  { source, target, data: data.copy(), }
}

///|
pub fn dynamic_edge_based_graph_edge_less(
  left : DynamicEdgeBasedGraphEdge,
  right : DynamicEdgeBasedGraphEdge,
) -> Bool {
  left.source < right.source ||
  (left.source == right.source && left.target < right.target)
}

///|
pub struct DynamicEdgeBasedGraph {
  graph : DynamicEdgeBasedGraphBase
  mut connectivity_checksum : UInt32
}

///|
pub type DynamicEdgeBasedGraphBase = @ds.DynamicGraph[EdgeBasedGraphEdgeData]

///|
pub fn DynamicEdgeBasedGraph::new() -> DynamicEdgeBasedGraph {
  { graph: @ds.DynamicGraph::new(), connectivity_checksum: 0, }
}

///|
pub fn DynamicEdgeBasedGraph::set_connectivity_checksum(
  self : DynamicEdgeBasedGraph,
  checksum : UInt32,
) -> Unit {
  self.connectivity_checksum = checksum
}

///|
pub fn DynamicEdgeBasedGraph::with_nodes(
  nodes : @base.NodeID,
  connectivity_checksum~ : UInt32 = 0,
) -> DynamicEdgeBasedGraph {
  { graph: @ds.DynamicGraph::with_nodes(nodes), connectivity_checksum, }
}

///|
pub fn DynamicEdgeBasedGraph::new_with_edge_limit(
  nodes : @base.NodeID,
  edge_index_limit : Int32,
) -> DynamicEdgeBasedGraph {
  {
    graph: @ds.DynamicGraph::new_with_edge_limit(nodes, edge_index_limit),
    connectivity_checksum: 0,
  }
}

///|
pub fn DynamicEdgeBasedGraph::from_edges(
  nodes : @base.NodeID,
  edges : ArrayView[DynamicEdgeBasedGraphEdge],
  connectivity_checksum~ : UInt32 = 0,
) -> DynamicEdgeBasedGraph {
  let input_edges = edges.map(edge => { ..edge, data: edge.data.copy(), })
  {
    graph: @ds.DynamicGraph::from_edges(nodes, input_edges),
    connectivity_checksum,
  }
}

///|
pub fn DynamicEdgeBasedGraph::get_number_of_nodes(
  self : DynamicEdgeBasedGraph,
) -> Int32 {
  self.graph.get_number_of_nodes()
}

///|
pub fn DynamicEdgeBasedGraph::get_number_of_edges(
  self : DynamicEdgeBasedGraph,
) -> Int32 {
  self.graph.get_number_of_edges()
}

///|
pub fn DynamicEdgeBasedGraph::get_edge_capacity(
  self : DynamicEdgeBasedGraph,
) -> Int32 {
  self.graph.get_edge_capacity()
}

///|
pub fn DynamicEdgeBasedGraph::get_out_degree(
  self : DynamicEdgeBasedGraph,
  node : @base.NodeID,
) -> Int32 {
  self.graph.get_out_degree(node)
}

///|
pub fn DynamicEdgeBasedGraph::get_directed_out_degree(
  self : DynamicEdgeBasedGraph,
  node : @base.NodeID,
) -> Int32 {
  self.graph.get_directed_out_degree(node)
}

///|
pub fn DynamicEdgeBasedGraph::get_target(
  self : DynamicEdgeBasedGraph,
  edge : @ds.EdgeIterator,
) -> @base.NodeID {
  self.graph.get_target(edge)
}

///|
pub fn DynamicEdgeBasedGraph::set_target(
  self : DynamicEdgeBasedGraph,
  edge : @ds.EdgeIterator,
  node : @base.NodeID,
) -> Unit {
  self.graph.set_target(edge, node)
}

///|
pub fn DynamicEdgeBasedGraph::get_edge_data(
  self : DynamicEdgeBasedGraph,
  edge : @ds.EdgeIterator,
) -> EdgeBasedGraphEdgeData {
  self.graph.get_edge_data(edge)
}

///|
pub fn DynamicEdgeBasedGraph::begin_edges(
  self : DynamicEdgeBasedGraph,
  node : @base.NodeID,
) -> Int32 {
  self.graph.begin_edges(node)
}

///|
pub fn DynamicEdgeBasedGraph::end_edges(
  self : DynamicEdgeBasedGraph,
  node : @base.NodeID,
) -> Int32 {
  self.graph.end_edges(node)
}

///|
pub fn DynamicEdgeBasedGraph::get_adjacent_edge_range(
  self : DynamicEdgeBasedGraph,
  node : @base.NodeID,
) -> @ds.EdgeRange {
  self.graph.get_adjacent_edge_range(node)
}

///|
pub fn DynamicEdgeBasedGraph::insert_node(
  self : DynamicEdgeBasedGraph,
) -> @base.NodeID {
  self.graph.insert_node()
}

///|
pub fn DynamicEdgeBasedGraph::is_dummy(
  self : DynamicEdgeBasedGraph,
  edge : Int32,
) -> Bool {
  self.graph.is_dummy(edge)
}

///|
pub fn DynamicEdgeBasedGraph::make_dummy(
  self : DynamicEdgeBasedGraph,
  edge : Int32,
) -> Unit {
  self.graph.make_dummy(edge)
}

///|
pub fn DynamicEdgeBasedGraph::insert_edge(
  self : DynamicEdgeBasedGraph,
  from : @base.NodeID,
  to : @base.NodeID,
  data : EdgeBasedGraphEdgeData,
) -> @ds.EdgeIterator raise @base.Exception {
  self.graph.insert_edge(from, to, data.copy())
}

///|
pub fn DynamicEdgeBasedGraph::delete_edge(
  self : DynamicEdgeBasedGraph,
  source : @base.NodeID,
  edge : Int32,
) -> Unit {
  self.graph.delete_edge(source, edge)
}

///|
pub fn DynamicEdgeBasedGraph::delete_edges_to(
  self : DynamicEdgeBasedGraph,
  source : @base.NodeID,
  target : @base.NodeID,
) -> Int32 {
  self.graph.delete_edges_to(source, target)
}

///|
pub fn DynamicEdgeBasedGraph::find_edge(
  self : DynamicEdgeBasedGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.find_edge(from, to)
}

///|
pub fn DynamicEdgeBasedGraph::find_smallest_edge(
  self : DynamicEdgeBasedGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.find_smallest_edge(from, to)
}

///|
pub fn DynamicEdgeBasedGraph::find_edge_in_either_direction(
  self : DynamicEdgeBasedGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.find_edge_in_either_direction(from, to)
}

///|
pub fn DynamicEdgeBasedGraph::find_edge_indicate_if_reverse(
  self : DynamicEdgeBasedGraph,
  from : @base.NodeID,
  to : @base.NodeID,
) -> (@ds.EdgeIterator, Bool) {
  self.graph.find_edge_indicate_if_reverse(from, to)
}

///|
pub fn DynamicEdgeBasedGraph::filter(
  self : DynamicEdgeBasedGraph,
  keep_node : (@base.NodeID) -> Bool,
) -> DynamicEdgeBasedGraphBase {
  self.graph.filter(keep_node)
}

///|
pub fn DynamicEdgeBasedGraph::renumber(
  self : DynamicEdgeBasedGraph,
  old_to_new_node : ArrayView[@base.NodeID],
) -> Unit raise @base.Exception {
  self.graph.renumber(old_to_new_node)
}
