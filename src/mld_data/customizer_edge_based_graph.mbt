// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/edge_based_graph.hpp

///|
pub type NodeArrayEntry = @ds.NodeArrayEntry

///|
pub type EdgeArrayEntry[Data] = @ds.EdgeArrayEntry[Data]

///|
pub struct CustomizerMultiLevelGraph {
  mut graph : MultiLevelGraph[EdgeBasedGraphEdgeData]
  mut node_weights : @base.VectorView[@base.EdgeWeight]
  mut node_durations : @base.VectorView[@base.EdgeDuration]
  mut node_distances : @base.VectorView[@base.EdgeDistance]
  mut is_forward_edge : @base.VectorView[Bool]
  mut is_backward_edge : @base.VectorView[Bool]
}

///|
pub type MultiLevelEdgeBasedGraphView = CustomizerMultiLevelGraph

///|
pub fn CustomizerMultiLevelGraph::new(
  graph : MultiLevelGraph[EdgeBasedGraphEdgeData],
  node_weights : @base.VectorView[@base.EdgeWeight],
  node_durations : @base.VectorView[@base.EdgeDuration],
  node_distances : @base.VectorView[@base.EdgeDistance],
) -> CustomizerMultiLevelGraph {
  CustomizerMultiLevelGraph::from_partitioner_graph(
    graph, node_weights, node_durations, node_distances,
  )
}

///|
pub fn CustomizerMultiLevelGraph::from_arrays(
  node_array : @base.VectorView[NodeArrayEntry],
  edge_array : @base.VectorView[EdgeArrayEntry[EdgeBasedGraphEdgeData]],
  node_to_edge_offset : @base.VectorView[EdgeOffset],
  node_weights : @base.VectorView[@base.EdgeWeight],
  node_durations : @base.VectorView[@base.EdgeDuration],
  node_distances : @base.VectorView[@base.EdgeDistance],
  is_forward_edge : @base.VectorView[Bool],
  is_backward_edge : @base.VectorView[Bool],
) -> CustomizerMultiLevelGraph {
  let graph = MultiLevelGraph::from_arrays(
    node_array.data().to_array(),
    edge_array.data().to_array(),
    node_to_edge_offset.data().to_array(),
  )
  {
    graph,
    node_weights,
    node_durations,
    node_distances,
    is_forward_edge,
    is_backward_edge,
  }
}

///|
pub fn CustomizerMultiLevelGraph::from_partitioner_graph(
  graph : MultiLevelGraph[EdgeBasedGraphEdgeData],
  node_weights : @base.VectorView[@base.EdgeWeight],
  node_durations : @base.VectorView[@base.EdgeDuration],
  node_distances : @base.VectorView[@base.EdgeDistance],
) -> CustomizerMultiLevelGraph {
  let (nodes, partitioner_edges, offsets, _) = graph.data()
  let forward : Array[Bool] = []
  let backward : Array[Bool] = []
  let edges = partitioner_edges
    .data()
    .map(entry => {
      forward.push(entry.data.base.forward)
      backward.push(entry.data.base.backward)
      @ds.EdgeArrayEntry::{
        target: entry.target,
        data: EdgeBasedGraphEdgeData::with_values(
          entry.data.base.turn_id,
          @base.to_alias(0),
          @base.to_alias(0.0F),
          @base.to_alias(0),
          false,
          false,
        ),
      }
    })
  CustomizerMultiLevelGraph::from_arrays(
    nodes,
    @base.VectorView::new(edges),
    offsets,
    node_weights,
    node_durations,
    node_distances,
    @base.VectorView::new(forward),
    @base.VectorView::new(backward),
  )
}

///|
pub fn CustomizerMultiLevelGraph::get_node_weight(
  self : CustomizerMultiLevelGraph,
  node : @base.NodeID,
) -> @base.EdgeWeight {
  self.node_weights[node.reinterpret_as_int()]
}

