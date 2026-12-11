// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/customizer/serialization.hpp

///|
pub trait CellMetricSerialization {
  fn empty() -> Self
  fn weights(Self) -> @base.VectorView[@base.EdgeWeight]
  fn durations(Self) -> @base.VectorView[@base.EdgeDuration]
  fn distances(Self) -> @base.VectorView[@base.EdgeDistance]
  fn load_weights(Self, Array[@base.EdgeWeight]) -> Unit raise @base.Exception
  fn load_durations(Self, Array[@base.EdgeDuration]) -> Unit raise @base.Exception
  fn load_distances(Self, Array[@base.EdgeDistance]) -> Unit raise @base.Exception
}

///|
pub impl CellMetricSerialization for CellMetricImpl with fn empty() {
  CellMetricImpl::new()
}

///|
pub impl CellMetricSerialization for CellMetricView with fn empty() {
  CellMetricView::new(
    @base.VectorView::new([]),
    @base.VectorView::new([]),
    @base.VectorView::new([]),
  )
}

///|
pub impl CellMetricSerialization for CellMetricImpl with fn weights(self) {
  self.weights()
}

///|
pub impl CellMetricSerialization for CellMetricImpl with fn durations(self) {
  self.durations()
}

///|
pub impl CellMetricSerialization for CellMetricImpl with fn distances(self) {
  self.distances()
}

///|
pub impl CellMetricSerialization for CellMetricView with fn weights(self) {
  self.weights
}

///|
pub impl CellMetricSerialization for CellMetricView with fn durations(self) {
  self.durations
}

///|
pub impl CellMetricSerialization for CellMetricView with fn distances(self) {
  self.distances
}

///|
pub impl CellMetricSerialization for CellMetricImpl with fn load_weights(
  self,
  values,
) {
  self.weights_storage = values
  self.weights.reset_all(values, values.length())
}

///|
pub impl CellMetricSerialization for CellMetricImpl with fn load_durations(
  self,
  values,
) {
  self.durations_storage = values
  self.durations.reset_all(values, values.length())
}

///|
pub impl CellMetricSerialization for CellMetricImpl with fn load_distances(
  self,
  values,
) {
  self.distances_storage = values
  self.distances.reset_all(values, values.length())
}

///|
pub impl CellMetricSerialization for CellMetricView with fn load_weights(
  self,
  values,
) {
  self.weights.resize(values.length())
  for index, value in values {
    self.weights[index] = value
  }
}

///|
pub impl CellMetricSerialization for CellMetricView with fn load_durations(
  self,
  values,
) {
  self.durations.resize(values.length())
  for index, value in values {
    self.durations[index] = value
  }
}

///|
pub impl CellMetricSerialization for CellMetricView with fn load_distances(
  self,
  values,
) {
  self.distances.resize(values.length())
  for index, value in values {
    self.distances[index] = value
  }
}

///|
pub impl PartitionerSerialization for CellMetricImpl with fn read_archive(
  self,
  reader,
  name,
) {
  read_cell_metric(reader, name, self)
}

///|
pub impl PartitionerSerialization for CellMetricView with fn read_archive(
  self,
  reader,
  name,
) {
  read_cell_metric(reader, name, self)
}

///|
pub impl PartitionerSerialization for CellMetricImpl with fn write_archive(
  self,
  writer,
  name,
) {
  write_cell_metric(writer, name, self)
}

///|
pub impl PartitionerSerialization for CellMetricView with fn write_archive(
  self,
  writer,
  name,
) {
  write_cell_metric(writer, name, self)
}

///|
pub impl PartitionerSerialization for MultiLevelEdgeBasedGraph with fn read_archive(
  self,
  reader,
  name,
) {
  let node_words : Array[UInt32] = read_serialized_values(
    reader,
    name + "/node_array",
  )
  let nodes = node_words.map(first_edge => @ds.NodeArrayEntry::{ first_edge, })
  let targets : Array[UInt32] = read_serialized_values(
    reader,
    name + "/edge_target",
  )
  let turn_ids : Array[UInt32] = read_serialized_values(
    reader,
    name + "/edge_turn_id",
  )
  let weights : Array[Int32] = read_serialized_values(
    reader,
    name + "/edge_weight",
  )
  let distances : Array[Float] = read_serialized_values(
    reader,
    name + "/edge_distance",
  )
  let durations : Array[Int32] = read_serialized_values(
    reader,
    name + "/edge_duration",
  )
  let flags : Array[Byte] = read_serialized_values(reader, name + "/edge_flags")
  let count = targets.length()
  guard turn_ids.length() == count &&
    weights.length() == count &&
    distances.length() == count &&
    durations.length() == count &&
    flags.length() == count else {
    raise @base.exception("inconsistent multilevel graph arrays")
  }
  let edges = Array::makei(count, index => @ds.EdgeArrayEntry::{
    target: targets[index],
    data: EdgeBasedGraphEdgeData::with_values(
      turn_ids[index],
      @base.to_alias(weights[index]),
      @base.to_alias(distances[index]),
      @base.to_alias(durations[index]),
      (flags[index] & 1) != 0,
      (flags[index] & 2) != 0,
    ),
  })
  let offsets : Array[EdgeOffset] = read_serialized_values(
    reader,
    name + "/node_to_edge_offset",
  )
  self.super_graph = @ds.StaticGraph::from_arrays(nodes, edges)
  self.node_to_edge_offset = @base.VectorView::new(offsets)
  self.connectivity_checksum = 0U
}

