// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/serialization.hpp

///|
fn make_archive_reader(reader : TarFileReader) -> @ds.ArchiveReader {
  {
    read_bytes: name => reader.read_entry_bytes(name),
    read_words32: (name, count) => reader.read_into(name, count~),
    read_words64: (name, count) => reader.read_into(name, count~),
  }
}

///|
fn make_archive_writer(writer : TarFileWriter) -> @ds.ArchiveWriter {
  {
    write_bytes: (name, bytes) => writer.write_bytes_entry(name, bytes),
    write_words32: (name, values) => {
      let mut index = 0
      writer.write_streaming_encoded(name, values.length().to_uint64(), 4, encoded => {
        encoded.write_uint_le(values[index])
        index += 1
      })
    },
    write_words64: (name, values) => {
      let mut index = 0
      writer.write_streaming_encoded(name, values.length().to_uint64(), 8, encoded => {
        encoded.write_uint64_le(values[index])
        index += 1
      })
    },
  }
}

///|
pub fn write_range_table(
  writer : TarFileWriter,
  name : String,
  table : @ds.RangeTable,
) -> Unit raise {
  table.write(make_archive_writer(writer), name)
}

///|
pub fn read_range_table(
  reader : TarFileReader,
  name : String,
  block_size~ : Int32 = 16,
) -> @ds.RangeTable raise {
  @ds.RangeTable::read(make_archive_reader(reader), name, block_size~)
}

///|
pub fn[T : @ds.PackedValue] write_packed_vector(
  writer : TarFileWriter,
  name : String,
  vector : @ds.PackedVector[T],
) -> Unit raise {
  vector.write(make_archive_writer(writer), name)
}

///|
pub fn[T : @ds.PackedValue] read_packed_vector(
  reader : TarFileReader,
  name : String,
  width~ : Int32,
) -> @ds.PackedVector[T] raise {
  @ds.PackedVector::read(make_archive_reader(reader), name, width~)
}

///|
pub fn[Data] write_static_graph(
  writer : TarFileWriter,
  name : String,
  graph : @ds.StaticGraph[Data],
  encode_data : (Data) -> Array[Byte],
  data_width : Int32,
) -> Unit raise {
  graph.write(make_archive_writer(writer), name, encode_data, data_width)
}

///|
pub fn[Data] read_static_graph(
  reader : TarFileReader,
  name : String,
  decode_data : (BytesView) -> Data raise,
  data_width : Int32,
) -> @ds.StaticGraph[Data] raise {
  @ds.StaticGraph::read(
    make_archive_reader(reader),
    name,
    decode_data,
    data_width,
  )
}

///|
pub fn[Data] write_dynamic_graph(
  writer : TarFileWriter,
  name : String,
  graph : @ds.DynamicGraph[Data],
  encode_data : (Data) -> Array[Byte],
  data_width : Int32,
) -> Unit raise {
  let (data_offset, record_width) = dynamic_edge_layout(data_width)
  let nodes = name + "/node_array"
  writer.write_element_count64(nodes, graph.node_array.length().to_uint64())
  let node_words : Array[UInt32] = []
  for node in graph.node_array {
    node_words.push(node.first_edge.reinterpret_as_uint())
    node_words.push(node.edges.reinterpret_as_uint())
  }
  writer.write_from(nodes, node_words)

  let edges = name + "/edge_list"
  writer.write_element_count64(edges, graph.number_of_edges.to_uint64())
  let edge_bytes = Buffer()
  for index in 0..<graph.number_of_edges {
    let edge = graph.edge_list[index]
    let data = match edge.data {
      Some(value) => encode_data(value)
      None => raise @base.exception("dynamic graph edge has no data")
    }
    if data_width < 0 || data.length() != data_width {
      raise @base.exception("invalid dynamic graph edge data width")
    }
    edge_bytes.write_uint_le(edge.target)
    edge_bytes.write_bytesview(
      Bytes::from_array(Array::make(data_offset - 4, 0)).view(),
    )
    edge_bytes.write_bytesview(Bytes::from_array(data).view())
    edge_bytes.write_bytesview(
      Bytes::from_array(Array::make(record_width - data_offset - data_width, 0)).view(),
    )
  }
  writer.write_bytes_entry(edges, edge_bytes.to_bytes())
}

