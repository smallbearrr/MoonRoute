// MoonRoute infrastructure, no OSRM source.

///|
fn[T : @io.Bytewise] write_graph_vector(
  writer : @io.TarFileWriter,
  name : String,
  count : Int32,
  at : (Int32) -> T,
) -> Unit raise {
  writer.write_element_count64(name, count.to_uint64())
  let mut index = 0
  writer.write_streaming(name, count.to_uint64(), () => {
    let value = at(index)
    index += 1
    value
  })
}

///|
fn write_graph_directions(
  writer : @io.TarFileWriter,
  name : String,
  edges : ArrayView[@ds.EdgeArrayEntry[@mld_data.EdgeBasedGraphEdgeData]],
  direction : (@model.EdgeData) -> Bool,
) -> Unit raise {
  let count = edges.length()
  writer.write_element_count64(name, count.to_uint64())
  let mut start = 0
  writer.write_streaming(name, (count.to_uint64() + 63UL) / 64UL, () => {
    let length = (count - start).min(64)
    let mut word = 0UL
    for bit in 0..<length {
      if direction(edges[start + bit].data.base) {
        word = word | (1UL << bit)
      }
    }
    start += length
    word
  })
}

///|
fn write_customization_graph(
  path : String,
  graph : @mld_data.MultiLevelEdgeBasedGraph,
  node_weights : ArrayView[@base.EdgeWeight],
  node_durations : ArrayView[@base.EdgeDuration],
  node_distances : ArrayView[@base.EdgeDistance],
  checksum : UInt32,
) -> Unit raise {
  // Stream the existing graph in archive order. Each edge record stores its
  // target and turn ID, followed by separate packed direction vectors.
  let (nodes, edges, offsets, _) = graph.data()
  let edge_view = edges.data()
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  errdefer (writer.close() catch { _ => () })
  writer.write_element_count64("/mld/connectivity_checksum", 1UL)
  writer.write_one("/mld/connectivity_checksum", checksum)
  let prefix = "/mld/multilevelgraph"
  write_graph_vector(writer, prefix + "/node_array", nodes.size(), index => {
    nodes[index].first_edge
  })
  write_graph_vector(writer, prefix + "/node_weights", node_weights.length(), index => {
    node_weights[index].value()
  })
  write_graph_vector(
    writer,
    prefix + "/node_durations",
    node_durations.length(),
    index => node_durations[index].value(),
  )
  write_graph_vector(
    writer,
    prefix + "/node_distances",
    node_distances.length(),
    index => node_distances[index].value(),
  )
  write_graph_vector(writer, prefix + "/edge_array", edge_view.length(), index => {
    let entry = edge_view[index]
    entry.target.to_uint64() | (entry.data.base.turn_id.to_uint64() << 32)
  })
  write_graph_directions(writer, prefix + "/is_forward_edge", edge_view, data => {
    data.forward
  })
  write_graph_directions(writer, prefix + "/is_backward_edge", edge_view, data => {
    data.backward
  })
  writer.write_element_count64(
    prefix + "/node_to_edge_offset",
    offsets.size().to_uint64(),
  )
  writer.write_from(prefix + "/node_to_edge_offset", offsets.data())
  writer.finish()
  writer.close()
}
