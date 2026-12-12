// Ported from osrm-backend v26.11.0 (BSD-2-Clause): src/guidance/sliproad_handler.cpp

///|
fn insert_sliproad_test_edge_pair(
  graph : @model.NodeBasedDynamicGraph,
  from : @base.NodeID,
  to : @base.NodeID,
  annotation : @base.AnnotationID,
  link~ : Bool = false,
) -> Unit raise @base.Exception {
  let data = @model.NodeBasedEdgeData::new()
  data.annotation_data = annotation
  data.flags.road_classification.set_class(
    if link {
      @model.PRIMARY_LINK
    } else {
      @model.PRIMARY
    },
  )
  data.flags.road_classification.set_link_class(link)
  ignore(@model.insert_edge(graph, from, to, data))
  data.reversed = true
  ignore(@model.insert_edge(graph, to, from, data))
}

///|
test "a sliproad follows a degree-two node and removes the main road fork" {
  let graph = @model.with_nodes(7U)
  // Main Road runs 0–1–2–4. The sliproad 1–6–3 shortcuts the turn 2–3.
  insert_sliproad_test_edge_pair(graph, 0U, 1U, 0U)
  insert_sliproad_test_edge_pair(graph, 1U, 2U, 0U)
  insert_sliproad_test_edge_pair(graph, 2U, 4U, 0U)
  insert_sliproad_test_edge_pair(graph, 1U, 6U, 1U, link=true)
  insert_sliproad_test_edge_pair(graph, 6U, 3U, 1U, link=true)
  insert_sliproad_test_edge_pair(graph, 2U, 3U, 1U)
  insert_sliproad_test_edge_pair(graph, 3U, 5U, 1U)
  let coordinates = [
    (-200, 0),
    (0, 0),
    (200, 0),
    (300, -120),
    (400, 0),
    (500, -200),
    (150, -60),
  ].map(pair => {
    @geo.Coordinate::new(
      @geo.FixedLongitude(pair.0),
      @geo.FixedLatitude(pair.1),
    )
  })
  let annotations : Array[@model.NodeBasedEdgeAnnotation] = [5U, 10U].map(name => {
    string_view_id: name,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_DRIVING,
    is_left_hand_driving: false,
  })
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays(
    [],
    annotations,
  )
  let names = @model.StringTable::new(
    @model.IndexedData::new(
      [0U, 0U, 0U, 0U, 0U, 0U, 4U, 4U, 4U, 4U, 4U, 9U, 9U, 9U, 9U, 9U],
      b"MainCross"[:].to_array(),
    ),
  )
  let geometries = @model.CompressedEdgeContainer::new()
  let restrictions = @restriction_graph.new_restriction_map(
    @restriction_graph.construct_restriction_graph([]),
  )
  let obstacles = @osm_ext.ObstacleMap::new()
  obstacles.sort()
  let lanes : @model.TurnLanesIndexedArray = { offsets: [], masks: [], }
  let handler = @guidance_analysis.SliproadHandler::new(
    @guidance_analysis.IntersectionHandlerContext::new(
      graph,
      node_data,
      coordinates,
      geometries,
      restrictions,
      obstacles,
      lanes,
      names,
      @model.SuffixTable::SuffixTable([]),
    ),
  )
  let via = @model.find_edge(graph, 0U, 1U)
  let views = @intersection.get_connected_roads(
    graph,
    node_data,
    coordinates[:],
    geometries,
    restrictions,
    obstacles,
    lanes,
    { node: 0U, edge: via, },
  )
  let roads = views.map(road => {
    let direction = if road.eid == @model.find_edge(graph, 1U, 2U) {
      @model.SlightLeft
    } else {
      @model.getTurnDirection(road.angle)
    }
    let instruction = if road.entry_allowed {
      @model.TurnInstruction::new(@model.Fork, direction)
    } else {
      @model.TurnInstruction::invalid()
    }
    @model.ConnectedRoad::new(road, instruction, @base.INVALID_LANE_DATAID)
  })
  let sliproad_index = @model.find_eid(
    roads[:],
    @model.find_edge(graph, 1U, 6U),
  ).unwrap()
  let main_index = @model.find_eid(roads[:], @model.find_edge(graph, 1U, 2U)).unwrap()
  assert_true(handler.can_process(0U, via, roads[:]))
  assert_false(handler.can_process(0U, via, roads[:2]))
  let processed = @guidance_analysis.process(handler, 0U, via, roads)
  assert_eq(processed[0], roads[0])
  assert_eq(processed[sliproad_index].instruction, {
    ..roads[sliproad_index].instruction,
    type_: @model.Sliproad,
  })
  assert_eq(
    processed[main_index].instruction,
    @model.TurnInstruction::new(@model.Suppressed, @model.Straight),
  )
  assert_eq(
    roads[main_index].instruction,
    @model.TurnInstruction::new(@model.Fork, @model.SlightLeft),
  )
  assert_eq(roads[sliproad_index].instruction.type_, @model.Fork)

  // A link cannot use another link at the far end to establish the shortcut.
  for edge in [@model.find_edge(graph, 2U, 3U), @model.find_edge(graph, 3U, 2U)] {
    @model.get_edge_data(graph, edge).flags.road_classification.set_link_class(
      true,
    )
  }
  assert_eq(@guidance_analysis.process(handler, 0U, via, roads), roads)
}
