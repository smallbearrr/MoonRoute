// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/query_graph.hpp

///|
/// A query graph with its own node and edge storage.
pub struct QueryGraph {
  priv graph : @ds.StaticGraph[EdgeData]
}

///|
/// A query graph backed by shared node and edge storage.
pub struct QueryGraphView {
  priv graph : @ds.StaticGraph[EdgeData]
}

///|
pub impl @ds.StaticGraphWeight for EdgeData with fn weight(self) {
  self.weight
}

///|
pub fn QueryGraph::empty() -> QueryGraph {
  { graph: @ds.StaticGraph::empty(), }
}

///|
pub fn QueryGraph::new(
  nodes : @base.NodeID,
  edges : ArrayView[@ds.InputEdge[EdgeData]],
) -> QueryGraph {
  QueryGraph::initialize_from_sorted_edge_range(nodes, edges)
}

///|
pub fn QueryGraph::initialize_from_sorted_edge_range(
  nodes : @base.NodeID,
  edges : ArrayView[@ds.InputEdge[EdgeData]],
) -> QueryGraph {
  let graph = @ds.StaticGraph::new(nodes, edges)
  for index, edge in graph.edge_array.data() {
    graph.edge_array[index] = { ..edge, data: { ..edge.data, }, }
  }
  { graph, }
}

///|
pub fn QueryGraph::from_arrays(
  nodes : Array[@ds.NodeArrayEntry],
  edges : Array[@ds.EdgeArrayEntry[EdgeData]],
) -> QueryGraph {
  let owned_edges = edges.map(edge => { ..edge, data: { ..edge.data, }, })
  { graph: @ds.StaticGraph::from_arrays(nodes.copy(), owned_edges), }
}

///|
pub fn QueryGraphView::empty() -> QueryGraphView {
  { graph: @ds.StaticGraph::empty(), }
}

///|
/// Captures the view bounds and shares the elements within those bounds.
pub fn QueryGraphView::from_views(
  nodes : @base.VectorView[@ds.NodeArrayEntry],
  edges : @base.VectorView[@ds.EdgeArrayEntry[EdgeData]],
) -> QueryGraphView {
  { graph: @ds.StaticGraph::from_views(nodes.copy(), edges.copy()), }
}

///|
pub fn QueryGraph::get_number_of_nodes(self : Self) -> Int32 {
  self.graph.get_number_of_nodes()
}

///|
pub fn QueryGraph::get_number_of_edges(self : Self) -> Int32 {
  self.graph.get_number_of_edges()
}

///|
pub fn QueryGraph::begin_edges(
  self : Self,
  node : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.begin_edges(node)
}

///|
pub fn QueryGraph::end_edges(
  self : Self,
  node : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.end_edges(node)
}

///|
pub fn QueryGraph::get_out_degree(self : Self, node : @base.NodeID) -> Int32 {
  self.graph.get_out_degree(node)
}

///|
pub fn QueryGraph::get_adjacent_edge_range(
  self : Self,
  node : @base.NodeID,
) -> @ds.EdgeRange {
  self.graph.get_adjacent_edge_range(node)
}

///|
pub fn QueryGraph::get_target(
  self : Self,
  edge : @ds.EdgeIterator,
) -> @base.NodeID {
  self.graph.get_target(edge)
}

///|
pub fn QueryGraph::get_edge_data(
  self : Self,
  edge : @ds.EdgeIterator,
) -> EdgeData {
  self.graph.get_edge_data(edge)
}

///|
pub fn QueryGraph::set_edge_data(
  self : Self,
  edge : @ds.EdgeIterator,
  data : EdgeData,
) -> Unit {
  self.graph.set_edge_data(edge, { ..data, })
}

///|
pub fn QueryGraph::find_edge(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.find_edge(from, to)
}

///|
pub fn QueryGraph::find_smallest_edge(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
  filter : (EdgeData) -> Bool raise?,
) -> @ds.EdgeIterator raise? {
  self.graph.find_smallest_edge(from, to, filter)
}

///|
pub fn QueryGraph::find_edge_in_either_direction(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.find_edge_in_either_direction(from, to)
}

