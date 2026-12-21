// MoonRoute infrastructure, no OSRM source.

///|
fn pipeline_bytes(path : String) -> Bytes raise {
  let reader = @io.FileReader::new(path, @io.HasNoFingerprint)
  defer reader.close()
  reader.read_bytes(reader.get_size().to_int())
}

///|
fn sparse_edges(
  count : Int32,
  reverse_ids : Bool,
) -> Array[@model.EdgeBasedEdge] {
  fn id(node : Int32) -> UInt32 {
    (if reverse_ids { count - node - 1 } else { node }).reinterpret_as_uint()
  }
  Array::makei(count * 2, turn => {
    let source = turn / 2
    let step = if turn % 2 == 0 { 1 } else { 17 }
    @model.EdgeBasedEdge::with_values(
      id(source),
      id((source + step) % count),
      turn.reinterpret_as_uint(),
      @base.to_alias(1 + turn % 43),
      @base.to_alias(turn % 251),
      @base.to_alias(Float::from_int(turn % 127) + 0.5F),
      true,
      false,
    )
  })
}

///|
fn check_sparse_graph(
  graph : @mld_data.DynamicEdgeBasedGraph,
  count : Int32,
) -> Unit raise {
  assert_eq(graph.get_number_of_nodes(), count)
  assert_eq(graph.get_number_of_edges(), 4 * count)
  assert_eq(graph.connectivity_checksum, 0xdeadbeefU)
  for node in 0..<count {
    let range = graph.get_adjacent_edge_range(node.reinterpret_as_uint())
    assert_eq(range.size(), 4)
    let mut last = -1
    for index in range.first..<range.last {
      let target = graph
        .get_target(index.reinterpret_as_uint())
        .reinterpret_as_int()
      let data = graph.get_edge_data(index.reinterpret_as_uint()).base
      let delta = (target - node + count) % count
      let forward = delta == 1 || delta == 17
      let step = if forward { delta } else { count - delta }
      let turn = (if forward { node } else { target }) * 2 +
        (if step == 1 { 0 } else { 1 })
      guard target > last &&
        (step == 1 || step == 17) &&
        data.forward == forward &&
        data.backward == !forward &&
        data.turn_id == turn.reinterpret_as_uint() &&
        data.weight.value() == 1 + turn % 43 &&
        data.duration.value() == turn % 251 &&
        data.distance.value() == Float::from_int(turn % 127) + 0.5F else {
        fail("unexpected adjacency at \{node}, edge \{index}")
      }
      last = target
    }
  }
}

///|
fn legacy_load_edge_based_graph(
  path : String,
) -> @mld_data.DynamicEdgeBasedGraph raise {
  let (node_count, edges, checksum) = @model.read_edge_based_graph(path)
  let directed = @mld_data.split_bidirectional_edges(edges[:])
  let prepared : Array[@mld_data.DynamicEdgeBasedGraphEdge] = @mld_data.prepare_edges_for_usage_in_graph(
    directed[:],
  )
  @mld_data.DynamicEdgeBasedGraph::from_edges(
    node_count,
    prepared[:],
    connectivity_checksum=checksum,
  )
}

///|
fn legacy_graph_to_edges(
  graph : @mld_data.DynamicEdgeBasedGraph,
) -> Array[@model.EdgeBasedEdge] {
  let mut max_turn_id = 0U
  for node in 0..<graph.get_number_of_nodes() {
    let node_id = node.reinterpret_as_uint()
    let range = graph.get_adjacent_edge_range(node_id)
    for index in range.first..<range.last {
      let data = graph.get_edge_data(index.reinterpret_as_uint()).base
      max_turn_id = max_turn_id.max(data.turn_id)
    }
  }
  let result = Array::makei(max_turn_id.reinterpret_as_int() + 1, _ => {
    @model.EdgeBasedEdge::new()
  })
  for node in 0..<graph.get_number_of_nodes() {
    let node_id = node.reinterpret_as_uint()
    let range = graph.get_adjacent_edge_range(node_id)
    for index in range.first..<range.last {
      let edge_id = index.reinterpret_as_uint()
      let data = graph.get_edge_data(edge_id).base
      if data.forward {
        result[data.turn_id.reinterpret_as_int()] = @model.EdgeBasedEdge::with_values(
          node_id,
          graph.get_target(edge_id),
          data.turn_id,
          data.weight,
          data.duration,
          data.distance,
          true,
          false,
        )
      }
    }
  }
  result
}

///|
fn legacy_write_edge_based_graph(
  path : String,
  node_count : UInt32,
  edges : Array[@model.EdgeBasedEdge],
  checksum : UInt32,
) -> Unit raise {
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  defer (writer.close() catch { _ => () })
  writer.write_element_count64("/common/number_of_edge_based_nodes", 1UL)
  writer.write_one("/common/number_of_edge_based_nodes", node_count)
  @io.write_tar_array(writer, "/common/edge_based_edge_list", edges)
  writer.write_element_count64("/common/connectivity_checksum", 1UL)
  writer.write_one("/common/connectivity_checksum", checksum)
  writer.finish()
}

