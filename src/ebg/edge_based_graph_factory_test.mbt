// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/edge_based_graph_factory.hpp, src/extractor/edge_based_graph_factory.cpp

///|
test "turn index block buffer encoding preserves its fixed bytes" {
  let value : @ebg.TurnIndexBlock = {
    from_id: 0x01020304U,
    via_id: 0x11121314U,
    to_id: 0x21222324U,
  }
  let buffer = @buffer.Buffer()
  @io.Bytewise::encode(value, buffer, Some(12))
  let bytes = buffer.to_bytes()
  assert_eq(bytes, @io.Bytewise::to_bytes(value))
  let decoded : @ebg.TurnIndexBlock = @io.Bytewise::from_bytes(bytes[:])
  assert_eq(@io.Bytewise::to_bytes(decoded), bytes)
}

///|
test "edge expansion keeps via-way turns and their archive indices aligned" {
  check_via_way_expansion() catch {
    @base.Exception(message) => fail(message)
    error => raise error
  }
}

///|
fn check_via_way_expansion() -> Unit raise {
  let input = make_unit_edges([
    (0U, 1U),
    (1U, 0U),
    (1U, 2U),
    (2U, 1U),
    (2U, 3U),
    (3U, 2U),
  ])
  for edge in input {
    edge.data.reversed = edge.source > edge.target
    edge.data.geometry_id = @base.GeometryID::new(
      edge.source.min(edge.target),
      !edge.data.reversed,
    )
  }
  let graph = @model.from_edges(4U, input[:])
  let compressed = @model.CompressedEdgeContainer::new()
  for edge in input {
    compressed.add_uncompressed_edge(
      @model.find_edge(graph, edge.source, edge.target),
      edge.target,
      edge.data.weight,
      edge.data.duration,
    )
  }
  let coordinates = Array::makei(4, i => {
    @geo.Coordinate::new(@geo.FixedLongitude(i * 1000), @geo.FixedLatitude(0))
  })
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays([], [
    default_annotation(),
  ])
  let segregated = @hashset.HashSet([@model.find_edge(graph, 1, 2)])
  let factory = @ebg.EdgeBasedGraphFactory::new(
    graph,
    node_data,
    compressed,
    coordinates,
    @model.StringTable::default(),
    segregated,
    @ds.ConcurrentIDMap::new(),
  )
  let path : @model.TurnPath = WayPath({ from: 0, via: [1, 2], to: 3, })
  let restriction : @model.TurnRestriction = {
    turn_path: path,
    is_only: false,
    condition: @ds.parse_opening_hours("Mo 08:00-09:00"),
  }
  let restrictions = @restriction_graph.construct_restriction_graph([
    restriction,
  ])
  let environment : CompressorTestEnvironment = {
    properties: @model.ProfileProperties::new(),
    scripting_state: @profile_api.ScriptingEnvironmentState::new(),
    turn_callback: turn => {
      turn.weight = if turn.via == 1U { 0.2 } else { 0.4 }
      turn.duration = if turn.via == 1U { 0.3 } else { 0.5 }
    },
  }
  environment.scripting_state.obstacle_map.sort()
  let weights_path = "edge-expansion-weights.test.tar"
  let durations_path = "edge-expansion-durations.test.tar"
  let index_path = "edge-expansion-indices.test.tar"
  let mapping_path = "edge-expansion-mapping.test.tar"
  let conditionals_path = "edge-expansion-conditions.test.tar"
  let maneuvers_path = "edge-expansion-maneuvers.test.tar"
  factory.run(
    environment,
    weights_path,
    durations_path,
    index_path,
    mapping_path,
    conditionals_path,
    maneuvers_path,
    @restriction_graph.new_restriction_map(restrictions),
    @restriction_graph.new_conditional_restriction_map(restrictions),
    @restriction_graph.WayRestrictionMap::new(restrictions),
    [
      {
        turn_path: path,
        instruction_node: 2,
        override_type: @model.Turn,
        direction: @model.Left,
      },
    ],
  )

  assert_eq(factory.get_number_of_edge_based_nodes(), 4UL)
  assert_eq(factory.get_connectivity_checksum(), 0x66957e8eU)
  assert_true(node_data.is_segregated(3))
  assert_eq(node_data.get_geometry_id(3).id, 1U)
  let node_weights = Ref::new([])
  factory.get_edge_based_node_weights(node_weights)
  assert_eq(
    node_weights.val.map(weight => weight.value()),
    Array::make(4, -2147483647),
  )
  let segments = Ref::new([])
  factory.get_edge_based_node_segments(segments)
  assert_eq(segments.val.length(), 4)
  assert_eq(segments.val[3].forward_segment_id.id, 3U)
  assert_false(segments.val[3].reverse_segment_id.enabled)

  let edges : @ds.DeallocatingVector[@model.EdgeBasedEdge] = @ds.DeallocatingVector::new_with_element_size(
    24,
  )
  factory.get_edge_based_edges(edges)
  assert_eq(edges.size(), 3)
  assert_eq((edges[0].source, edges[0].target), (0U, 3U))
  assert_eq((edges[1].source, edges[1].target), (1U, 2U))
  assert_eq((edges[2].source, edges[2].target), (3U, 2U))
  assert_eq(edges[2].data.turn_id, 2U)
  assert_eq(edges[2].data.weight.value(), 5)
  assert_eq(edges[2].data.duration.value(), 6)

  let mapping : Array[@model.NBGToEBG] = @model.read_nbg_mapping(mapping_path)
  assert_eq(mapping[3], {
    u: 1,
    v: 2,
    forward_ebg_node: 3,
    backward_ebg_node: @base.SPECIAL_NODEID,
  })
  let index : Array[@ebg.TurnIndexBlock] = @model.read_turn_penalties_index(
    index_path,
  )
  assert_eq(index.map(block => (block.from_id, block.via_id, block.to_id)), [
    (0U, 1U, 2U),
    (1U, 2U, 3U),
    (1U, 2U, 3U),
  ])
  assert_eq(
    @model.read_turn_weight_penalty(weights_path).map(penalty => {
      penalty.value().to_int()
    }),
    [2, 4, 4],
  )
  assert_eq(
    @model.read_turn_duration_penalty(durations_path).map(penalty => {
      penalty.value().to_int()
    }),
    [3, 5, 5],
  )
  let conditionals = @model.read_conditional_restrictions(conditionals_path)
  assert_eq(conditionals.length(), 1)
  assert_eq(conditionals[0].turn_offset, 2UL)
  assert_eq(conditionals[0].location, coordinates[2])
  assert_eq(conditionals[0].conditions.length(), 1)
  let (maneuvers, sequences) = @model.read_maneuver_overrides(maneuvers_path)
  assert_eq(maneuvers.length(), 1)
  assert_eq(maneuvers[0].start_node, 0U)
  assert_eq(maneuvers[0].node_sequence_offset_end, 3U)
  assert_eq(sequences, [0U, 3U, 2U])
}
