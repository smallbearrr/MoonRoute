// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/partition_graph.hpp

///|
pub(all) struct NodeEntryWrapper[Base] {
  pub value : Base
  mut edges_begin : Int32
  mut edges_end : Int32
  mut graph_index : Int32
}

///|
pub fn[Base] NodeEntryWrapper::new(
  edges_begin : Int32,
  edges_end : Int32,
  value : Base,
) -> NodeEntryWrapper[Base] {
  { value, edges_begin, edges_end, graph_index: -1, }
}

///|
pub type NodeT[Base] = NodeEntryWrapper[Base]

///|
pub(all) struct EdgeEntryWrapper[Base] {
  pub value : Base
  mut graph_index : Int32
}

///|
pub type EdgeT[Base] = EdgeEntryWrapper[Base]

///|
pub fn[Base] EdgeEntryWrapper::new(value : Base) -> EdgeEntryWrapper[Base] {
  { value, graph_index: -1, }
}

///|
pub(all) struct RemappableGraphNode {
  mut edges_begin : Int32
  mut edges_end : Int32
}

///|
pub(all) struct GraphConstructionWrapper[Base] {
  pub value : Base
  pub source : @base.NodeID
}

///|
pub fn[Base] GraphConstructionWrapper::new(
  source : @base.NodeID,
  value : Base,
) -> GraphConstructionWrapper[Base] {
  { value, source, }
}

///|
pub fn[Base] GraphConstructionWrapper::reduce(
  self : GraphConstructionWrapper[Base],
) -> Base {
  self.value
}

///|

///|
pub type NodeIterator = Int32

///|
pub type ConstNodeIterator = Int32

///|
pub type EdgeIterator = Int32

///|
pub type ConstEdgeIterator = Int32

///|
pub type Nodes[NodeEntry] = Array[NodeEntry]

///|
pub type Edges[EdgeEntry] = Array[EdgeEntry]

///|
pub type Begin = Int32

///|
pub type End = Int32

///|
pub type CBegin = Int32

///|
pub type CEnd = Int32

///|
pub type BeginEdgeID = Int32

///|
pub type EndEdgeID = Int32

///|
pub(open) trait GraphNodeSelector {
  fn graph_node_index(Self) -> Int32
}

///|
pub impl GraphNodeSelector for @base.NodeID with fn graph_node_index(self) {
  self.to_int()
}

///|
pub impl[Base] GraphNodeSelector for NodeT[Base] with fn graph_node_index(self) {
  self.graph_index
}

///|
pub(open) trait GraphEntryPosition {
  fn graph_entry_position(Self) -> UInt32
}

///|
pub impl[Base] GraphEntryPosition for NodeT[Base] with fn graph_entry_position(
  self,
) {
  self.graph_index.to_uint()
}

///|
pub impl[Base] GraphEntryPosition for EdgeT[Base] with fn graph_entry_position(
  self,
) {
  self.graph_index.to_uint()
}

///|

///|
pub(open) trait GraphEdgeSource {
  fn source(Self) -> @base.NodeID
}

///|
pub fn[T : GraphEdgeSource] group_edges_by_source(edges : Array[T]) -> Unit {
  edges.sort_by((lhs, rhs) => {
    GraphEdgeSource::source(lhs).compare(GraphEdgeSource::source(rhs))
  })
}

///|
pub struct RemappableGraph[NodeEntry, EdgeEntry] {
  nodes : Array[NodeEntryWrapper[NodeEntry]]
  edges : Array[EdgeT[EdgeEntry]]
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::new(
  nodes : Array[NodeEntryWrapper[NodeEntry]],
  edges : Array[EdgeT[EdgeEntry]],
) -> RemappableGraph[NodeEntry, EdgeEntry] {
  for index in 0..<nodes.length() {
    nodes[index].graph_index = index
  }
  for index in 0..<edges.length() {
    edges[index].graph_index = index
  }
  { nodes, edges, }
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::number_of_nodes(
  self : RemappableGraph[NodeEntry, EdgeEntry],
) -> Int32 {
  self.nodes.length()
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::node(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  nid : @base.NodeID,
) -> NodeEntryWrapper[NodeEntry] {
  self.nodes[nid.to_int()]
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::edge(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  eid : @base.EdgeID,
) -> EdgeT[EdgeEntry] {
  self.edges[eid.to_int()]
}

///|
pub fn[NodeEntry, EdgeEntry, Selector : GraphNodeSelector] RemappableGraph::edges(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  selector : Selector,
) -> ArrayView[EdgeT[EdgeEntry]] {
  let node = self.nodes[GraphNodeSelector::graph_node_index(selector)]
  self.edges[node.edges_begin:node.edges_end]
}

///|
pub fn[NodeEntry, EdgeEntry, Selector : GraphNodeSelector] RemappableGraph::begin_edges(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  selector : Selector,
) -> Int32 {
  self.nodes[GraphNodeSelector::graph_node_index(selector)].edges_begin
}

///|
pub fn[NodeEntry, EdgeEntry, Selector : GraphNodeSelector] RemappableGraph::end_edges(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  selector : Selector,
) -> Int32 {
  self.nodes[GraphNodeSelector::graph_node_index(selector)].edges_end
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::begin_edge_id(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  nid : @base.NodeID,
) -> @base.EdgeID {
  self.begin_edges(nid).to_uint()
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::end_edge_id(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  nid : @base.NodeID,
) -> @base.EdgeID {
  self.end_edges(nid).to_uint()
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::nodes(
  self : RemappableGraph[NodeEntry, EdgeEntry],
) -> ArrayView[NodeEntryWrapper[NodeEntry]] {
  self.nodes[:]
}

///|
pub fn[NodeEntry, EdgeEntry, Entry : GraphEntryPosition] RemappableGraph::get_id(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  entry : Entry,
) -> @base.EdgeID {
  ignore(self)
  GraphEntryPosition::graph_entry_position(entry)
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::begin(
  _self : RemappableGraph[NodeEntry, EdgeEntry],
) -> Int32 {
  0
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::end(
  self : RemappableGraph[NodeEntry, EdgeEntry],
) -> Int32 {
  self.nodes.length()
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::c_begin(
  _self : RemappableGraph[NodeEntry, EdgeEntry],
) -> Int32 {
  0
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::c_end(
  self : RemappableGraph[NodeEntry, EdgeEntry],
) -> Int32 {
  self.nodes.length()
}

///|
pub fn[NodeEntry, EdgeEntry] RemappableGraph::remove_edges(
  self : RemappableGraph[NodeEntry, EdgeEntry],
  node : NodeEntryWrapper[NodeEntry],
  remove : (EdgeT[EdgeEntry]) -> Bool,
) -> Int32 {
  let first = node.edges_begin
  let last = node.edges_end
  let retained = []
  let removed = []
  for index in first..<last {
    let edge = self.edges[index]
    if remove(edge) {
      removed.push(edge)
    } else {
      retained.push(edge)
    }
  }
  for i in 0..<retained.length() {
    self.edges[first + i] = retained[i]
  }
  for i in 0..<removed.length() {
    self.edges[first + retained.length() + i] = removed[i]
  }
  node.edges_end = first + retained.length()
  node.edges_end
}