///|
pub fn CustomizerMultiLevelGraph::get_node_duration(
  self : CustomizerMultiLevelGraph,
  node : @base.NodeID,
) -> @base.EdgeDuration {
  self.node_durations[node.reinterpret_as_int()]
}

///|
pub fn CustomizerMultiLevelGraph::get_node_distance(
  self : CustomizerMultiLevelGraph,
  node : @base.NodeID,
) -> @base.EdgeDistance {
  self.node_distances[node.reinterpret_as_int()]
}

///|
pub fn CustomizerMultiLevelGraph::is_forward_edge(
  self : CustomizerMultiLevelGraph,
  edge : @base.EdgeID,
) -> Bool {
  self.is_forward_edge[edge.reinterpret_as_int()]
}

///|
pub fn CustomizerMultiLevelGraph::is_backward_edge(
  self : CustomizerMultiLevelGraph,
  edge : @base.EdgeID,
) -> Bool {
  self.is_backward_edge[edge.reinterpret_as_int()]
}

///|
pub fn CustomizerMultiLevelGraph::graph(
  self : CustomizerMultiLevelGraph,
) -> MultiLevelGraph[EdgeBasedGraphEdgeData] {
  self.graph
}

///|
fn[T : @io.Bytewise] read_customizer_vector(
  reader : @io.TarFileReader,
  name : String,
) -> Array[T] raise {
  let count = reader.read_element_count64(name)
  guard count <= 2147483647UL else {
    raise @base.exception("graph vector exceeds array capacity")
  }
  reader.read_into(name, count=count.to_int())
}

///|
fn read_customizer_weights(
  reader : @io.TarFileReader,
  name : String,
) -> Array[@base.EdgeWeight] raise {
  let values : Array[Int32] = read_customizer_vector(reader, name)
  values.map(value => @base.to_alias(value))
}

///|
fn read_customizer_durations(
  reader : @io.TarFileReader,
  name : String,
) -> Array[@base.EdgeDuration] raise {
  let values : Array[Int32] = read_customizer_vector(reader, name)
  values.map(value => @base.to_alias(value))
}

///|
fn read_customizer_distances(
  reader : @io.TarFileReader,
  name : String,
) -> Array[@base.EdgeDistance] raise {
  let values : Array[Float] = read_customizer_vector(reader, name)
  values.map(value => @base.to_alias(value))
}

///|
fn read_customizer_bool_vector(
  reader : @io.TarFileReader,
  name : String,
) -> Array[Bool] raise {
  let count = reader.read_element_count64(name)
  guard count <= 2147483647UL else {
    raise @base.exception("graph vector exceeds array capacity")
  }
  let length = count.to_int()
  let block_count = ((count + 63UL) / 64UL).to_int()
  let blocks : Array[UInt64] = reader.read_into(name, count=block_count)
  let values = Array::make(length, false)
  for block_index, block in blocks {
    let base_index = block_index * 64
    let remaining = length - base_index
    let bit_count = if remaining < 64 { remaining } else { 64 }
    @io.unpack_bits(values, base_index, bit_count, block)
  }
  values
}

///|
fn write_customizer_bool_vector(
  writer : @io.TarFileWriter,
  name : String,
  values : ArrayView[Bool],
) -> Unit raise {
  writer.write_element_count64(name, values.length().to_uint64())
  let block_count = ((values.length().to_uint64() + 63UL) / 64UL).to_int()
  let blocks = Array::makei(block_count, block_index => {
    let base_index = block_index * 64
    let remaining = values.length() - base_index
    let bit_count = if remaining < 64 { remaining } else { 64 }
    @io.pack_bits(values, base_index, bit_count)
  })
  writer.write_from(name, blocks[:])
}

