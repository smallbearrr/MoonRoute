// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/bisection_graph.hpp

///|
pub(all) struct BisectionNode {
  coordinate : @geo.Coordinate
  original_id : @base.NodeID
}

///|
pub fn BisectionNode::new(
  coordinate~ : @geo.Coordinate = @geo.Coordinate::from_floating(
    @geo.FloatLongitude(0.0),
    @geo.FloatLatitude(0.0),
  ),
  original_id~ : @base.NodeID = @base.SPECIAL_NODEID,
) -> BisectionNode {
  { coordinate, original_id, }
}

///|
pub(all) struct BisectionEdge {
  target : @base.NodeID
}

///|
pub fn BisectionEdge::new(
  target~ : @base.NodeID = @base.SPECIAL_NODEID,
) -> BisectionEdge {
  { target, }
}

///|
pub type BisectionGraphNode = NodeEntryWrapper[BisectionNode]

///|
pub type BisectionInputEdge = GraphConstructionWrapper[BisectionEdge]

///|
pub type BisectionGraph = RemappableGraph[BisectionNode, BisectionEdge]

///|
pub(open) trait BisectionSourceAndTarget {
  fn source(Self) -> @base.NodeID
  fn target(Self) -> @base.NodeID
}

///|
pub impl BisectionSourceAndTarget for BisectionInputEdge with fn source(self) {
  self.source
}

///|
pub impl BisectionSourceAndTarget for BisectionInputEdge with fn target(self) {
  self.value.target
}

///|
pub fn[T : BisectionSourceAndTarget] adapt_to_bisection_edge(
  edges : Array[T],
) -> Array[BisectionInputEdge] {
  edges.map(edge => {
    GraphConstructionWrapper::new(
      BisectionSourceAndTarget::source(edge),
      BisectionEdge::new(target=BisectionSourceAndTarget::target(edge)),
    )
  })
}

///|
pub fn make_bisection_graph(
  coordinates : Array[@geo.Coordinate],
  edges : Array[BisectionInputEdge],
) -> BisectionGraph {
  let result_edges : Array[EdgeT[BisectionEdge]] = []
  let result_nodes : Array[BisectionGraphNode] = []
  let mut edge_index = 0
  for node_id in 0..<coordinates.length() {
    let range_begin = edge_index
    while edge_index < edges.length() &&
          edges[edge_index].source.to_int() == node_id {
      result_edges.push(EdgeT::new(edges[edge_index].reduce()))
      edge_index += 1
    }
    result_nodes.push(
      NodeEntryWrapper::new(
        range_begin,
        edge_index,
        BisectionNode::new(
          coordinate=coordinates[node_id],
          original_id=node_id.to_uint(),
        ),
      ),
    )
  }
  RemappableGraph::new(result_nodes, result_edges)
}