///|
fn legacy_cell_storage_snapshot(
  partition : @mld_data.MultiLevelPartition,
  graph : @mld_data.DynamicEdgeBasedGraph,
) -> (Array[@mld_data.CellData], Array[UInt32], Array[UInt32], Array[UInt64]) raise {
  let offsets : Array[UInt64] = []
  let mut number_of_cells = 0UL
  let levels = partition.get_number_of_levels().to_int()
  for level in 1..<levels {
    offsets.push(number_of_cells)
    number_of_cells += partition
      .get_number_of_cells(level.to_byte())
      .to_uint64()
  }
  offsets.push(number_of_cells)
  let cells = Array::makei(number_of_cells.to_int(), _ => {
    @mld_data.CellData::new()
  })
  let source_boundary : Array[UInt32] = []
  let destination_boundary : Array[UInt32] = []
  for level in 1..<levels {
    let level_id = level.to_byte()
    let source_pairs : Array[(UInt32, UInt32)] = []
    let destination_pairs : Array[(UInt32, UInt32)] = []
    for node in 0..<graph.get_number_of_nodes() {
      let node_id = node.reinterpret_as_uint()
      let cell_id = partition.get_cell(level_id, node_id)
      let mut is_source = false
      let mut is_destination = false
      let mut is_boundary = false
      @mld_data.CellStorageGraph::for_each_adjacent_edge(graph, node_id, (
        other,
        forward,
        backward,
      ) => {
        if partition.get_cell(level_id, other) != cell_id {
          is_boundary = true
        } else {
          is_source = is_source || forward
          is_destination = is_destination || backward
        }
      })
      if is_boundary {
        if is_source {
          source_pairs.push((cell_id, node_id))
        }
        if is_destination || !is_source {
          destination_pairs.push((cell_id, node_id))
        }
      }
    }
    source_pairs
    .mut_view()
    .stable_sort_by((left, right) => left.0.compare(right.0))
    destination_pairs
    .mut_view()
    .stable_sort_by((left, right) => left.0.compare(right.0))
    let level_offset = offsets[level - 1].to_int()
    for (pairs, is_source) in [(source_pairs, true), (destination_pairs, false)] {
      let mut begin = 0
      while begin < pairs.length() {
        let cell_id = pairs[begin].0
        let mut end = begin + 1
        while end < pairs.length() && pairs[end].0 == cell_id {
          end += 1
        }
        let cell_index = level_offset + cell_id.reinterpret_as_int()
        let cell = cells[cell_index]
        if is_source {
          cell.source_boundary_offset = source_boundary.length().to_uint64()
          cell.num_source_nodes = (end - begin).reinterpret_as_uint()
          for index in begin..<end {
            source_boundary.push(pairs[index].1)
          }
        } else {
          cell.destination_boundary_offset = destination_boundary
            .length()
            .to_uint64()
          cell.num_destination_nodes = (end - begin).reinterpret_as_uint()
          for index in begin..<end {
            destination_boundary.push(pairs[index].1)
          }
        }
        begin = end
      }
    }
  }
  let mut value_offset = 0UL
  for cell in cells {
    cell.value_offset = value_offset
    value_offset += cell.num_source_nodes.to_uint64() *
      cell.num_destination_nodes.to_uint64()
  }
  (cells, source_boundary, destination_boundary, offsets)
}

///|
fn write_legacy_cell_storage(
  path : String,
  expected : (
    Array[@mld_data.CellData],
    Array[UInt32],
    Array[UInt32],
    Array[UInt64],
  ),
) -> Unit raise {
  let (cells, sources, destinations, offsets) = expected
  let writer = @io.TarFileWriter::new(path, @io.GenerateFingerprint)
  defer (writer.close() catch { _ => () })
  @io.write_tar_array(writer, "/mld/cellstorage/source_boundary", sources)
  @io.write_tar_array(
    writer, "/mld/cellstorage/destination_boundary", destinations,
  )
  @io.write_tar_array(writer, "/mld/cellstorage/cells", cells)
  @io.write_tar_array(writer, "/mld/cellstorage/level_to_cell_offset", offsets)
  writer.finish()
}

