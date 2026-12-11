// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/partitioner/multi_level_graph.hpp

///|
pub type SuperT[Data] = @ds.StaticGraph[Data]

///|
pub type EdgeOffset = Byte

///|
pub struct MultiLevelGraph[Data] {
  mut super_graph : SuperT[Data]
  mut node_to_edge_offset : @base.VectorView[EdgeOffset]
  mut connectivity_checksum : UInt32
}

///|
pub type MultiLevelEdgeBasedGraph = MultiLevelGraph[EdgeBasedGraphEdgeData]

///|
pub fn[Data] MultiLevelGraph::empty() -> MultiLevelGraph[Data] {
  {
    super_graph: @ds.StaticGraph::empty(),
    node_to_edge_offset: @base.VectorView::new([0]),
    connectivity_checksum: 0,
  }
}

///|
pub fn[Data] MultiLevelGraph::from_arrays(
  nodes : Array[@ds.NodeArrayEntry],
  edges : Array[@ds.EdgeArrayEntry[Data]],
  offsets : Array[EdgeOffset],
) -> MultiLevelGraph[Data] {
  {
    super_graph: @ds.StaticGraph::from_arrays(nodes, edges),
    node_to_edge_offset: @base.VectorView::new(offsets),
    connectivity_checksum: 0,
  }
}

///|
pub fn[Data] MultiLevelGraph::new(
  partition : MultiLevelPartition,
  num_nodes : UInt32,
  edges : ArrayView[@ds.InputEdge[Data]],
) -> MultiLevelGraph[Data] {
  let highest_levels = edges.map(edge => {
    partition.get_highest_different_level(edge.source, edge.target)
  })
  let permutation = Array::makei(edges.length(), index => index)
  permutation
  .mut_view()
  .sort_by((left, right) => {
    let left_edge = edges[left]
    let right_edge = edges[right]
    if left_edge.source != right_edge.source {
      left_edge.source.compare(right_edge.source)
    } else if highest_levels[left] != highest_levels[right] {
      highest_levels[left].compare(highest_levels[right])
    } else {
      left_edge.target.compare(right_edge.target)
    }
  })
  let sorted_edges = permutation.map(index => edges[index])
  let graph = @ds.StaticGraph::initialize_from_sorted_edge_range(
    num_nodes,
    sorted_edges[:],
  )
  let mut max_border_node_id = 0U
  for index in 0..<edges.length() {
    if highest_levels[index] > 0 {
      max_border_node_id = max_border_node_id.max(
        edges[index].source.max(edges[index].target),
      )
    }
  }
  let num_levels = partition.get_number_of_levels()
  let offsets : Array[Byte] = Array::make(
    num_levels.to_int() * (max_border_node_id.to_int() + 1) + 1,
    0,
  )
  let mut index = 0
  for node in 0U..<=max_border_node_id {
    let level_begin_index = index
    for level in 0..<num_levels.to_int() {
      offsets[node.reinterpret_as_int() * num_levels.to_int() + level] = (index -
        level_begin_index)
        .reinterpret_as_uint()
        .to_byte()
      while index < permutation.length() &&
            edges[permutation[index]].source == node &&
            highest_levels[permutation[index]] == level.to_byte() {
        index += 1
      }
    }
  }
  offsets[num_levels.to_int() * (max_border_node_id.reinterpret_as_int() + 1)] = num_levels
  {
    super_graph: graph,
    node_to_edge_offset: @base.VectorView::new(offsets),
    connectivity_checksum: 0,
  }
}

///|
pub fn[Data] MultiLevelGraph::get_number_of_nodes(
  self : MultiLevelGraph[Data],
) -> Int32 {
  self.super_graph.get_number_of_nodes()
}

///|
pub fn[Data] MultiLevelGraph::get_number_of_edges(
  self : MultiLevelGraph[Data],
) -> Int32 {
  self.super_graph.get_number_of_edges()
}

///|
pub fn[Data] MultiLevelGraph::get_adjacent_edge_range(
  self : MultiLevelGraph[Data],
  node : @base.NodeID,
) -> @ds.EdgeRange {
  self.super_graph.get_adjacent_edge_range(node)
}

///|
pub fn[Data] MultiLevelGraph::begin_edges(
  self : MultiLevelGraph[Data],
  node : @base.NodeID,
) -> @ds.EdgeIterator {
  self.super_graph.begin_edges(node)
}

///|
pub fn[Data] MultiLevelGraph::end_edges(
  self : MultiLevelGraph[Data],
  node : @base.NodeID,
) -> @ds.EdgeIterator {
  self.super_graph.end_edges(node)
}

