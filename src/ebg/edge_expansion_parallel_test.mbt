// MoonRoute infrastructure, no OSRM source.

///|
impl @profile_api.ScriptingEnvironment for CompressorTestEnvironment with fn turn_processing_is_pure(
  _,
) {
  true
}

///|
fn grid_edge_expansion(width : Int32) -> @ebg.EdgeBasedGraphFactory raise {
  let input = []
  for y in 0..<width {
    for x in 0..<width {
      let from = (y * width + x).reinterpret_as_uint()
      if x + 1 < width {
        input.push(make_unit_edge(from, from + 1U))
        input.push(make_unit_edge(from + 1U, from))
      }
      if y + 1 < width {
        let to = from + width.reinterpret_as_uint()
        input.push(make_unit_edge(from, to))
        input.push(make_unit_edge(to, from))
      }
    }
  }
  input.sort()
  for edge in input {
    edge.data.flags = { ..edge.data.flags, forward: true, backward: true, }
  }
  let graph = @model.from_edges((width * width).reinterpret_as_uint(), input[:])
  let compressed = @model.CompressedEdgeContainer::new()
  for edge in input {
    compressed.add_uncompressed_edge(
      graph.find_edge(edge.source, edge.target),
      edge.target,
      edge.data.weight,
      edge.data.duration,
    )
  }
  let coordinates = Array::makei(width * width, index => {
    @geo.Coordinate::new(
      @geo.FixedLongitude(index % width * 1000),
      @geo.FixedLatitude(index / width * 1000),
    )
  })
  @ebg.EdgeBasedGraphFactory::new(
    graph,
    @model.EdgeBasedNodeDataContainer::from_arrays([], [default_annotation()]),
    compressed,
    coordinates,
    @model.StringTable::default(),
    @hashset.HashSet([]),
    @ds.ConcurrentIDMap::new(),
  )
}

///|
fn edge_expansion_bytes(path : String) -> Bytes raise {
  let reader = @io.FileReader::new(path, HasNoFingerprint)
  defer (reader.close() catch { _ => () })
  reader.read_bytes(reader.get_size().to_int())
}

///|
test "edge expansion archives match for one, two and four workers" {
  let factory = grid_edge_expansion(128)
  let restrictions = @restriction_graph.construct_restriction_graph([])
  let environment : CompressorTestEnvironment = {
    properties: @model.ProfileProperties::new(),
    scripting_state: @profile_api.ScriptingEnvironmentState::new(),
    turn_callback: turn => {
      turn.weight = turn.angle.abs() / 10.0 + turn.number_of_roads.to_double()
      turn.duration = turn.weight + turn.source_speed.to_double() / 100.0
    },
  }
  environment.scripting_state.obstacle_map.sort()
  let files = Array::makei(7, index => {
    "edge-expansion-workers-\{index}.test.tar"
  })
  defer (for path in files {
    @sys.fileio_remove(path) catch {
      _ => ()
    }
  })
  let expected : Array[Bytes] = []
  for workers in [1U, 2U, 4U] {
    factory.run(
      environment,
      files[0],
      files[1],
      files[2],
      files[3],
      files[4],
      files[5],
      @restriction_graph.new_restriction_map(restrictions),
      @restriction_graph.new_conditional_restriction_map(restrictions),
      @restriction_graph.WayRestrictionMap::new(restrictions),
      [],
      workers~,
    )
    let edges : @ds.DeallocatingVector[@model.EdgeBasedEdge] = @ds.DeallocatingVector::new_with_element_size(
      24,
    )
    factory.get_edge_based_edges(edges)
    assert_eq(edges.size(), 193544)
    @model.write_edge_based_graph(
      files[6],
      factory.get_number_of_edge_based_nodes().to_uint(),
      Array::makei(edges.size(), index => edges[index])[:],
      factory.get_connectivity_checksum(),
    )
    for index, path in files {
      let bytes = edge_expansion_bytes(path)
      if workers == 1U {
        expected.push(bytes)
      } else {
        assert_true(bytes == expected[index], msg="\{path}, workers=\{workers}")
      }
    }
  }
}
