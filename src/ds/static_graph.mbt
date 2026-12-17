// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/static_graph.hpp

///|
#valtype
pub(all) struct NodeArrayEntry {
  first_edge : EdgeIterator
}

///|
pub(all) struct EdgeArrayEntry[Data] {
  target : NodeIterator
  data : Data
}

///|
pub type SortableEdgeWithData[Data] = InputEdge[Data]

///|
pub(all) struct SortableEdgeBase {
  source : NodeIterator
  target : NodeIterator
}

///|
pub type Base = SortableEdgeBase

///|
pub type UnweightedInputEdge = InputEdge[NoEdgeData]

///|
pub type UnweightedEdgeArrayEntry = EdgeArrayEntry[NoEdgeData]

///|
pub(all) enum NoEdgeData {
  NoEdgeData
}

///|
pub impl Eq for SortableEdgeBase with fn equal(self, other) {
  self.source == other.source && self.target == other.target
}

///|
pub impl Compare for SortableEdgeBase with fn compare(self, other) {
  let sources = self.source.compare(other.source)
  if sources == 0 {
    self.target.compare(other.target)
  } else {
    sources
  }
}

///|
pub impl[Data] Eq for InputEdge[Data] with fn equal(self, other) {
  self.source == other.source && self.target == other.target
}

///|
pub impl[Data] Compare for InputEdge[Data] with fn compare(self, other) {
  let sources = self.source.compare(other.source)
  if sources == 0 {
    self.target.compare(other.target)
  } else {
    sources
  }
}

///|
pub fn[Data] edge_to_entry(edge : InputEdge[Data]) -> EdgeArrayEntry[Data] {
  { target: edge.target, data: edge.data, }
}

///|
fn decode_graph_node(bytes : BytesView) -> @base.NodeID {
  let mut value = 0U
  for index, byte in bytes {
    value = value | (byte.to_uint() << (index * 8))
  }
  value
}

///|
pub(open) trait StaticGraphWeight {
  fn weight(Self) -> @base.EdgeWeight
}

///|
pub struct StaticGraph[Data] {
  pub number_of_nodes : Int32
  pub number_of_edges : Int32
  pub mut node_array : @base.VectorView[NodeArrayEntry]
  pub edge_array : @base.VectorView[EdgeArrayEntry[Data]]
}

///|
pub fn[Data] StaticGraph::empty() -> StaticGraph[Data] {
  StaticGraph::from_arrays([{ first_edge: 0, }], [])
}

///|
pub fn[Data] StaticGraph::new(
  nodes : @base.NodeID,
  edges : ArrayView[InputEdge[Data]],
) -> StaticGraph[Data] {
  StaticGraph::initialize_from_sorted_edge_range(nodes, edges)
}

///|
pub fn[Data] StaticGraph::initialize_from_sorted_edge_range(
  nodes : @base.NodeID,
  edges : ArrayView[InputEdge[Data]],
) -> StaticGraph[Data] {
  let count = nodes.reinterpret_as_int()
  let node_array : Array[NodeArrayEntry] = Array(capacity=count + 1)
  let edge_array : Array[EdgeArrayEntry[Data]] = Array(capacity=edges.length())
  let mut offset = 0
  for node in 0..<count {
    node_array.push({ first_edge: offset.reinterpret_as_uint(), })
    while offset < edges.length() &&
          edges[offset].source == node.reinterpret_as_uint() {
      edge_array.push(edge_to_entry(edges[offset]))
      offset += 1
    }
  }
  node_array.push({ first_edge: offset.reinterpret_as_uint(), })
  @base.assertion(
    offset == edges.length(),
    "edges must be grouped by source node",
  )
  StaticGraph::from_arrays(node_array, edge_array)
}

///|
pub fn[Data] StaticGraph::from_arrays(
  nodes : Array[NodeArrayEntry],
  edges : Array[EdgeArrayEntry[Data]],
) -> StaticGraph[Data] {
  StaticGraph::from_views(
    @base.VectorView::new(nodes),
    @base.VectorView::new(edges),
  )
}

