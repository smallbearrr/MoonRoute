// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/roundabout_handler.hpp, src/guidance/roundabout_handler.cpp

///|
priv struct RoundaboutFlags {
  on_roundabout : Bool
  can_enter : Bool
  can_exit_separately : Bool
}

///|
pub struct RoundaboutHandler {
  priv context : IntersectionHandlerContext
  priv coordinate_extractor : @intersection.CoordinateExtractor
}

///|
pub fn RoundaboutHandler::new(
  context : IntersectionHandlerContext,
) -> RoundaboutHandler {
  {
    context,
    coordinate_extractor: @intersection.CoordinateExtractor::new(
      context.node_based_graph,
      context.compressed_geometries,
      context.node_coordinates,
    ),
  }
}

///|
pub fn RoundaboutHandler::can_process(
  self : RoundaboutHandler,
  from_node : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Bool raise @base.Exception {
  let flags = self.get_roundabout_flags(from_node, via_edge, intersection)
  if !flags.on_roundabout && !flags.can_enter {
    return false
  }
  let center = @model.get_target(self.context.node_based_graph, via_edge)
  self.get_roundabout_type(center) != @model.RoundaboutType::None
}

///|
pub impl IntersectionHandler for RoundaboutHandler with fn can_process(
  self,
  node,
  via_edge,
  intersection,
) {
  self.can_process(node, via_edge, intersection)
}

///|
pub impl IntersectionHandler for RoundaboutHandler with fn process_owned(
  self,
  from_node,
  via_edge,
  intersection,
) {
  let flags = self.get_roundabout_flags(from_node, via_edge, intersection)
  let center = @model.get_target(self.context.node_based_graph, via_edge)
  let roundabout_type = self.get_roundabout_type(center)
  self.handle_roundabout(roundabout_type, via_edge, flags, intersection)
  intersection
}

///|
fn is_roundabout_edge(flags : @model.NodeBasedEdgeClassification) -> Bool {
  flags.roundabout || flags.circular
}

///|
fn RoundaboutHandler::get_roundabout_flags(
  self : RoundaboutHandler,
  from_node : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> RoundaboutFlags {
  let context = self.context
  let incoming = context.edge_data(via_edge)
  let on_roundabout = is_roundabout_edge(incoming.flags)
  let left_hand_driving = context.annotation(incoming).is_left_hand_driving
  let mut can_enter = false
  let mut can_exit_separately = false
  for offset in 0..<intersection.length() {
    let index = if left_hand_driving {
      intersection.length() - 1 - offset
    } else {
      offset
    }
    let road = intersection[index]
    let edge = context.edge_data(road.eid)
    if edge.reversed || !road.entry_allowed {
      continue
    }
    if is_roundabout_edge(edge.flags) {
      can_enter = true
    } else if @model.get_target(context.node_based_graph, road.eid) != from_node &&
      !can_enter {
      can_exit_separately = true
    }
  }
  { on_roundabout, can_enter, can_exit_separately, }
}

///|
fn RoundaboutHandler::qualifies_as_roundabout_intersection(
  self : RoundaboutHandler,
  roundabout_nodes : @hashset.HashSet[@base.NodeID],
) -> Bool raise @base.Exception {
  if roundabout_nodes.length() > 4 {
    return false
  }
  let context = self.context
  let graph = context.node_based_graph
  for node in roundabout_nodes {
    if @model.get_out_degree(graph, node) > 3 {
      return false
    }
  }

  let bearings : Array[Double] = []
  for node in roundabout_nodes {
    let adjacent = @model.get_adjacent_edge_range(graph, node).to_array()
    for edge_index in adjacent {
      let edge = edge_index.reinterpret_as_uint()
      if is_roundabout_edge(context.edge_data(edge).flags) {
        continue
      }
      let source = context.node_coordinates[node.reinterpret_as_int()]
      let mut max_lanes : Byte = 0
      for candidate in adjacent {
        let lanes = context
          .road_class(candidate.reinterpret_as_uint())
          .get_number_of_lanes()
        if lanes > max_lanes {
          max_lanes = lanes
        }
      }
      let next = self.coordinate_extractor.get_coordinate_along_road(
        node,
        edge,
        false,
        @model.get_target(graph, edge),
        max_lanes,
      )
      bearings.push(@geo.bearing(source, next))
      if source == next {
        @base.Log::new(@base.LogDebug)
        .write(
          "Zero length segment at \{@geo.to_osm_link(next)} could cause invalid roundabout exit bearings",
        )
        .flush()
      }
      break
    }
  }
  bearings.sort()
  for index in 0..<bearings.length() {
    let next_index = (index + 1) % bearings.length()
    if (bearings[next_index] - bearings[index]).abs() <=
      @model.NARROW_TURN_ANGLE {
      return false
    }
  }
  true
}

///|
fn RoundaboutHandler::get_roundabout_type(
  self : RoundaboutHandler,
  node : @base.NodeID,
) -> @model.RoundaboutType raise @base.Exception {
  let context = self.context
  let graph = context.node_based_graph
  let mut roundabout = false
  let mut circular = false
  for edge_index in @model.get_adjacent_edge_range(graph, node).to_array() {
    let flags = context.edge_data(edge_index.reinterpret_as_uint()).flags
    roundabout = roundabout || flags.roundabout
    circular = circular || flags.circular
  }
  if roundabout == circular {
    return None
  }

  let roundabout_nodes : @hashset.HashSet[@base.NodeID] = @hashset.HashSet([])
  let roundabout_names : @hashset.HashSet[@base.StringViewID] = @hashset.HashSet([],
  )
  let connected_names : @hashset.HashSet[@base.StringViewID] = @hashset.HashSet([],
  )
  let mut roundabout_length = 0.0
  let mut current = node
  while !roundabout_nodes.contains(current) {
    // Only locations with an entry or exit count toward the intersection size.
    if @model.get_out_degree(graph, current) > 2 {
      roundabout_nodes.insert(current)
    }
    let adjacent = @model.get_adjacent_edge_range(graph, current).to_array()
    if adjacent.count_if(index => {
        is_roundabout_edge(context.edge_data(index.reinterpret_as_uint()).flags)
      }) !=
      2 {
      return None
    }

    let mut next_edge = @base.SPECIAL_EDGEID
    for edge_index in adjacent {
      let edge_id = edge_index.reinterpret_as_uint()
      let edge = context.edge_data(edge_id)
      let name = context.annotation(edge).string_view_id
      if !edge.reversed &&
        edge.flags.roundabout == roundabout &&
        edge.flags.circular == circular {
        if next_edge != @base.SPECIAL_EDGEID {
          return None
        }
        if !context.string_table.get_name_for_id(name).is_empty() &&
          roundabout_names.iter().all(id => context.name_changes(id, name)) {
          roundabout_names.insert(name)
        }
        next_edge = edge_id
      } else if !is_roundabout_edge(edge.flags) {
        connected_names.insert(name)
      }
    }
    if next_edge == @base.SPECIAL_EDGEID {
      return None
    }

    let geometry = context.compressed_geometries.get_bucket_reference(next_edge)
    let mut edge_length = 0.0
    let mut last_coordinate = context.node_coordinates[current.reinterpret_as_int()]
    for segment in geometry {
      let coordinate = context.node_coordinates[segment.node_id.reinterpret_as_int()]
      edge_length += @geo.great_circle_distance(last_coordinate, coordinate)
      last_coordinate = coordinate
    }
    roundabout_length += edge_length
    current = @model.get_target(graph, next_edge)
    if current == node {
      break
    }
  }

  if roundabout_nodes.is_empty() {
    return None
  }
  if roundabout_nodes.length() == 1 && roundabout {
    return RoundaboutIntersection
  }

  let radius = roundabout_length * 0.5 * 0.31830988618379067154
  if roundabout_names.length() == 1 &&
    (
      circular ||
      (
        !connected_names.contains(roundabout_names.iter().next().unwrap()) &&
        radius > @model.MAX_ROUNDABOUT_RADIUS
      )
    ) {
    return Rotary
  }
  if circular {
    return None
  }

  if self.qualifies_as_roundabout_intersection(roundabout_nodes) &&
    radius < @model.MAX_ROUNDABOUT_INTERSECTION_RADIUS {
    RoundaboutIntersection
  } else {
    Roundabout
  }
}

///|
fn RoundaboutHandler::handle_roundabout(
  self : RoundaboutHandler,
  roundabout_type : @model.RoundaboutType,
  via_edge : @base.EdgeID,
  flags : RoundaboutFlags,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Unit {
  let context = self.context
  let graph = context.node_based_graph
  let center = @model.get_target(graph, via_edge)
  let left_hand_driving = context.annotation(context.edge_data(via_edge)).is_left_hand_driving
  let mut crossing_roundabout = false

  for offset in 0..<intersection.length() {
    let index = if left_hand_driving {
      intersection.length() - 1 - offset
    } else {
      offset
    }
    let road = intersection[index]
    let outgoing = context.edge_data(road.eid).flags
    let direction = @model.getTurnDirection(road.angle)
    let leads_around = is_roundabout_edge(outgoing)
    if flags.on_roundabout {
      road.instruction = if !leads_around {
        @model.TurnInstruction::exit_roundabout(roundabout_type, direction)
      } else if @model.get_directed_out_degree(graph, center) == 1 {
        if intersection.length() == 2 {
          @model.TurnInstruction::no_turn()
        } else {
          @model.TurnInstruction::suppressed(direction)
        }
      } else if outgoing.road_classification.is_low_priority_road_class() ||
        self.has_non_service_exit(center) {
        @model.TurnInstruction::remain_roundabout(roundabout_type, direction)
      } else {
        @model.TurnInstruction::suppressed(direction)
      }
    } else {
      if leads_around {
        crossing_roundabout = !crossing_roundabout
      }
      if !road.entry_allowed {
        continue
      }
      road.instruction = if leads_around {
        if flags.can_exit_separately {
          @model.TurnInstruction::enter_roundabout_at_exit(
            roundabout_type, direction,
          )
        } else {
          @model.TurnInstruction::enter_roundabout(roundabout_type, direction)
        }
      } else if @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE) <
        @model.FUZZY_ANGLE_DIFFERENCE &&
        crossing_roundabout {
        context.obvious_handler_instruction(via_edge, intersection, index, road)
      } else {
        @model.TurnInstruction::enter_and_exit_roundabout(
          roundabout_type, direction,
        )
      }
    }
  }
}

///|
fn RoundaboutHandler::has_non_service_exit(
  self : RoundaboutHandler,
  node : @base.NodeID,
) -> Bool {
  let context = self.context
  for
    edge_index in @model.get_adjacent_edge_range(context.node_based_graph, node).to_array() {
    let edge = context.edge_data(edge_index.reinterpret_as_uint())
    if !edge.reversed &&
      !is_roundabout_edge(edge.flags) &&
      !edge.flags.road_classification.is_low_priority_road_class() {
      return true
    }
  }
  false
}
