// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/intersection_handler.hpp, src/guidance/intersection_handler.cpp

///|
fn handler_fixture() -> @guidance_analysis.IntersectionHandlerContext raise @base.Exception {
  let graph = @model.with_nodes(4U)
  let data = @model.NodeBasedEdgeData::new()
  data.annotation_data = 0U
  data.flags.road_classification.set_class(@model.PRIMARY)
  data.flags.road_classification.set_number_of_lanes(2)
  ignore(@model.insert_edge(graph, 0U, 1U, data))
  ignore(@model.insert_edge(graph, 1U, 0U, data))
  ignore(@model.insert_edge(graph, 1U, 2U, data))
  ignore(@model.insert_edge(graph, 1U, 3U, data))
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays([], [
    {
      string_view_id: 5U,
      lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
      classes: 0,
      travel_mode: @model.TRAVEL_MODE_DRIVING,
      is_left_hand_driving: false,
    },
  ])
  let names = @model.StringTable::new(
    @model.IndexedData::new(
      [0U, 0U, 0U, 0U, 0U, 0U, 4U, 4U, 4U, 4U, 4U],
      b"Main"[:].to_array(),
    ),
  )
  @guidance_analysis.IntersectionHandlerContext::new(
    graph,
    node_data,
    [],
    @model.CompressedEdgeContainer::new(),
    @restriction_graph.new_restriction_map(
      @restriction_graph.construct_restriction_graph([]),
    ),
    @osm_ext.ObstacleMap::new(),
    { offsets: [], masks: [], },
    names,
    @model.SuffixTable::SuffixTable([]),
  )
}

///|
fn handler_test_road(
  graph : @model.NodeBasedDynamicGraph,
  target : @base.NodeID,
  angle : Double,
  entry_allowed : Bool,
) -> @model.IntersectionViewData {
  {
    eid: @model.find_edge(graph, 1U, target),
    initial_bearing: angle,
    perceived_bearing: angle,
    segment_length: 10.0,
    angle,
    entry_allowed,
  }
}

///|
fn handler_connected_road(
  view : @model.IntersectionViewData,
) -> @model.ConnectedRoad {
  @model.ConnectedRoad::new(
    view,
    @model.TurnInstruction::invalid(),
    @base.INVALID_LANE_DATAID,
  )
}

///|
struct TrivialTurnHandler {
  context : @guidance_analysis.IntersectionHandlerContext
}

///|
impl @guidance_analysis.IntersectionHandler for TrivialTurnHandler with fn can_process(
  _self,
  _node,
  _via_edge,
  _intersection,
) {
  true
}

///|
impl @guidance_analysis.IntersectionHandler for TrivialTurnHandler with fn process_owned(
  self,
  _node,
  via_edge,
  intersection,
) {
  self.context.assign_trivial_turns(
    via_edge,
    intersection,
    1,
    intersection.length(),
  )
  intersection
}

///|
test "processing an intersection leaves the original road instructions intact" {
  let context = handler_fixture()
  let graph = context.node_based_graph
  let via = @model.find_edge(graph, 0U, 1U)
  let roads = [
    handler_test_road(graph, 0U, 0.0, false),
    handler_test_road(graph, 2U, 90.0, true),
    handler_test_road(graph, 3U, 180.0, true),
  ].map(handler_connected_road)
  let handler : TrivialTurnHandler = { context, }
  ignore(@guidance_analysis.process(handler, 0U, via, roads))
  assert_eq(roads[2].instruction, @model.TurnInstruction::invalid())

  let processed = @guidance_analysis.process(handler, 0U, via, roads)
  assert_eq(
    processed[2].instruction,
    @model.TurnInstruction::new(@model.Continue, @model.Straight),
  )
  for road in roads {
    assert_eq(road.instruction, @model.TurnInstruction::invalid())
  }
}

///|
test "an obvious turn rejects a change of roundabout status" {
  let handler = handler_fixture()
  let graph = handler.node_based_graph
  let via = @model.find_edge(graph, 0U, 1U)
  let views = [
    handler_test_road(graph, 0U, 0.0, false),
    handler_test_road(graph, 2U, 90.0, true),
    handler_test_road(graph, 3U, 180.0, true),
  ]
  let roads = views.map(handler_connected_road)
  assert_eq(handler.find_obvious_turn(via, views[:]), Some(2))
  assert_eq(handler.find_obvious_turn(via, roads[:]), Some(2))

  let straight = @model.get_edge_data(graph, views[2].eid)
  straight.flags = { ..straight.flags, roundabout: true, }
  assert_eq(handler.find_obvious_turn(via, views[:]), None)
  assert_eq(handler.find_obvious_turn(via, roads[:]), None)
}

///|
test "a forbidden fork branch keeps its instruction and the other branches use their priorities" {
  let handler = handler_fixture()
  let graph = handler.node_based_graph
  let via = @model.find_edge(graph, 0U, 1U)
  let left = handler_connected_road(handler_test_road(graph, 3U, 180.0, true))
  let center = handler_connected_road(
    handler_test_road(graph, 0U, 160.0, false),
  )
  let right = handler_connected_road(handler_test_road(graph, 2U, 140.0, true))
  @model.get_edge_data(graph, right.eid).flags.road_classification.set_low_priority_flag(
    true,
  )

  handler.assign_fork_three_way(via, left, center, right)
  assert_eq(
    left.instruction,
    @model.TurnInstruction::new(@model.Suppressed, @model.SlightLeft),
  )
  assert_eq(center.instruction, @model.TurnInstruction::invalid())
  assert_eq(
    right.instruction,
    @model.TurnInstruction::new(@model.Turn, @model.SlightRight),
  )
}
