// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_analysis.hpp, src/guidance/turn_analysis.cpp
// Original copyright notice retained below.

///|
pub struct TurnAnalysis {
  priv context : IntersectionHandlerContext
  priv roundabout_handler : RoundaboutHandler
  priv motorway_handler : MotorwayHandler
  priv turn_handler : TurnHandler
  priv sliproad_handler : SliproadHandler
  priv suppress_mode_handler : SuppressModeHandler
  priv driveway_handler : DrivewayHandler
  priv statistics_handler : StatisticsHandler
}

///|
pub fn TurnAnalysis::new(
  node_based_graph : @model.NodeBasedDynamicGraph,
  node_data_container : @model.EdgeBasedNodeDataContainer,
  node_coordinates : Array[@geo.Coordinate],
  compressed_geometries : @model.CompressedEdgeContainer,
  node_restriction_map : @restriction_graph.RestrictionMap,
  obstacle_nodes : @osm_ext.ObstacleMap,
  turn_lanes_data : @model.TurnLanesIndexedArray,
  string_table : @model.StringTable,
  street_name_suffix_table : @model.SuffixTable,
) -> TurnAnalysis {
  let context = IntersectionHandlerContext::new(
    node_based_graph, node_data_container, node_coordinates, compressed_geometries,
    node_restriction_map, obstacle_nodes, turn_lanes_data, string_table, street_name_suffix_table,
  )
  {
    context,
    roundabout_handler: RoundaboutHandler::new(context),
    motorway_handler: MotorwayHandler::new(context),
    turn_handler: TurnHandler::new(context),
    sliproad_handler: SliproadHandler::new(context),
    suppress_mode_handler: SuppressModeHandler::new(context),
    driveway_handler: DrivewayHandler::new(context),
    statistics_handler: StatisticsHandler::new(context),
  }
}

///|
/// Assigns turn instructions to the roads in the intersection view.
pub fn TurnAnalysis::assign_turn_types(
  self : TurnAnalysis,
  from_node : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection_view : ArrayView[@model.IntersectionViewData],
) -> @model.Intersection raise @base.Exception {
  let intersection = [
    for road in intersection_view => {
      @model.ConnectedRoad::new(
        road,
        @model.TurnInstruction::invalid(),
        @base.INVALID_LANE_DATAID,
      )
    }
  ]
  if self.suppress_mode_handler.can_process(
      from_node,
      via_edge,
      intersection[:],
    ) {
    return IntersectionHandler::process_owned(
      self.suppress_mode_handler,
      from_node,
      via_edge,
      intersection,
    )
  }

  let intersection = if self.roundabout_handler.can_process(
      from_node,
      via_edge,
      intersection[:],
    ) {
    IntersectionHandler::process_owned(
      self.roundabout_handler,
      from_node,
      via_edge,
      intersection,
    )
  } else {
    self.set_turn_types(from_node, intersection)
    if self.driveway_handler.can_process(from_node, via_edge, intersection[:]) {
      IntersectionHandler::process_owned(
        self.driveway_handler,
        from_node,
        via_edge,
        intersection,
      )
    } else if self.motorway_handler.can_process(
        from_node,
        via_edge,
        intersection[:],
      ) {
      IntersectionHandler::process_owned(
        self.motorway_handler,
        from_node,
        via_edge,
        intersection,
      )
    } else {
      @base.assertion(
        self.turn_handler.can_process(from_node, via_edge, intersection[:]),
        "expected the turn handler to process the intersection",
      )
      IntersectionHandler::process_owned(
        self.turn_handler,
        from_node,
        via_edge,
        intersection,
      )
    }
  }

  let intersection = if self.sliproad_handler.can_process(
      from_node,
      via_edge,
      intersection[:],
    ) {
    IntersectionHandler::process_owned(
      self.sliproad_handler,
      from_node,
      via_edge,
      intersection,
    )
  } else {
    intersection
  }

  if self.context.road_class(via_edge).is_motorway_class() {
    for road in intersection {
      if road.instruction.type_ == @model.OnRamp {
        road.instruction = { ..road.instruction, type_: @model.OffRamp, }
      }
    }
  }

  if self.statistics_handler.can_process(from_node, via_edge, intersection[:]) {
    IntersectionHandler::process_owned(
      self.statistics_handler,
      from_node,
      via_edge,
      intersection,
    )
  } else {
    intersection
  }
}

///|
/// Emits the final turn instruction histograms once. Call with defer for a scoped analysis.
pub fn TurnAnalysis::close(self : TurnAnalysis) -> Unit {
  self.statistics_handler.close()
}

///|
fn TurnAnalysis::set_turn_types(
  self : TurnAnalysis,
  from_node : @base.NodeID,
  intersection : @model.Intersection,
) -> Unit {
  for road in intersection {
    if !road.entry_allowed {
      continue
    }
    let target = @model.get_target(self.context.node_based_graph, road.eid)
    road.instruction = if target == from_node {
      @model.TurnInstruction::new(@model.Continue, @model.UTurn)
    } else {
      @model.TurnInstruction::new(
        @model.Turn,
        @model.getTurnDirection(road.angle),
      )
    }
  }
}