///|
pub fn[Data] MultiLevelGraph::get_target(
  self : MultiLevelGraph[Data],
  edge : @ds.EdgeIterator,
) -> @base.NodeID {
  self.super_graph.get_target(edge)
}

///|
pub fn[Data] MultiLevelGraph::get_edge_data(
  self : MultiLevelGraph[Data],
  edge : @ds.EdgeIterator,
) -> Data {
  self.super_graph.get_edge_data(edge)
}

///|
pub fn[Data] MultiLevelGraph::find_edge(
  self : MultiLevelGraph[Data],
  from : @base.NodeID,
  to : @base.NodeID,
) -> @ds.EdgeIterator {
  self.super_graph.find_edge(from, to)
}

///|
pub fn[Data] MultiLevelGraph::begin_border_edges(
  self : MultiLevelGraph[Data],
  level : @base.LevelID,
  node : @base.NodeID,
) -> @ds.EdgeIterator {
  let index = node.to_uint64() * self.get_number_of_levels().to_uint64()
  if index >= (self.node_to_edge_offset.size() - 1).to_uint64() {
    if level == 0 {
      self.begin_edges(node)
    } else {
      self.end_edges(node)
    }
  } else {
    let offset_index = (index + level.to_uint64()).to_int()
    self.begin_edges(node) + self.node_to_edge_offset[offset_index].to_uint()
  }
}

///|
pub fn[Data] MultiLevelGraph::get_border_edge_range(
  self : MultiLevelGraph[Data],
  level : @base.LevelID,
  node : @base.NodeID,
) -> @ds.EdgeRange {
  @base.irange(
    self.begin_border_edges(level, node).reinterpret_as_int(),
    self.end_edges(node).reinterpret_as_int(),
  )
}

///|
pub fn[Data] MultiLevelGraph::get_internal_edge_range(
  self : MultiLevelGraph[Data],
  level : @base.LevelID,
  node : @base.NodeID,
) -> @ds.EdgeRange {
  @base.irange(
    self.begin_edges(node).reinterpret_as_int(),
    self.begin_border_edges(level, node).reinterpret_as_int(),
  )
}

///|
pub fn[Data] MultiLevelGraph::get_number_of_levels(
  self : MultiLevelGraph[Data],
) -> @base.LevelID {
  self.node_to_edge_offset.back()
}

///|
pub fn[Data] MultiLevelGraph::get_max_border_node_id(
  self : MultiLevelGraph[Data],
) -> @base.NodeID {
  let num_levels = self.get_number_of_levels().to_int()
  ((self.node_to_edge_offset.size() - 1) / num_levels - 1).reinterpret_as_uint()
}

///|
pub fn[Data] MultiLevelGraph::data(
  self : MultiLevelGraph[Data],
) -> (
  @base.VectorView[@ds.NodeArrayEntry],
  @base.VectorView[@ds.EdgeArrayEntry[Data]],
  @base.VectorView[EdgeOffset],
  UInt32,
) {
  (
    self.super_graph.node_array,
    self.super_graph.edge_array,
    self.node_to_edge_offset,
    self.connectivity_checksum,
  )
}

///|
pub fn[Data] MultiLevelGraph::write(
  self : MultiLevelGraph[Data],
  writer : @ds.ArchiveWriter,
  name : String,
  encode_data : (Data) -> Array[Byte],
  data_width : Int32,
) -> Unit raise {
  self.super_graph.write(writer, name, encode_data, data_width)
  let offsets_name = name + "/node_to_edge_offset"
  (writer.write_words64)(offsets_name + ".meta", [
    self.node_to_edge_offset.size().to_uint64(),
  ])
  (writer.write_bytes)(
    offsets_name,
    Bytes::from_array(self.node_to_edge_offset.data().to_array()),
  )
}

///|
pub fn[Data] MultiLevelGraph::read(
  reader : @ds.ArchiveReader,
  name : String,
  decode_data : (BytesView) -> Data raise,
  data_width : Int32,
) -> MultiLevelGraph[Data] raise {
  let super_graph = @ds.StaticGraph::read(reader, name, decode_data, data_width)
  let offsets_name = name + "/node_to_edge_offset"
  let count_words = (reader.read_words64)(offsets_name + ".meta", 1)
  guard count_words[0] <= 2147483647UL else {
    raise @base.exception("archive element count exceeds array capacity")
  }
  let offsets = (reader.read_bytes)(offsets_name).to_array()
  if offsets.length() != count_words[0].to_int() {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      offsets_name + ": Datatype size does not match file size.",
    )
  }
  {
    super_graph,
    node_to_edge_offset: @base.VectorView::new(offsets),
    connectivity_checksum: 0,
  }
}
