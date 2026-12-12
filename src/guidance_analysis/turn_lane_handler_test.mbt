// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/guidance/turn_lane_handler.cpp

///|
test "a u-turn-only result owns its road and intersection array" {
  let context = handler_fixture()
  let graph = context.node_based_graph
  let analysis = @guidance_analysis.TurnAnalysis::new(
    graph,
    context.node_data_container,
    context.node_coordinates,
    context.compressed_geometries,
    context.node_restriction_map,
    context.obstacle_nodes,
    context.turn_lanes_data,
    context.string_table,
    context.street_name_suffix_table,
  )
  defer analysis.close()
  let handler = @guidance_analysis.TurnLaneHandler::new(
    graph,
    context.node_data_container,
    context.node_coordinates,
    context.compressed_geometries,
    context.node_restriction_map,
    context.obstacle_nodes,
    context.turn_lanes_data,
    @ds.ConcurrentIDMap::new(),
    analysis,
    [],
  )
  defer handler.close()
  let input = [
    @model.ConnectedRoad::new(
      handler_test_road(graph, 0U, 0.0, true),
      @model.TurnInstruction::new(@model.Continue, @model.UTurn),
      @base.INVALID_LANE_DATAID,
    ),
  ]
  let result = handler.assign_turn_lanes(
    0U,
    @model.find_edge(graph, 0U, 1U),
    input,
  )
  assert_eq(result, input)
  result[0].entry_allowed = false
  result.clear()
  assert_eq(input.length(), 1)
  assert_true(input[0].entry_allowed)
}

///|
test "delayed turns keep their original lanes after the approach lanes are widened" {
  let graph = @model.with_nodes(6U)
  // The approach has a right turn at node 1 and a left turn at node 2.
  for pair in [(0U, 1U), (1U, 2U), (1U, 3U), (2U, 4U), (2U, 5U)] {
    let road = @model.NodeBasedEdgeData::new()
    road.flags.road_classification.set_class(@model.PRIMARY)
    road.annotation_data = if pair == (0U, 1U) { 1U } else { 0U }
    ignore(@model.insert_edge(graph, pair.0, pair.1, road))
    road.annotation_data = 0U
    ignore(@model.insert_edge(graph, pair.1, pair.0, road))
  }
  let coordinates = [
    (-1000, 0),
    (0, 0),
    (100, 0),
    (0, -1000),
    (100, 1000),
    (1000, 0),
  ].map(pair => {
    @geo.Coordinate::new(
      @geo.FixedLongitude(pair.0),
      @geo.FixedLatitude(pair.1),
    )
  })
  let lane_id : @base.LaneDescriptionID = 0
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays(
    [],
    [
      for id in [@base.INVALID_LANE_DESCRIPTIONID, lane_id] => {
        {
          string_view_id: @base.EMPTY_STRINGVIEWID,
          lane_description_id: id,
          classes: 0,
          travel_mode: @model.TRAVEL_MODE_DRIVING,
          is_left_hand_driving: false,
        }
      }
    ],
  )
  let descriptions = @ds.ConcurrentIDMap::new()
  assert_eq(
    descriptions.concurrent_find_or_add([
      @model.left, @model.straight, @model.right,
    ]),
    0U,
  )
  let lanes = @model.transformTurnLaneMapIntoArrays(descriptions)
  let geometries = @model.CompressedEdgeContainer::new()
  let restrictions = @restriction_graph.new_restriction_map(
    @restriction_graph.construct_restriction_graph([]),
  )
  let obstacles = @osm_ext.ObstacleMap::new()
  obstacles.sort()
  let analysis = @guidance_analysis.TurnAnalysis::new(
    graph,
    node_data,
    coordinates,
    geometries,
    restrictions,
    obstacles,
    lanes,
    @model.StringTable::new(@model.IndexedData::new([0U], [])),
    @model.SuffixTable::SuffixTable([]),
  )
  defer analysis.close()
  let ids : @model.LaneDataIdMap = []
  let handler = @guidance_analysis.TurnLaneHandler::new(
    graph, node_data, coordinates, geometries, restrictions, obstacles, lanes, descriptions,
    analysis, ids,
  )
  defer handler.close()

  let assign = fn(
    from : @base.NodeID,
    at : @base.NodeID,
  ) raise @base.Exception {
    let via = @model.find_edge(graph, from, at)
    let view = @intersection.get_connected_roads(
      graph,
      node_data,
      coordinates[:],
      geometries,
      restrictions,
      obstacles,
      lanes,
      { node: from, edge: via, },
    )
    let roads = analysis.assign_turn_types(from, via, view[:])
    handler.assign_turn_lanes(from, via, roads)
  }

  let first = assign(0U, 1U)
  assert_eq(first[0].lane_data_id, @base.INVALID_LANE_DATAID)
  assert_eq(first[1].eid, @model.find_edge(graph, 1U, 3U))
  assert_eq(ids[first[1].lane_data_id.to_int()], {
    first: @model.LaneTuple::with_values(1, 0),
    second: lane_id,
  })
  assert_eq(first[2].eid, @model.find_edge(graph, 1U, 2U))
  assert_eq(ids[first[2].lane_data_id.to_int()], {
    first: @model.LaneTuple::with_values(2, 1),
    second: lane_id,
  })

  let second = assign(1U, 2U)
  assert_eq(second[0].lane_data_id, @base.INVALID_LANE_DATAID)
  assert_eq(second[1].eid, @model.find_edge(graph, 2U, 5U))
  assert_eq(ids[second[1].lane_data_id.to_int()], {
    first: @model.LaneTuple::with_values(1, 1),
    second: lane_id,
  })
  assert_eq(second[2].eid, @model.find_edge(graph, 2U, 4U))
  assert_eq(ids[second[2].lane_data_id.to_int()], {
    first: @model.LaneTuple::with_values(1, 2),
    second: lane_id,
  })
}
