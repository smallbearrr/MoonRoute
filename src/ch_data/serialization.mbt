// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/contractor/serialization.hpp

///|
fn encode_edge_data(data : EdgeData) -> Array[Byte] {
  let turn_and_shortcut = data.turn_id |
    (if data.shortcut { 0x80000000U } else { 0U })
  let weight = @base.from_alias(data.weight).reinterpret_as_uint()
  let duration_and_direction = data.duration.reinterpret_as_uint() |
    ((data.forward & 1U) << 30) |
    ((data.backward & 1U) << 31)
  let distance = @base.from_alias(data.distance).reinterpret_as_uint()
  let bytes : Array[Byte] = []
  for word in [turn_and_shortcut, weight, duration_and_direction, distance] {
    for byte in @io.Bytewise::to_bytes(word) {
      bytes.push(byte)
    }
  }
  bytes
}

///|
fn decode_edge_data(bytes : BytesView) -> EdgeData raise {
  if bytes.length() != 16 {
    raise @base.exception("invalid contracted graph edge data width")
  }
  let turn_and_shortcut : UInt32 = @io.Bytewise::from_bytes(bytes[0:4])
  let weight : Int32 = @io.Bytewise::from_bytes(bytes[4:8])
  let duration_and_direction : UInt32 = @io.Bytewise::from_bytes(bytes[8:12])
  let distance : Float = @io.Bytewise::from_bytes(bytes[12:16])
  {
    turn_id: turn_and_shortcut & 0x7fffffffU,
    shortcut: turn_and_shortcut >> 31 == 1U,
    weight: @base.to_alias(weight),
    duration: (duration_and_direction & 0x3fffffffU).to_int(),
    forward: (duration_and_direction >> 30) & 1U,
    backward: duration_and_direction >> 31,
    distance: @base.to_alias(distance),
  }
}

///|
fn contracted_graph_name(name : String) -> String {
  name + "/contracted_graph"
}

///|
fn make_archive_reader(reader : @io.TarFileReader) -> @ds.ArchiveReader {
  {
    read_bytes: name => reader.read_entry_bytes(name),
    read_words32: (name, count) => reader.read_into(name, count~),
    read_words64: (name, count) => reader.read_into(name, count~),
  }
}

///|
fn make_archive_writer(writer : @io.TarFileWriter) -> @ds.ArchiveWriter {
  {
    write_bytes: (name, bytes) => writer.write_bytes_entry(name, bytes),
    write_words32: (name, values) => writer.write_from(name, values),
    write_words64: (name, values) => writer.write_from(name, values),
  }
}

///|
fn edge_filter_name(name : String, index : Int32) -> String {
  name + "/exclude/" + index.to_string() + "/edge_filter"
}

///|
pub fn write(
  writer : @io.TarFileWriter,
  name : String,
  metric : ContractedMetric,
) -> Unit raise {
  metric.graph.write(
    make_archive_writer(writer),
    contracted_graph_name(name),
    encode_edge_data,
    16,
  )
  writer.write_element_count64(
    name + "/exclude",
    metric.edge_filter.size().to_uint64(),
  )
  for index in 0..<metric.edge_filter.size() {
    @io.write_bool_vector(
      writer,
      edge_filter_name(name, index),
      metric.edge_filter[index].view().data(),
    )
  }
}

///|
pub fn write_view(
  writer : @io.TarFileWriter,
  name : String,
  metric : ContractedMetricView,
) -> Unit raise {
  metric.graph.write(
    make_archive_writer(writer),
    contracted_graph_name(name),
    encode_edge_data,
    16,
  )
  writer.write_element_count64(
    name + "/exclude",
    metric.edge_filter.size().to_uint64(),
  )
  for index in 0..<metric.edge_filter.size() {
    @io.write_bool_vector(
      writer,
      edge_filter_name(name, index),
      metric.edge_filter[index].data(),
    )
  }
}

///|
pub fn read(
  reader : @io.TarFileReader,
  name : String,
  metric : ContractedMetric,
) -> Unit raise {
  metric.graph = QueryGraph::read(
    make_archive_reader(reader),
    contracted_graph_name(name),
    decode_edge_data,
    16,
  )
  let filter_count = reader.read_element_count64(name + "/exclude")
  if filter_count > 2147483647UL {
    raise @base.exception("contracted metric has too many edge filters")
  }
  let edge_filters : @base.Vector[@base.Vector[Bool]] = @base.Vector::new()
  for index in 0..<filter_count.to_int() {
    let values : Array[Bool] = []
    @io.read_bool_vector(reader, edge_filter_name(name, index), values)
    edge_filters.push(@base.Vector::new(data=values))
  }
  metric.edge_filter = edge_filters
}

///|
pub fn read_view(
  reader : @io.TarFileReader,
  name : String,
  metric : ContractedMetricView,
) -> Unit raise {
  let graph = QueryGraph::read(
    make_archive_reader(reader),
    contracted_graph_name(name),
    decode_edge_data,
    16,
  )
  metric.graph = {
    graph: @ds.StaticGraph::from_views(
      graph.graph.node_array.copy(),
      graph.graph.edge_array.copy(),
    ),
  }
  let filter_count = reader.read_element_count64(name + "/exclude")
  if filter_count > 2147483647UL {
    raise @base.exception("contracted metric has too many edge filters")
  }
  let edge_filters : @base.Vector[@base.VectorView[Bool]] = @base.Vector::new()
  for index in 0..<filter_count.to_int() {
    let values : Array[Bool] = []
    @io.read_bool_vector(reader, edge_filter_name(name, index), values)
    edge_filters.push(@base.VectorView::new(values))
  }
  metric.edge_filter = edge_filters
}
