// MoonRoute infrastructure, no OSRM source.

///|
fn archive_edge(
  source : UInt32,
  target : UInt32,
  turn : UInt32,
  weight : Int32,
  forward~ : Bool = true,
  backward~ : Bool = false,
) -> @model.EdgeBasedEdge {
  @model.EdgeBasedEdge::with_values(
    source,
    target,
    turn,
    @base.to_alias(weight),
    @base.to_alias(100 + turn.reinterpret_as_int()),
    @base.to_alias(Float::from_int(turn.reinterpret_as_int()) + 0.25F),
    forward,
    backward,
  )
}

///|
fn check_edge_archive(
  count : UInt32,
  input : Array[@model.EdgeBasedEdge],
) -> @mld_data.DynamicEdgeBasedGraph raise {
  let path = "directions.ebg"
  let reference = "directions-stream.ebg"
  defer (@sys.fileio_remove(path) catch { _ => () })
  defer (@sys.fileio_remove(reference) catch { _ => () })
  let checksum = 0xfedcba98U
  let writer = @io.TarFileWriter::new(reference, @io.GenerateFingerprint)
  defer (writer.close() catch { _ => () })
  writer.write_element_count64("/common/number_of_edge_based_nodes", 1UL)
  writer.write_one("/common/number_of_edge_based_nodes", count)
  @io.write_tar_array(writer, "/common/edge_based_edge_list", input)
  writer.write_element_count64("/common/connectivity_checksum", 1UL)
  writer.write_one("/common/connectivity_checksum", checksum)
  writer.finish()
  @model.write_edge_based_graph(path, count, input, checksum)
  assert_true(pipeline_bytes(reference) == pipeline_bytes(path))
  let (nodes, decoded, stored) = @model.read_edge_based_graph(reference)
  assert_eq(nodes, count)
  assert_eq(stored, checksum)
  assert_eq(decoded.length(), input.length())
  for i, edge in decoded {
    assert_eq(@io.Bytewise::to_bytes(edge), @io.Bytewise::to_bytes(input[i]))
  }
  let directed = @mld_data.split_bidirectional_edges(decoded)
  let prepared : Array[@mld_data.DynamicEdgeBasedGraphEdge] = @mld_data.prepare_edges_for_usage_in_graph(
    directed,
  )
  let expected = @mld_data.DynamicEdgeBasedGraph::from_edges(count, prepared)
  let graph = @mld_data.load_edge_based_graph(path)
  assert_eq(graph.connectivity_checksum, checksum)
  assert_eq(graph.get_number_of_nodes(), expected.get_number_of_nodes())
  assert_eq(graph.get_number_of_edges(), expected.get_number_of_edges())
  for node in 0U..<count {
    assert_eq(graph.begin_edges(node), expected.begin_edges(node))
    assert_eq(graph.end_edges(node), expected.end_edges(node))
    for i in graph.begin_edges(node)..<graph.end_edges(node) {
      let id = i.reinterpret_as_uint()
      assert_eq(graph.get_target(id), expected.get_target(id))
      assert_true(
        graph.get_edge_data(id).base == expected.get_edge_data(id).base,
      )
    }
  }
  graph
}

///|
test "archive ordering, direction merging, filtering and mutable ownership" {
  let edges = [
    archive_edge(2, 0, 3, 9),
    archive_edge(0, 2, 4, -3),
    archive_edge(1, 2, 1, 0),
    archive_edge(2, 1, 2, 1),
    archive_edge(0, 0, 5, 9),
    archive_edge(1, 3, 7, @base.invalid_edge_weight.value()),
    archive_edge(1, 0, 9, 2, forward=false, backward=true),
    archive_edge(2, 3, 8, 7, backward=true),
    archive_edge(0, 3, 10, 3, forward=false),
  ]
  edges[0].data.duration = @base.to_alias(-1)
  edges[0].data.distance = @base.to_alias(-0.0F)
  let graph = check_edge_archive(4, edges)
  let forward = graph.get_edge_data(graph.find_edge(1, 2)).base
  let reverse = graph.get_edge_data(graph.find_edge(2, 1)).base
  assert_true(forward.forward && forward.backward)
  assert_eq(forward.turn_id, 1U)
  assert_eq(reverse.turn_id, 2U)
  assert_eq(forward.weight.value(), 1)
  assert_eq(graph.find_edge(1, 3), @base.SPECIAL_EDGEID)
  assert_eq(graph.find_edge(0, 0), @base.SPECIAL_EDGEID)
  let pair = graph.get_edge_data(graph.find_edge(2, 3)).base
  pair.duration = @base.to_alias(11)
  assert_eq(
    graph.get_edge_data(graph.find_edge(3, 2)).base.duration.value(),
    108,
  )
  let records = @mld_data.graph_to_edges(graph)
  assert_eq(records.length(), 11)
  assert_eq(records[8].source, 3U)
  assert_eq(records[8].target, 2U)
  assert_true(records[8].data.forward && !records[8].data.backward)
  records[1].data.turn_id = 999U
  assert_eq(forward.turn_id, 1U)
  records[0].data.duration = @base.to_alias(77)
  records[0].target = 99U
  assert_eq(records[5].data.duration.value(), 0)
  assert_eq(records[5].target, 0U)
  assert_eq(records[10].data.turn_id, 0U)
}

