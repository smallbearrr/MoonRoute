// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/is_through_street.hpp

///|
test "through streets require an opposing road with a matching name and class" {
  let graph = @model.with_nodes(4U)
  let edge = @model.NodeBasedEdgeData::new()
  edge.annotation_data = 0U
  ignore(@model.insert_edge(graph, 0U, 1U, edge))
  ignore(@model.insert_edge(graph, 0U, 2U, edge))
  ignore(@model.insert_edge(graph, 0U, 3U, edge))
  let annotation : @model.NodeBasedEdgeAnnotation = {
    string_view_id: 5U,
    lane_description_id: @base.INVALID_LANE_DESCRIPTIONID,
    classes: 0,
    travel_mode: @model.TRAVEL_MODE_DRIVING,
    is_left_hand_driving: false,
  }
  let node_data = @model.EdgeBasedNodeDataContainer::from_arrays([], [
    annotation,
    { ..annotation, string_view_id: @base.EMPTY_STRINGVIEWID, },
    { ..annotation, string_view_id: 10U, },
  ])
  let names = b"MainOak"
  let string_table = @model.StringTable::new(
    @model.IndexedData::new(
      [0U, 0U, 0U, 0U, 0U, 0U, 4U, 4U, 4U, 4U, 4U, 7U, 7U, 7U, 7U, 7U],
      names[:].to_array(),
    ),
  )
  let suffixes = @model.SuffixTable::SuffixTable([])
  let uturn : @model.IntersectionViewData = {
    eid: @model.find_edge(graph, 0U, 1U),
    initial_bearing: 0.0,
    perceived_bearing: 0.0,
    segment_length: 10.0,
    entry_allowed: false,
    angle: 0.0,
  }
  let selected = {
    ..uturn,
    eid: @model.find_edge(graph, 0U, 2U),
    angle: 180.0,
  }
  let opposing = {
    ..uturn,
    eid: @model.find_edge(graph, 0U, 3U),
    angle: 336.0,
  }
  let through = (roads : ArrayView[@model.IntersectionViewData]) => {
    @intersection.is_through_street(
      1, roads, graph, node_data, string_table, suffixes,
    )
  }

  assert_false(through([uturn, selected][:]))
  assert_false(through([uturn, selected, { ..opposing, angle: 335.0, }][:]))
  assert_true(through([uturn, selected, opposing][:]))

  let roads = [uturn, selected, opposing].map(road => {
    @model.ConnectedRoad::new(
      road,
      @model.TurnInstruction::no_turn(),
      @base.INVALID_LANE_DATAID,
    )
  })
  assert_true(
    @intersection.is_through_street(
      1,
      roads[:],
      graph,
      node_data,
      string_table,
      suffixes,
    ),
  )

  let opposing_edge = @model.get_edge_data(graph, opposing.eid)
  opposing_edge.flags.road_classification.set_number_of_lanes(2)
  assert_true(through([uturn, selected, opposing][:]))
  opposing_edge.flags.road_classification.set_class(@model.PRIMARY)
  assert_false(through([uturn, selected, opposing][:]))
  opposing_edge.flags.road_classification.set_class(@model.CONNECTIVITY)
  opposing_edge.annotation_data = 2U
  assert_false(through([uturn, selected, opposing][:]))
  opposing_edge.annotation_data = 0U
  @model.get_edge_data(graph, selected.eid).annotation_data = 1U
  assert_false(through([uturn, selected, opposing][:]))
}