///|
pub fn[Data] StaticGraph::from_views(
  nodes : @base.VectorView[NodeArrayEntry],
  edges : @base.VectorView[EdgeArrayEntry[Data]],
) -> StaticGraph[Data] {
  {
    number_of_nodes: nodes.size() - 1,
    number_of_edges: nodes.back().first_edge.reinterpret_as_int(),
    node_array: nodes,
    edge_array: edges,
  }
}

///|
pub fn[Data] StaticGraph::get_number_of_nodes(
  self : StaticGraph[Data],
) -> Int32 {
  self.number_of_nodes
}

///|
pub fn[Data] StaticGraph::get_number_of_edges(
  self : StaticGraph[Data],
) -> Int32 {
  self.number_of_edges
}

///|
pub fn[Data] StaticGraph::begin_edges(
  self : StaticGraph[Data],
  node : NodeIterator,
) -> EdgeIterator {
  self.node_array[node.reinterpret_as_int()].first_edge
}

///|
pub fn[Data] StaticGraph::end_edges(
  self : StaticGraph[Data],
  node : NodeIterator,
) -> EdgeIterator {
  self.node_array[node.reinterpret_as_int() + 1].first_edge
}

///|
pub fn[Data] StaticGraph::get_out_degree(
  self : StaticGraph[Data],
  node : NodeIterator,
) -> Int32 {
  self.get_adjacent_edge_range(node).size()
}

///|
pub fn[Data] StaticGraph::get_adjacent_edge_range(
  self : StaticGraph[Data],
  node : NodeIterator,
) -> EdgeRange {
  @base.irange(
    self.begin_edges(node).reinterpret_as_int(),
    self.end_edges(node).reinterpret_as_int(),
  )
}

///|
pub fn[Data] StaticGraph::get_target(
  self : StaticGraph[Data],
  edge : EdgeIterator,
) -> NodeIterator {
  self.edge_array[edge.reinterpret_as_int()].target
}

///|
pub fn[Data] StaticGraph::get_edge_data(
  self : StaticGraph[Data],
  edge : EdgeIterator,
) -> Data {
  self.edge_array[edge.reinterpret_as_int()].data
}

///|
pub fn[Data] StaticGraph::set_edge_data(
  self : StaticGraph[Data],
  edge : EdgeIterator,
  data : Data,
) -> Unit {
  let index = edge.reinterpret_as_int()
  self.edge_array[index] = { ..self.edge_array[index], data, }
}

///|
pub fn[Data] StaticGraph::find_edge(
  self : StaticGraph[Data],
  from : NodeIterator,
  to : NodeIterator,
) -> EdgeIterator {
  let range = self.get_adjacent_edge_range(from)
  for edge in range.begin().value()..<range.end().value() {
    if self.edge_array[edge].target == to {
      return edge.reinterpret_as_uint()
    }
  }
  @base.SPECIAL_EDGEID
}

///|
pub fn[Data : StaticGraphWeight] StaticGraph::find_smallest_edge(
  self : StaticGraph[Data],
  from : NodeIterator,
  to : NodeIterator,
  filter : (Data) -> Bool raise?,
) -> EdgeIterator raise? {
  let range = self.get_adjacent_edge_range(from)
  let mut smallest = @base.SPECIAL_EDGEID
  let mut smallest_weight = @base.invalid_edge_weight
  for edge in range.begin().value()..<range.end().value() {
    let entry = self.edge_array[edge]
    if entry.target == to {
      let weight = Data::weight(entry.data)
      if weight < smallest_weight && filter(entry.data) {
        smallest = edge.reinterpret_as_uint()
        smallest_weight = weight
      }
    }
  }
  smallest
}

///|
pub fn[Data] StaticGraph::find_edge_in_either_direction(
  self : StaticGraph[Data],
  from : NodeIterator,
  to : NodeIterator,
) -> EdgeIterator {
  self.find_edge_indicate_if_reverse(from, to).0
}