///|
test "equal keys retain the full sort's turn selection across long runs" {
  let ties = Array::makei(96, i => {
    let node = (i % 11).reinterpret_as_uint()
    archive_edge(
      node,
      (node + 3U) % 11U,
      i.reinterpret_as_uint(),
      i % 3,
      backward=i % 5 == 0,
    )
  })
  ties.push(archive_edge(3, 3, 97, 1))
  ignore(check_edge_archive(11, ties))
  let fan = Array::makei(48, i => {
    archive_edge(
      0,
      (48 - i).reinterpret_as_uint(),
      i.reinterpret_as_uint(),
      i + 2,
    )
  })
  ignore(check_edge_archive(49, fan))
  fan.push(archive_edge(1, 99, 51, 3))
  ignore(check_edge_archive(49, fan))
}

///|
test "empty graph and sparse repeated turns after graph edits" {
  let empty = check_edge_archive(0, [])
  let defaults = @mld_data.graph_to_edges(empty)
  assert_eq(defaults.length(), 1)
  assert_true(defaults[0].data == @model.EdgeData::new())
  let graph = check_edge_archive(4, [
    archive_edge(0, 1, 7, 4),
    archive_edge(1, 2, 7, 8),
    archive_edge(2, 3, 20, 5),
  ])
  graph.delete_edges_to(2, 3) |> ignore
  let result = @mld_data.graph_to_edges(graph)
  assert_eq(result.length(), 21)
  assert_eq(result[7].source, 1U)
  assert_eq(result[7].target, 2U)
  assert_eq(result[7].data.weight.value(), 8)
  assert_true(result[20].data == @model.EdgeData::new())
}

///|
test "sparse turn growth respects existing capacity and preserves records" {
  let input = [
    archive_edge(0, 10, 10, 1),
    archive_edge(1, 11, 11, 2),
    archive_edge(2, 12, 12, 3),
    archive_edge(3, 13, 13, 4),
    archive_edge(4, 14, 14, 5),
    archive_edge(5, 15, 15, 6),
    archive_edge(6, 16, 16, 7),
    archive_edge(7, 17, 17, 8),
    archive_edge(8, 18, 16, 9),
  ]
  let graph = check_edge_archive(19, input)
  let records = @mld_data.graph_to_edges(graph)

  assert_eq(records.length(), 18)
  assert_true(records.capacity() <= records.length() * 2)
  assert_eq(records[10].source, 0U)
  assert_eq(records[10].target, 10U)
  assert_eq(records[16].source, 8U)
  assert_eq(records[16].target, 18U)
  assert_eq(records[16].data.weight.value(), 9)
  assert_true(records[0].data == @model.EdgeData::new())
  assert_true(records[1].data == @model.EdgeData::new())
  records[0].data.turn_id = 99U
  assert_eq(records[1].data.turn_id, 0U)
}

///|
test "graph loader rejects inconsistent record widths, counts, and missing checksum" {
  let path = "invalid-graph.ebg"
  defer (@sys.fileio_remove(path) catch { _ => () })
  for (count, size) in [(1UL, 23), (0UL, 24), (2147483648UL, 0), (1UL, 24)] {
    let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
    defer (writer.close() catch { _ => () })
    writer.write_one("/common/number_of_edge_based_nodes", 2U)
    writer.write_element_count64("/common/edge_based_edge_list", count)
    writer.write_bytes_entry(
      "/common/edge_based_edge_list",
      Bytes::make(size, 0),
    )
    writer.finish()
    try {
      ignore(@mld_data.load_edge_based_graph(path))
      fail("invalid graph accepted")
    } catch {
      @base.Exception::Exception(message) => {
        assert_eq(count, 2147483648UL)
        assert_eq(message, "vector exceeds array capacity")
      }
      @base.RuntimeError::RuntimeError(code, _) => {
        let expected = if count == 1UL && size == 24 {
          @base.FileIOError
        } else {
          @base.UnexpectedEndOfFile
        }
        assert_eq(code.value(), expected.value())
      }
      error => raise error
    }
  }
}