///|
pub fn[Data] read_dynamic_graph(
  reader : TarFileReader,
  name : String,
  decode_data : (BytesView) -> Data raise,
  data_width : Int32,
) -> @ds.DynamicGraph[Data] raise {
  let node_name = name + "/node_array"
  let node_count = reader.read_element_count64(node_name)
  if node_count > 1073741823UL {
    raise @base.exception("dynamic graph node array exceeds capacity")
  }
  let node_count = node_count.to_int()
  let words : Array[UInt32] = reader.read_into(node_name, count=node_count * 2)
  let edge_name = name + "/edge_list"
  let count = reader.read_element_count64(edge_name)
  if count > 2147483647UL || data_width < 0 {
    raise @base.exception("invalid dynamic graph dimensions")
  }
  let (data_offset, record_width) = dynamic_edge_layout(data_width)
  let count = count.to_int()
  let bytes = reader.read_entry_bytes(edge_name)
  if bytes.length() != count * record_width {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      edge_name + ": Datatype size does not match file size.",
    )
  }
  if count > 0 && node_count == 0 {
    raise @base.exception("dynamic graph has edges but no nodes")
  }
  let edges : Array[@ds.InputEdge[Data]] = []
  for index in 0..<count {
    let start = index * record_width
    let target = bytes_to_graph_node(bytes[start:start + 4])
    let data = decode_data(
      bytes[start + data_offset:start + data_offset + data_width],
    )
    edges.push({ source: 0U, target, data, })
  }
  let graph = @ds.DynamicGraph::from_edges(
    node_count.reinterpret_as_uint(),
    edges[:],
  )
  for index in 0..<node_count {
    graph.node_array[index].first_edge = words[index * 2].reinterpret_as_int()
    graph.node_array[index].edges = words[index * 2 + 1].reinterpret_as_int()
  }
  for index in 0..<count {
    graph.edge_list[index].target = bytes_to_graph_node(
      bytes[index * record_width:index * record_width + 4],
    )
  }
  graph
}

///|
fn dynamic_edge_layout(data_width : Int32) -> (Int32, Int32) raise {
  if data_width < 0 || data_width > 2147483639 {
    raise @base.exception("invalid dynamic graph edge data width")
  }
  let data_alignment = if data_width % 8 == 0 {
    8
  } else if data_width % 4 == 0 {
    4
  } else if data_width % 2 == 0 {
    2
  } else {
    1
  }
  let record_alignment = data_alignment.max(4)
  let data_offset = (4 + data_alignment - 1) / data_alignment * data_alignment
  let record_width = (data_offset + data_width + record_alignment - 1) /
    record_alignment *
    record_alignment
  (data_offset, record_width)
}

///|
fn bytes_to_graph_node(bytes : BytesView) -> @base.NodeID {
  let mut value = 0U
  for index, byte in bytes {
    value = value | (byte.to_uint() << (index * 8))
  }
  value
}

///|
pub fn write_indexed_data(
  writer : TarFileWriter,
  name : String,
  data : @ds.IndexedData,
) -> Unit raise {
  data.write(make_archive_writer(writer), name)
}

///|
pub fn read_indexed_data(
  reader : TarFileReader,
  name : String,
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> @ds.IndexedData raise {
  @ds.IndexedData::read(
    make_archive_reader(reader),
    name,
    block_size~,
    variable~,
  )
}

///|
pub fn write_indexed_data_view(
  writer : TarFileWriter,
  name : String,
  data : @ds.IndexedDataView,
) -> Unit raise {
  data.write(make_archive_writer(writer), name)
}

///|
pub fn read_indexed_data_view(
  reader : TarFileReader,
  name : String,
  blocks : @base.VectorView[@ds.BlockReference],
  values : @base.VectorView[Byte],
  block_size~ : Int32 = 16,
  variable~ : Bool = true,
) -> @ds.IndexedDataView raise {
  if block_size < 0 || block_size == 2147483647 || (variable && block_size > 16) {
    raise @base.exception("invalid indexed data block size")
  }
  let block_count = reader.read_element_count64(name + "/blocks")
  let value_count = reader.read_element_count64(name + "/values")
  if block_count > blocks.size().to_uint64() ||
    value_count > values.size().to_uint64() ||
    block_count > 2147483647UL ||
    value_count > 2147483647UL {
    raise @base.exception("indexed data destination view is too small")
  }
  let block_count = block_count.to_int()
  let value_count = value_count.to_int()
  let decoded_blocks : Array[@ds.BlockReference] = if variable {
    let encoded : Array[UInt64] = reader.read_into(
      name + "/blocks",
      count=block_count,
    )
    encoded.map(word => {
      offset: word.to_uint(),
      descriptor: (word >> 32).to_uint(),
    })
  } else {
    let offsets : Array[UInt32] = reader.read_into(
      name + "/blocks",
      count=block_count,
    )
    offsets.map(offset => { offset, descriptor: 0U, })
  }
  let decoded_values = reader.read_entry_bytes(name + "/values")
  if decoded_values.length() != value_count {
    raise @base.RuntimeError::RuntimeError(
      @base.UnexpectedEndOfFile,
      name + "/values: Datatype size does not match file size.",
    )
  }
  for index in 0..<block_count {
    blocks[index] = decoded_blocks[index]
  }
  for index in 0..<value_count {
    values[index] = decoded_values[index]
  }
  blocks.reset_length(block_count)
  values.reset_length(value_count)
  @ds.IndexedDataView::from_views(blocks, values, block_size~, variable~)
}

///|
pub fn[Data] write_static_rtree(
  writer : TarFileWriter,
  name : String,
  tree : @ds.StaticRTree[Data],
) -> Unit raise {
  tree.write(make_archive_writer(writer), name)
}

///|
pub fn[Data] read_static_rtree(
  reader : TarFileReader,
  name : String,
  tree : @ds.StaticRTree[Data],
) -> @ds.StaticRTree[Data] raise {
  tree.read(make_archive_reader(reader), name)
}
