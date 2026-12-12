// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_analysis.hpp, src/guidance/turn_analysis.cpp
// Original copyright notice retained below.

///|
test "turn analysis rewrites a sharp ramp turn only when entering from a motorway" {
  let context = handler_fixture()
  let graph = context.node_based_graph
  let via = @model.find_edge(graph, 0U, 1U)
  let uturn = handler_test_road(graph, 0U, 0.0, false)
  let ramp = handler_test_road(graph, 2U, 90.0, true)
  let ramp_class = @model.get_edge_data(graph, ramp.eid).flags.road_classification
  ramp_class.set_motorway_flag(true)
  ramp_class.set_link_class(true)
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
  let view = [uturn, ramp]

  // The sharp turn goes through general turn handling.
  let from_primary = analysis.assign_turn_types(0U, via, view)
  assert_eq(
    from_primary[1].instruction,
    @model.TurnInstruction::new(@model.OnRamp, @model.Right),
  )
  @model.get_edge_data(graph, via).flags.road_classification.set_motorway_flag(
    true,
  )
  let from_motorway = analysis.assign_turn_types(0U, via, view)
  assert_eq(from_motorway, [
    handler_connected_road(uturn),
    @model.ConnectedRoad::new(
      ramp,
      @model.TurnInstruction::new(@model.OffRamp, @model.Right),
      @base.INVALID_LANE_DATAID,
    ),
  ])
}