///|
pub impl PartitionerSerialization for CustomizerMultiLevelGraph with fn read_archive(
  self,
  reader,
  name,
) {
  let node_words : Array[UInt32] = read_customizer_vector(
    reader,
    name + "/node_array",
  )
  let nodes = node_words.map(first_edge => @ds.NodeArrayEntry::{ first_edge, })
  let edge_count = reader.read_element_count64(name + "/edge_array")
  guard edge_count <= 268435455UL else {
    raise @base.exception("graph edge array exceeds array capacity")
  }
  let edge_bytes = reader.read_entry_bytes(name + "/edge_array")
  guard edge_bytes.length() == edge_count.to_int() * 8 else {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      name + "/edge_array: Datatype size does not match file size.",
    )
  }
  let edges : Array[EdgeArrayEntry[EdgeBasedGraphEdgeData]] = Array::makei(
    edge_count.to_int(),
    index => {
      let start = index * 8
      let target = edge_bytes.unsafe_read_uint32_le(start)
      let turn_id = edge_bytes.unsafe_read_uint32_le(start + 4)
      @ds.EdgeArrayEntry::{
        target,
        data: EdgeBasedGraphEdgeData::with_values(
          turn_id,
          @base.to_alias(0),
          @base.to_alias(0.0F),
          @base.to_alias(0),
          false,
          false,
        ),
      }
    },
  )
  let offsets : Array[EdgeOffset] = read_customizer_vector(
    reader,
    name + "/node_to_edge_offset",
  )
  let weights = read_customizer_weights(reader, name + "/node_weights")
  let durations = read_customizer_durations(reader, name + "/node_durations")
  let distances = read_customizer_distances(reader, name + "/node_distances")
  let forward = read_customizer_bool_vector(reader, name + "/is_forward_edge")
  let backward = read_customizer_bool_vector(reader, name + "/is_backward_edge")
  self.graph = MultiLevelGraph::from_arrays(nodes, edges, offsets)
  self.node_weights = @base.VectorView::new(weights)
  self.node_durations = @base.VectorView::new(durations)
  self.node_distances = @base.VectorView::new(distances)
  self.is_forward_edge = @base.VectorView::new(forward)
  self.is_backward_edge = @base.VectorView::new(backward)
}

///|
pub impl PartitionerSerialization for CustomizerMultiLevelGraph with fn write_archive(
  self,
  writer,
  name,
) {
  let (nodes, edges, offsets, _) = self.graph.data()
  writer.write_element_count64(name + "/node_array", nodes.size().to_uint64())
  writer.write_from(
    name + "/node_array",
    nodes.data().map(entry => entry.first_edge)[:],
  )
  writer.write_element_count64(
    name + "/node_weights",
    self.node_weights.size().to_uint64(),
  )
  writer.write_from(
    name + "/node_weights",
    self.node_weights.data().map(@base.from_alias)[:],
  )
  writer.write_element_count64(
    name + "/node_durations",
    self.node_durations.size().to_uint64(),
  )
  writer.write_from(
    name + "/node_durations",
    self.node_durations.data().map(@base.from_alias)[:],
  )
  writer.write_element_count64(
    name + "/node_distances",
    self.node_distances.size().to_uint64(),
  )
  writer.write_from(
    name + "/node_distances",
    self.node_distances.data().map(@base.from_alias)[:],
  )
  writer.write_element_count64(name + "/edge_array", edges.size().to_uint64())
  let edge_words : Array[UInt32] = []
  for entry in edges.data() {
    edge_words.push(entry.target)
    edge_words.push(entry.data.base.turn_id)
  }
  writer.write_from(name + "/edge_array", edge_words[:])
  write_customizer_bool_vector(
    writer,
    name + "/is_forward_edge",
    self.is_forward_edge.data(),
  )
  write_customizer_bool_vector(
    writer,
    name + "/is_backward_edge",
    self.is_backward_edge.data(),
  )
  writer.write_element_count64(
    name + "/node_to_edge_offset",
    offsets.size().to_uint64(),
  )
  writer.write_from(name + "/node_to_edge_offset", offsets.data())
}