///|
pub fn[Data] StaticGraph::find_edge_indicate_if_reverse(
  self : StaticGraph[Data],
  from : NodeIterator,
  to : NodeIterator,
  reverse~ : Bool = false,
) -> (EdgeIterator, Bool) {
  let edge = self.find_edge(from, to)
  if edge != @base.SPECIAL_EDGEID {
    (edge, reverse)
  } else {
    let reversed_edge = self.find_edge(to, from)
    (reversed_edge, reverse || reversed_edge != @base.SPECIAL_EDGEID)
  }
}

///|
pub fn[Data] StaticGraph::renumber(
  self : StaticGraph[Data],
  old_to_new_node : ArrayView[NodeIterator],
) -> Unit {
  let new_to_old_node = Array::make(self.number_of_nodes, 0U)
  for old_node in 0..<self.number_of_nodes {
    new_to_old_node[old_to_new_node[old_node].reinterpret_as_int()] = old_node.reinterpret_as_uint()
  }
  let reordered_edges : Array[EdgeArrayEntry[Data]] = Array(
    capacity=self.number_of_edges,
  )
  let new_nodes : Array[NodeArrayEntry] = Array(
    capacity=self.number_of_nodes + 1,
  )
  for old_node in new_to_old_node {
    new_nodes.push({
      first_edge: reordered_edges.length().reinterpret_as_uint(),
    })
    let range = self.get_adjacent_edge_range(old_node)
    for edge in range.begin().value()..<range.end().value() {
      let entry = self.edge_array[edge]
      reordered_edges.push({
        ..entry,
        target: old_to_new_node[entry.target.reinterpret_as_int()],
      })
    }
  }
  new_nodes.push({ first_edge: reordered_edges.length().reinterpret_as_uint(), })
  self.node_array = @base.VectorView::new(new_nodes)
  for edge, entry in reordered_edges {
    self.edge_array[edge] = entry
  }
}

///|
pub fn[Data] StaticGraph::write(
  self : StaticGraph[Data],
  writer : ArchiveWriter,
  name : String,
  encode_data : (Data) -> Array[Byte],
  data_width : Int32,
) -> Unit raise {
  let nodes = name + "/node_array"
  writer.write_element_count(nodes, self.node_array.size())
  (writer.write_words32)(
    nodes,
    self.node_array.data().to_array().map(entry => entry.first_edge)[:],
  )
  let edges = name + "/edge_array"
  writer.write_element_count(edges, self.edge_array.size())
  let record_bytes = @buffer.new()
  for entry in self.edge_array.data() {
    let encoded = encode_data(entry.data)
    if encoded.length() != data_width {
      raise @base.exception("invalid static graph edge data width")
    }
    record_bytes.write_uint_le(entry.target)
    record_bytes.write_bytes(Bytes::from_array(encoded))
  }
  (writer.write_bytes)(edges, record_bytes.to_bytes())
}

///|
pub fn[Data] StaticGraph::read(
  reader : ArchiveReader,
  name : String,
  decode_data : (BytesView) -> Data raise,
  data_width : Int32,
) -> StaticGraph[Data] raise {
  let nodes = name + "/node_array"
  let offsets = (reader.read_words32)(nodes, reader.read_element_count(nodes))
  let edge_name = name + "/edge_array"
  let count = reader.read_element_count(edge_name)
  let bytes = (reader.read_bytes)(edge_name)
  let entry_width = 4 + data_width
  if data_width < 0 || bytes.length() != count * entry_width {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      edge_name + ": Datatype size does not match file size.",
    )
  }
  let edges : Array[EdgeArrayEntry[Data]] = []
  for index in 0..<count {
    let start = index * entry_width
    edges.push({
      target: decode_graph_node(bytes[start:start + 4]),
      data: decode_data(bytes[start + 4:start + entry_width]),
    })
  }
  guard offsets.last() is Some(sentinel) &&
    sentinel.to_uint64() <= edges.length().to_uint64() else {
    raise @base.exception("invalid static graph edge sentinel")
  }
  {
    number_of_nodes: offsets.length() - 1,
    number_of_edges: edges.length(),
    node_array: @base.VectorView::new(
      offsets.map(first_edge => { first_edge, }),
    ),
    edge_array: @base.VectorView::new(edges),
  }
}
