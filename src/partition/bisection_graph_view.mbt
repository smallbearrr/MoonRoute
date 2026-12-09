// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/bisection_graph_view.hpp, src/partitioner/bisection_graph_view.cpp

///|
pub struct BisectionGraphView {
  priv graph : BisectionGraph
  priv first : ConstNodeIterator
  priv last : ConstNodeIterator
}

///|
pub fn BisectionGraphView::new(graph : BisectionGraph) -> BisectionGraphView {
  BisectionGraphView::new_range(graph, graph.c_begin(), graph.c_end())
}

///|
pub fn BisectionGraphView::new_range(
  graph : BisectionGraph,
  begin : ConstNodeIterator,
  end : ConstNodeIterator,
) -> BisectionGraphView {
  { graph, first: begin, last: end, }
}

///|
/// The endpoints are positions in the underlying graph.
pub fn BisectionGraphView::from_view(
  view : BisectionGraphView,
  begin : ConstNodeIterator,
  end : ConstNodeIterator,
) -> BisectionGraphView {
  BisectionGraphView::new_range(view.graph, begin, end)
}

///|
pub fn BisectionGraphView::number_of_nodes(self : BisectionGraphView) -> Int32 {
  self.last - self.first
}

///|
pub fn BisectionGraphView::begin(
  self : BisectionGraphView,
) -> ConstNodeIterator {
  self.first
}

///|
pub fn BisectionGraphView::end(self : BisectionGraphView) -> ConstNodeIterator {
  self.last
}

///|
pub fn BisectionGraphView::nodes(
  self : BisectionGraphView,
) -> ArrayView[BisectionGraphNode] {
  self.graph.nodes()[self.first:self.last]
}

///|
pub fn BisectionGraphView::get_id(
  self : BisectionGraphView,
  node : BisectionGraphNode,
) -> @base.NodeID {
  let index = node.graph_index - self.first
  if index < 0 ||
    index >= self.number_of_nodes() ||
    !physical_equal(node, self.node(index.reinterpret_as_uint())) {
    abort("Node outside graph view")
  }
  index.reinterpret_as_uint()
}

///|
pub fn BisectionGraphView::node(
  self : BisectionGraphView,
  nid : @base.NodeID,
) -> BisectionGraphNode {
  self.graph.node(self.first.reinterpret_as_uint() + nid)
}

///|
pub fn BisectionGraphView::edge(
  self : BisectionGraphView,
  eid : @base.EdgeID,
) -> EdgeT[BisectionEdge] {
  self.graph.edge(eid)
}

///|
pub fn BisectionGraphView::edges(
  self : BisectionGraphView,
  nid : @base.NodeID,
) -> ArrayView[EdgeT[BisectionEdge]] {
  self.edges_of_node(self.node(nid))
}

///|
pub fn BisectionGraphView::edges_of_node(
  self : BisectionGraphView,
  node : BisectionGraphNode,
) -> ArrayView[EdgeT[BisectionEdge]] {
  self.graph.edges[node.edges_begin:node.edges_end]
}

///|
pub fn BisectionGraphView::begin_edges(
  self : BisectionGraphView,
  nid : @base.NodeID,
) -> ConstEdgeIterator {
  self.node(nid).edges_begin
}

///|
pub fn BisectionGraphView::end_edges(
  self : BisectionGraphView,
  nid : @base.NodeID,
) -> ConstEdgeIterator {
  self.node(nid).edges_end
}
