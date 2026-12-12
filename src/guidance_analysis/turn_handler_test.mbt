// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_handler.hpp, src/guidance/turn_handler.cpp

///|
test "turn handler leaves dead ends alone and classifies both roads at a continuation" {
  let context = handler_fixture()
  let graph = context.node_based_graph
  let via = @model.find_edge(graph, 0U, 1U)
  let handler = @guidance_analysis.TurnHandler::new(context)
  let uturn = handler_connected_road(handler_test_road(graph, 0U, 0.0, true))
  let straight = handler_connected_road(
    handler_test_road(graph, 2U, 180.0, true),
  )
  assert_true(handler.can_process(0U, via, [uturn, straight]))
  let dead_end = @guidance_analysis.process(handler, 0U, via, [uturn])
  assert_eq(dead_end[0].instruction, @model.TurnInstruction::invalid())

  let continuation = @guidance_analysis.process(handler, 0U, via, [
    uturn, straight,
  ])
  assert_eq(
    continuation[0].instruction,
    @model.TurnInstruction::new(@model.Continue, @model.UTurn),
  )
  assert_eq(
    continuation[1].instruction,
    @model.TurnInstruction::new(@model.NoTurn, @model.Straight),
  )
  assert_eq(uturn.instruction, @model.TurnInstruction::invalid())
  assert_eq(straight.instruction, @model.TurnInstruction::invalid())
}

///|
test "turn handler distinguishes a fork from an end of road" {
  let context = handler_fixture()
  let graph = context.node_based_graph
  let via = @model.find_edge(graph, 0U, 1U)
  let handler = @guidance_analysis.TurnHandler::new(context)
  let uturn = handler_connected_road(handler_test_road(graph, 0U, 0.0, false))
  let fork = @guidance_analysis.process(handler, 0U, via, [
    uturn,
    handler_connected_road(handler_test_road(graph, 2U, 150.0, true)),
    handler_connected_road(handler_test_road(graph, 3U, 210.0, true)),
  ])
  assert_eq(
    fork[1].instruction,
    @model.TurnInstruction::new(@model.Fork, @model.SlightRight),
  )
  assert_eq(
    fork[2].instruction,
    @model.TurnInstruction::new(@model.Fork, @model.SlightLeft),
  )

  let end_of_road = @guidance_analysis.process(handler, 0U, via, [
    uturn,
    handler_connected_road(handler_test_road(graph, 2U, 90.0, true)),
    handler_connected_road(handler_test_road(graph, 3U, 270.0, true)),
  ])
  assert_eq(
    end_of_road[1].instruction,
    @model.TurnInstruction::new(@model.EndOfRoad, @model.Right),
  )
  assert_eq(
    end_of_road[2].instruction,
    @model.TurnInstruction::new(@model.EndOfRoad, @model.Left),
  )
}

///|
test "turn handler resolves a left turn conflict and restores the intersection order" {
  let context = handler_fixture()
  let graph = context.node_based_graph
  let extra_node = @model.insert_node(graph)
  let extra_data = @model.get_edge_data(graph, @model.find_edge(graph, 1U, 3U))
  ignore(@model.insert_edge(graph, 1U, extra_node, extra_data))
  let via = @model.find_edge(graph, 0U, 1U)
  let handler = @guidance_analysis.TurnHandler::new(context)
  let roads = [
    handler_test_road(graph, 0U, 0.0, false),
    handler_test_road(graph, 2U, 180.0, true),
    handler_test_road(graph, 3U, 270.0, true),
    handler_test_road(graph, extra_node, 290.0, true),
  ].map(handler_connected_road)
  let processed = @guidance_analysis.process(handler, 0U, via, roads)
  assert_eq(
    processed.map(road => (road.eid, road.angle)),
    roads.map(road => (road.eid, road.angle)),
  )
  assert_eq(
    processed[1].instruction,
    @model.TurnInstruction::new(@model.Suppressed, @model.Straight),
  )
  assert_eq(
    processed[2].instruction,
    @model.TurnInstruction::new(@model.Continue, @model.Left),
  )
  assert_eq(
    processed[3].instruction,
    @model.TurnInstruction::new(@model.Continue, @model.SharpLeft),
  )
}