///|
pub fn QueryGraph::find_edge_indicate_if_reverse(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
  reverse~ : Bool = false,
) -> (@ds.EdgeIterator, Bool) {
  self.graph.find_edge_indicate_if_reverse(from, to, reverse~)
}

///|
pub fn QueryGraph::write(
  self : Self,
  writer : @ds.ArchiveWriter,
  name : String,
  encode_data : (EdgeData) -> Array[Byte],
  data_width : Int32,
) -> Unit raise {
  self.graph.write(writer, name, encode_data, data_width)
}

///|
pub fn QueryGraphView::get_number_of_nodes(self : Self) -> Int32 {
  self.graph.get_number_of_nodes()
}

///|
pub fn QueryGraphView::get_number_of_edges(self : Self) -> Int32 {
  self.graph.get_number_of_edges()
}

///|
pub fn QueryGraphView::begin_edges(
  self : Self,
  node : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.begin_edges(node)
}

///|
pub fn QueryGraphView::end_edges(
  self : Self,
  node : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.end_edges(node)
}

///|
pub fn QueryGraphView::get_out_degree(
  self : Self,
  node : @base.NodeID,
) -> Int32 {
  self.graph.get_out_degree(node)
}

///|
pub fn QueryGraphView::get_adjacent_edge_range(
  self : Self,
  node : @base.NodeID,
) -> @ds.EdgeRange {
  self.graph.get_adjacent_edge_range(node)
}

///|
pub fn QueryGraphView::get_target(
  self : Self,
  edge : @ds.EdgeIterator,
) -> @base.NodeID {
  self.graph.get_target(edge)
}

///|
pub fn QueryGraphView::get_edge_data(
  self : Self,
  edge : @ds.EdgeIterator,
) -> EdgeData {
  self.graph.get_edge_data(edge)
}

///|
pub fn QueryGraphView::set_edge_data(
  self : Self,
  edge : @ds.EdgeIterator,
  data : EdgeData,
) -> Unit {
  self.graph.set_edge_data(edge, { ..data, })
}

///|
pub fn QueryGraphView::find_edge(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.find_edge(from, to)
}

///|
pub fn QueryGraphView::find_smallest_edge(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
  filter : (EdgeData) -> Bool raise?,
) -> @ds.EdgeIterator raise? {
  self.graph.find_smallest_edge(from, to, filter)
}

///|
pub fn QueryGraphView::find_edge_in_either_direction(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.graph.find_edge_in_either_direction(from, to)
}

///|
pub fn QueryGraphView::find_edge_indicate_if_reverse(
  self : Self,
  from : @base.NodeID,
  to : @base.NodeID,
  reverse~ : Bool = false,
) -> (@ds.EdgeIterator, Bool) {
  self.graph.find_edge_indicate_if_reverse(from, to, reverse~)
}

///|
pub fn QueryGraphView::write(
  self : Self,
  writer : @ds.ArchiveWriter,
  name : String,
  encode_data : (EdgeData) -> Array[Byte],
  data_width : Int32,
) -> Unit raise {
  self.graph.write(writer, name, encode_data, data_width)
}

///|
pub fn QueryGraph::renumber(
  self : Self,
  old_to_new_node : ArrayView[@base.NodeID],
) -> Unit {
  self.graph.renumber(old_to_new_node)
}

///|
/// Renumbers the graph in its shared node and edge slices.
pub fn QueryGraphView::renumber(
  self : Self,
  old_to_new_node : ArrayView[@base.NodeID],
) -> Unit {
  let node_view = self.graph.node_array
  self.graph.renumber(old_to_new_node)
  // Copy the rebuilt offsets into shared storage and restore the slice.
  let renumbered_nodes = self.graph.node_array
  for index, node in renumbered_nodes.data() {
    node_view[index] = node
  }
  renumbered_nodes.swap(node_view)
}

///|
pub fn QueryGraph::read(
  reader : @ds.ArchiveReader,
  name : String,
  decode_data : (BytesView) -> EdgeData raise,
  data_width : Int32,
) -> QueryGraph raise {
  let graph = @ds.StaticGraph::read(
    reader,
    name,
    bytes => {
      let data = decode_data(bytes)
      { ..data, }
    },
    data_width,
  )
  { graph, }
}