///|
pub impl PartitionerSerialization for MultiLevelEdgeBasedGraph with fn write_archive(
  self,
  writer,
  name,
) {
  let (nodes, edges, offsets, _) = self.data()
  @io.write_tar_array(
    writer,
    name + "/node_array",
    nodes.data().map(node => node.first_edge),
  )
  @io.write_tar_array(
    writer,
    name + "/edge_target",
    edges.data().map(edge => edge.target),
  )
  @io.write_tar_array(
    writer,
    name + "/edge_turn_id",
    edges.data().map(edge => edge.data.base.turn_id),
  )
  @io.write_tar_array(
    writer,
    name + "/edge_weight",
    edges.data().map(edge => @base.from_alias(edge.data.base.weight)),
  )
  @io.write_tar_array(
    writer,
    name + "/edge_distance",
    edges.data().map(edge => @base.from_alias(edge.data.base.distance)),
  )
  @io.write_tar_array(
    writer,
    name + "/edge_duration",
    edges.data().map(edge => @base.from_alias(edge.data.base.duration)),
  )
  @io.write_tar_array(
    writer,
    name + "/edge_flags",
    edges
    .data()
    .map(edge => {
      (if edge.data.base.forward { 1 } else { 0 }) |
      (if edge.data.base.backward { 2 } else { 0 })
    }),
  )
  @io.write_tar_array(
    writer,
    name + "/node_to_edge_offset",
    offsets.data().to_owned(),
  )
}

///|
fn[T : @io.Bytewise] read_serialized_values(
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
pub fn[T : CellMetricSerialization] read_cell_metric(
  reader : @io.TarFileReader,
  name : String,
  metric : T,
) -> Unit raise {
  CellMetricSerialization::load_weights(
    metric,
    read_metric_vector(reader, name + "/weights", value => @base.to_alias(value)),
  )
  CellMetricSerialization::load_durations(
    metric,
    read_metric_vector(reader, name + "/durations", value => {
      @base.to_alias(value)
    }),
  )
  CellMetricSerialization::load_distances(
    metric,
    read_metric_vector(reader, name + "/distances", value => {
      @base.to_alias(value)
    }),
  )
}

///|
pub fn[T : CellMetricSerialization] write_cell_metric(
  writer : @io.TarFileWriter,
  name : String,
  metric : T,
) -> Unit raise {
  write_metric_vector(
    writer,
    name + "/weights",
    CellMetricSerialization::weights(metric),
  )
  write_metric_vector(
    writer,
    name + "/durations",
    CellMetricSerialization::durations(metric),
  )
  write_metric_vector(
    writer,
    name + "/distances",
    CellMetricSerialization::distances(metric),
  )
}

///|
fn[T, Raw : @io.Bytewise] read_metric_vector(
  reader : @io.TarFileReader,
  name : String,
  from_raw : (Raw) -> T,
) -> Array[T] raise {
  let count = reader.read_element_count64(name)
  guard count <= 2147483647UL else {
    raise @base.exception("vector exceeds array capacity")
  }
  let decoded : Array[Raw] = reader.read_into(name, count=count.to_int())
  decoded.map(from_raw)
}

///|
fn[Raw : @io.Bytewise, Tag] write_metric_vector(
  writer : @io.TarFileWriter,
  name : String,
  values : @base.VectorView[@base.Alias[Raw, Tag]],
) -> Unit raise {
  writer.write_element_count64(name, values.size().to_uint64())
  writer.write_from(name, values.data().map(@base.from_alias)[:])
}

///|
pub fn read_customizer_graph(
  reader : @io.TarFileReader,
  name : String,
  graph : CustomizerMultiLevelGraph,
) -> Unit raise {
  PartitionerSerialization::read_archive(graph, reader, name)
}

///|
pub fn write_customizer_graph(
  writer : @io.TarFileWriter,
  name : String,
  graph : CustomizerMultiLevelGraph,
) -> Unit raise {
  PartitionerSerialization::write_archive(graph, writer, name)
}