///|
test "sparse graph archive through renumbering and cell construction" {
  let count = 262144
  let widths = [128, 1024, 8192, 65536]
  let input = "sparse-input.ebg"
  let expected = "sparse-expected.ebg"
  let output = "sparse-output.ebg"
  let legacy_output = "sparse-legacy-output.ebg"
  let cells = "sparse-output.cells"
  let expected_cells_path = "sparse-expected.cells"
  let packed = "sparse-output.partition"
  defer (for
    path in [
      input, expected, output, legacy_output, cells, expected_cells_path, packed,
    ] {
    @sys.fileio_remove(path) catch {
      _ => ()
    }
  })
  @model.write_edge_based_graph(
    input,
    count.reinterpret_as_uint(),
    sparse_edges(count, false),
    0xdeadbeefU,
  )
  @model.write_edge_based_graph(
    expected,
    count.reinterpret_as_uint(),
    sparse_edges(count, true),
    0xdeadbeefU,
  )
  let permutation = Array::makei(count, node => {
    (count - node - 1).reinterpret_as_uint()
  })
  let levels = widths.map(width => {
    Array::makei(count, i => (i / width).reinterpret_as_uint())
  })
  let partition = @mld_data.MultiLevelPartition::from_partitions(
    levels.map(level => level[:]),
    widths.map(width => (count / width).reinterpret_as_uint()),
  )
  let previous : Array[Bytes] = []
  let rounds = 3
  for round in 0..<rounds {
    let start = @bench.monotonic_clock_start()
    let legacy_graph = legacy_load_edge_based_graph(input)
    let legacy_load = @bench.monotonic_clock_end(start)
    let start = @bench.monotonic_clock_start()
    let graph = @mld_data.load_edge_based_graph(input)
    let load = @bench.monotonic_clock_end(start)
    if round == 0 {
      check_sparse_graph(graph, count)
      for node in 0..<count {
        let node_id = node.reinterpret_as_uint()
        let old_range = legacy_graph.get_adjacent_edge_range(node_id)
        let new_range = graph.get_adjacent_edge_range(node_id)
        assert_eq(old_range.size(), new_range.size())
        for offset in 0..<old_range.size() {
          let old_edge = (old_range.first + offset).reinterpret_as_uint()
          let new_edge = (new_range.first + offset).reinterpret_as_uint()
          assert_eq(
            legacy_graph.get_target(old_edge),
            graph.get_target(new_edge),
          )
          assert_true(
            legacy_graph.get_edge_data(old_edge).base ==
            graph.get_edge_data(new_edge).base,
          )
        }
      }
    }
    let start = @bench.monotonic_clock_start()
    graph.renumber(permutation)
    let renumber = @bench.monotonic_clock_end(start)
    let start = @bench.monotonic_clock_start()
    let expected_cells = legacy_cell_storage_snapshot(partition, graph)
    let legacy_cells = @bench.monotonic_clock_end(start)
    let start = @bench.monotonic_clock_start()
    let storage = @mld_data.CellStorage::from_partition(partition, graph)
    let build = @bench.monotonic_clock_end(start)
    write_legacy_cell_storage(expected_cells_path, expected_cells)
    let start = @bench.monotonic_clock_start()
    @mld_data.write_partition(packed, partition)
    @mld_data.write_cells(cells, storage)
    let metadata = @bench.monotonic_clock_end(start)
    assert_true(pipeline_bytes(cells) == pipeline_bytes(expected_cells_path))
    let start = @bench.monotonic_clock_start()
    let legacy_records = legacy_graph_to_edges(graph)
    let legacy_rebuild = @bench.monotonic_clock_end(start)
    let start = @bench.monotonic_clock_start()
    let records = @mld_data.graph_to_edges(graph)
    let rebuild = @bench.monotonic_clock_end(start)
    assert_eq(legacy_records.length(), records.length())
    for i, old_record in legacy_records {
      assert_eq(
        @io.Bytewise::to_bytes(old_record),
        @io.Bytewise::to_bytes(records[i]),
      )
    }
    let start = @bench.monotonic_clock_start()
    legacy_write_edge_based_graph(
      legacy_output,
      count.reinterpret_as_uint(),
      records,
      graph.connectivity_checksum,
    )
    let legacy_write = @bench.monotonic_clock_end(start)
    let start = @bench.monotonic_clock_start()
    @model.write_edge_based_graph(
      output,
      count.reinterpret_as_uint(),
      records,
      graph.connectivity_checksum,
    )
    let write = @bench.monotonic_clock_end(start)
    assert_eq(records.length(), count * 2)
    assert_true(pipeline_bytes(output) == pipeline_bytes(expected))
    assert_true(pipeline_bytes(output) == pipeline_bytes(legacy_output))
    println(
      "round \{round} us load_old=\{legacy_load} load_new=\{load} renumber=\{renumber} cells_old=\{legacy_cells} cells_new=\{build} metadata=\{metadata} rebuild_old=\{legacy_rebuild} rebuild_new=\{rebuild} write_old=\{legacy_write} write_new=\{write}",
    )
    for i, path in [input, packed, cells, output] {
      let bytes = pipeline_bytes(path)
      if round == 0 {
        previous.push(bytes)
        let mut hash = 14695981039346656037UL
        for byte in bytes {
          hash = (hash ^ byte.to_uint64()) * 1099511628211UL
        }
        println("\{path} bytes=\{bytes.length()} fnv64=\{hash}")
      } else {
        assert_true(previous[i] == bytes)
      }
    }
  }
  println(
    "records nodes=262144 archived=524288 archive_record_width=24 export_records=524288 cell_record_width=32 input_records_scanned load_old_archived=524288 load_old_directed=1048576 load_new_archived=1048576 adjacency_visits cell_old=3145728 cell_new=1048576 export_old=2097152 export_new=1048576 logical_record_materializations old_split=1048576 old_prepared=1048576 new_order_keys=1048576 new_adjacency_slots=1048576 old_export_initial=524288 old_export_replacements=524288 new_export_direct=524288 record_materialization_stages load_old=2 load_new=1 export_old=2 export_new=1",
  )
}
