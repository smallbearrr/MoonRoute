// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/graph_utils.hpp

///|
pub(open) trait DirectedGraphView {
  fn number_of_nodes(Self) -> Int32
  fn begin_edges(Self, @base.NodeID) -> Int32
  fn end_edges(Self, @base.NodeID) -> Int32
  fn target(Self, EdgeIterator) -> @base.NodeID
}

///|
pub impl[EdgeData] DirectedGraphView for DynamicGraph[EdgeData] with fn number_of_nodes(
  self,
) {
  self.get_number_of_nodes()
}

///|
pub impl[EdgeData] DirectedGraphView for DynamicGraph[EdgeData] with fn begin_edges(
  self,
  node,
) {
  self.begin_edges(node)
}

///|
pub impl[EdgeData] DirectedGraphView for DynamicGraph[EdgeData] with fn end_edges(
  self,
  node,
) {
  self.end_edges(node)
}

///|
pub impl[EdgeData] DirectedGraphView for DynamicGraph[EdgeData] with fn target(
  self,
  edge,
) {
  self.get_target(edge)
}

///|
pub fn[Graph : DirectedGraphView] is_undirected_graph(graph : Graph) -> Bool {
  for source in 0..<DirectedGraphView::number_of_nodes(graph) {
    let source_id = source.to_uint()
    for
      edge in DirectedGraphView::begin_edges(graph, source_id)..<DirectedGraphView::end_edges(
        graph, source_id,
      ) {
      let target = DirectedGraphView::target(graph, edge.to_uint())
      let mut found_reverse = false
      for
        reverse in DirectedGraphView::begin_edges(graph, target)..<DirectedGraphView::end_edges(
          graph, target,
        ) {
        if DirectedGraphView::target(graph, reverse.to_uint()) == source_id {
          found_reverse = true
        }
      }
      if !found_reverse {
        return false
      }
    }
  }
  true
}

///|
pub(all) struct CompressedEdge[Data] {
  source : @base.NodeID
  target : @base.NodeID
  forward : Bool
  is_split : Bool
  backward : Bool
  data : Data
}

///|
pub(all) struct DirectedEdge[Data] {
  mut source : @base.NodeID
  mut target : @base.NodeID
  mut data : Data
  mut reversed : Bool
}

///|
pub fn[InputData, OutputData] directed_edges_from_compressed(
  input_edges : ArrayView[CompressedEdge[InputData]],
  copy_data : (CompressedEdge[InputData]) -> OutputData,
) -> Array[DirectedEdge[OutputData]] {
  let output : Array[DirectedEdge[OutputData]] = []
  for input in input_edges {
    let data = copy_data(input)
    output.push({
      source: input.source,
      target: input.target,
      data,
      reversed: false,
    })
    if !input.is_split {
      output.push({
        source: input.target,
        target: input.source,
        data,
        reversed: !input.backward,
      })
    }
  }
  output
}
