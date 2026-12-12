// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/sliproad_handler.hpp, src/guidance/sliproad_handler.cpp

///|
/// Detects roads that shortcut a turn at the next intersection.
pub struct SliproadHandler {
  priv context : IntersectionHandlerContext
  priv coordinate_extractor : @intersection.CoordinateExtractor
}

///|
pub fn SliproadHandler::new(
  context : IntersectionHandlerContext,
) -> SliproadHandler {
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
pub fn SliproadHandler::can_process(
  _self : SliproadHandler,
  _node : @base.NodeID,
  _via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Bool {
  intersection.length() > 2
}

///|
pub impl IntersectionHandler for SliproadHandler with fn can_process(
  self,
  node,
  via_edge,
  intersection,
) {
  self.can_process(node, via_edge, intersection)
}

///|
pub impl IntersectionHandler for SliproadHandler with fn process_owned(
  self,
  _node,
  source_edge,
  intersection,
) {
  // The caller checks that the intersection has more than two roads.
  let context = self.context
  let graph = context.node_based_graph
  let start = @model.get_target(graph, source_edge)
  guard self.get_obvious_index_with_sliproads(
      source_edge,
      intersection[:],
      start,
    )
    is Some(obvious) else {
    return intersection
  }
  let main_road = intersection[obvious]
  if !self.road_continues(source_edge, main_road.eid) ||
    !intersection.any(road => self.is_potential_link(main_road, road)) ||
    self.next_intersection_is_too_far_away(start, main_road.eid) {
    return intersection
  }

  guard context.get_next_intersection(start, main_road.eid) is Some(main) else {
    return intersection
  }
  if @model.is_dead_end(main.intersection[:]) || start == main.node {
    return intersection
  }
  let target_name_ids = main.intersection.map(road => {
    context.annotation(context.edge_data(road.eid)).string_view_id
  })

  let mut sliproad_found = false
  let right_of_main = (obvious - 1) % intersection.length()
  let left_of_main = (obvious + 1) % intersection.length()
  for road_index in 1..<intersection.length() {
    if road_index != left_of_main && road_index != right_of_main {
      continue
    }
    let sliproad = intersection[road_index]
    let sliproad_data = context.edge_data(sliproad.eid)
    let is_left = road_index > obvious
    let crossing = if is_left {
      @model.get_leftmost_road(main.intersection[:])
    } else {
      @model.get_rightmost_road(main.intersection[:])
    }
    let sliproad_class = sliproad_data.flags.road_classification
    if context.edge_data(crossing.eid).reversed ||
      sliproad_class.is_low_priority_road_class() ||
      sliproad_data.reversed ||
      !self.is_potential_link(main_road, sliproad) {
      continue
    }

    // Follow the shortcut across artificial degree-two intersections.
    let finder = @intersection.IntersectionFinderAccumulator::new(
      10,
      graph,
      context.node_data_container,
      context.node_coordinates,
      context.compressed_geometries,
      context.node_restriction_map,
      context.obstacle_nodes,
      context.turn_lanes_data,
    )
    let selector = @intersection.SkipObstacleRoadSelector::{ }
    ignore(
      context.graph_walker.traverse_road(start, sliproad.eid, finder, selector),
    )
    let sliproad_edge = finder.via_edge_id
    let target = finder.intersection
    if @model.is_dead_end(target[:]) {
      continue
    }

    // A non-dead-end intersection has at least one allowed turn.
    let first_valid = target.search_by(road => road.entry_allowed).unwrap()
    if !self.all_same_mode(source_edge, sliproad.eid, target[first_valid].eid) ||
      target.length() < 3 ||
      target.length() > 4 {
      continue
    }
    let target_node = @model.get_target(graph, sliproad_edge)
    if start == main.node || start == target_node || main.node == target_node {
      continue
    }
    if target.length() == 4 &&
      !self.matches_four_road_target(
        main.intersection[:],
        target[:],
        target_node,
        crossing,
        is_left,
      ) {
      continue
    }

    if @model.find_eid(target[:], sliproad_edge) is Some(index) &&
      @intersection.is_through_street(
        index,
        target[:],
        graph,
        context.node_data_container,
        context.string_table,
        context.street_name_suffix_table,
      ) {
      continue
    }
    guard context.find_obvious_turn(sliproad_edge, target[:])
      is Some(onto_index) else {
      continue
    }
    let onto = target[onto_index]
    let narrow_exit = @geo.angular_deviation(onto.angle, @model.STRAIGHT_ANGLE) <=
      2.0 * @model.NARROW_TURN_ANGLE
    if !narrow_exit || context.edge_data(onto.eid).flags.roundabout {
      continue
    }

    if !self.has_valid_curvature(
        start,
        sliproad_edge,
        main.node,
        crossing,
        is_left,
        sliproad_class,
      ) {
      continue
    }
    let threshold = scaled_sliproad_threshold(
      @model.MAX_SLIPROAD_THRESHOLD.to_double(),
      sliproad_class,
    )
    if !self.is_valid_sliproad_area(
        threshold * threshold,
        start,
        main.node,
        target_node,
      ) {
      continue
    }

    for candidate in target {
      if !self.matches_sliproad_names(
          main_road.eid,
          sliproad_data,
          candidate.eid,
          target_name_ids[:],
        ) {
        continue
      }
      if sliproad_class.is_link_class() &&
        context.edge_data(candidate.eid).flags.road_classification.is_link_class() {
        continue
      }
      if self.connects_to_main_intersection(
          candidate,
          crossing,
          target_node,
          main.node,
        ) {
        sliproad.instruction = {
          ..sliproad.instruction,
          type_: @model.Sliproad,
        }
        sliproad_found = true
        break
      }
    }
  }

  if sliproad_found && main_road.instruction.type_ == @model.Fork {
    if context.is_same_name(source_edge, main_road.eid) {
      let turn_type = if @geo.angular_deviation(
          main_road.angle,
          @model.STRAIGHT_ANGLE,
        ) <
        5.0 {
        @model.Suppressed
      } else {
        @model.Continue
      }
      main_road.instruction = @model.TurnInstruction::new(
        turn_type,
        @model.getTurnDirection(main_road.angle),
      )
    } else {
      let name_id = context.annotation(context.edge_data(main_road.eid)).string_view_id
      if !context.string_table.get_name_for_id(name_id).is_empty() {
        main_road.instruction = @model.TurnInstruction::new(
          @model.NewName,
          @model.getTurnDirection(main_road.angle),
        )
      } else {
        main_road.instruction = {
          ..main_road.instruction,
          type_: @model.Suppressed,
        }
      }
    }
  }
  intersection
}

///|
fn SliproadHandler::is_potential_link(
  self : SliproadHandler,
  main_road : @model.ConnectedRoad,
  road : @model.ConnectedRoad,
) -> Bool {
  if !road.entry_allowed || @model.hasRoundaboutType(road.instruction) {
    return false
  }
  let narrow = @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE) <=
    2.0 * @model.NARROW_TURN_ANGLE
  let same_angle = @geo.angular_deviation(main_road.angle, road.angle) <=
    2.220446049250313e-16
  narrow && !same_angle && !self.context.edge_data(road.eid).flags.roundabout
}

///|
fn SliproadHandler::get_obvious_index_with_sliproads(
  self : SliproadHandler,
  source_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
  at : @base.NodeID,
) -> Int32? raise @base.Exception {
  // The incoming edge and current node come from the graph.
  let context = self.context
  if context.find_obvious_turn(source_edge, intersection) is Some(index) {
    return Some(index)
  }
  if intersection.length() != 3 ||
    intersection[1].instruction.type_ != @model.Fork ||
    intersection[2].instruction.type_ != @model.Fork {
    return None
  }
  let first = context.get_next_intersection(
    at,
    @model.get_rightmost_road(intersection).eid,
  )
  let second = context.get_next_intersection(
    at,
    @model.get_leftmost_road(intersection).eid,
  )
  guard (first, second) is (Some(first), Some(second)) else { return None }
  if @model.is_dead_end(first.intersection[:]) ||
    @model.is_dead_end(second.intersection[:]) {
    return None
  }
  if can_be_sliproad_target(first.intersection[:]) && at != second.node {
    return Some(2)
  }
  if can_be_sliproad_target(second.intersection[:]) && at != first.node {
    return Some(1)
  }
  None
}

///|
fn can_be_sliproad_target(
  intersection : ArrayView[@model.IntersectionViewData],
) -> Bool {
  intersection.length() == 3 &&
  !intersection[0].entry_allowed &&
  !(intersection[1].entry_allowed && intersection[2].entry_allowed)
}

///|
fn SliproadHandler::next_intersection_is_too_far_away(
  self : SliproadHandler,
  start : @base.NodeID,
  onto : @base.EdgeID,
) -> Bool raise @base.Exception {
  // Both traversal endpoints come from the graph.
  let context = self.context
  let threshold = scaled_sliproad_threshold(
    @model.MAX_SLIPROAD_THRESHOLD.to_double(),
    context.edge_data(onto).flags.road_classification,
  )
  let accumulator = @intersection.DistanceToNextIntersectionAccumulator::new(
    self.coordinate_extractor,
    context.node_based_graph,
    threshold,
  )
  let selector = @intersection.SkipObstacleRoadSelector::{ }
  ignore(context.graph_walker.traverse_road(start, onto, accumulator, selector))
  accumulator.too_far_away
}

///|
fn SliproadHandler::road_continues(
  self : SliproadHandler,
  current : @base.EdgeID,
  next : @base.EdgeID,
) -> Bool {
  let context = self.context
  let current_data = context.edge_data(current)
  let next_data = context.edge_data(next)
  let current_annotation = context.annotation(current_data)
  let next_annotation = context.annotation(next_data)
  let same_class = current_data.flags.road_classification ==
    next_data.flags.road_classification
  let same_mode = current_annotation.travel_mode == next_annotation.travel_mode
  let current_name = current_annotation.string_view_id
  let next_name = next_annotation.string_view_id
  let same_name = current_name != @base.EMPTY_STRINGVIEWID &&
    next_name != @base.EMPTY_STRINGVIEWID &&
    !context.name_changes(current_name, next_name)
  same_class && same_mode && same_name
}

///|
fn SliproadHandler::all_same_mode(
  self : SliproadHandler,
  source : @base.EdgeID,
  sliproad : @base.EdgeID,
  target : @base.EdgeID,
) -> Bool {
  let context = self.context
  let source_mode = context.annotation(context.edge_data(source)).travel_mode
  let sliproad_mode = context.annotation(context.edge_data(sliproad)).travel_mode
  let target_mode = context.annotation(context.edge_data(target)).travel_mode
  source_mode == sliproad_mode && target_mode == sliproad_mode
}

///|
fn is_sharp_sliproad_turn(angle : Double) -> Bool {
  let direction = @model.getTurnDirection(angle)
  direction == @model.SharpRight || direction == @model.SharpLeft
}

///|
fn SliproadHandler::matches_four_road_target(
  self : SliproadHandler,
  main : ArrayView[@model.IntersectionViewData],
  target : ArrayView[@model.IntersectionViewData],
  target_node : @base.NodeID,
  crossing : @model.IntersectionViewData,
  is_left : Bool,
) -> Bool {
  let graph = self.context.node_based_graph
  if main.length() < 3 || target_node != @model.get_target(graph, crossing.eid) {
    return false
  }
  let next_to_crossing = if is_left { main.length() - 2 } else { 2 }
  let common_node = @model.get_target(graph, main[next_to_crossing].eid)
  target.any(road => {
    common_node == @model.get_target(graph, road.eid) &&
    is_sharp_sliproad_turn(road.angle)
  })
}

///|
fn SliproadHandler::has_valid_curvature(
  self : SliproadHandler,
  start : @base.NodeID,
  sliproad_edge : @base.EdgeID,
  main_node : @base.NodeID,
  crossing : @model.IntersectionViewData,
  is_left : Bool,
  sliproad_class : @model.RoadClassification,
) -> Bool raise @base.Exception {
  let coordinates = self.coordinate_extractor.get_forward_coordinates_along_road(
    start, sliproad_edge,
  )
  if coordinates.length() < 2 {
    return false
  }
  let last = coordinates.length() - 1
  let first_coordinate = coordinates[0]
  let last_coordinate = coordinates[last]
  let curves_inward = coordinates[1:last].all(coordinate => {
    @geo.is_ccw(first_coordinate, coordinate, last_coordinate) == is_left
  })
  let deviation = @geo.angular_deviation(crossing.angle, @model.STRAIGHT_ANGLE)
  let node_coordinates = self.context.node_coordinates
  let length = @geo.great_circle_distance(
    node_coordinates[start.reinterpret_as_int()],
    node_coordinates[main_node.reinterpret_as_int()],
  )
  if length >= 3.0 {
    if !curves_inward ||
      (deviation > 180.0 - 40.0 && !sliproad_class.is_link_class()) {
      return false
    }
  }
  true
}

///|
fn SliproadHandler::is_valid_sliproad_area(
  self : SliproadHandler,
  max_area : Double,
  start : @base.NodeID,
  main : @base.NodeID,
  target : @base.NodeID,
) -> Bool {
  let coordinates = self.context.node_coordinates
  let first = coordinates[start.reinterpret_as_int()]
  let second = coordinates[main.reinterpret_as_int()]
  let third = coordinates[target.reinterpret_as_int()]
  let length = @geo.great_circle_distance(first, second)
  let height = @geo.great_circle_distance(second, third)
  let area = length * height / 2.0
  !(area < 3.0 || area > max_area)
}

///|
fn scaled_sliproad_threshold(
  maximum : Double,
  classification : @model.RoadClassification,
) -> Double {
  let factor = match classification.get_priority() {
    @model.MOTORWAY => 1.0
    @model.TRUNK | @model.PRIMARY => 0.8
    @model.SECONDARY => 0.6
    @model.TERTIARY => 0.5
    @model.MAIN_RESIDENTIAL => 0.4
    @model.SIDE_RESIDENTIAL
    | @model.MOTORWAY_LINK
    | @model.TRUNK_LINK
    | @model.PRIMARY_LINK
    | @model.SECONDARY_LINK
    | @model.TERTIARY_LINK
    | @model.LINK_ROAD => 0.3
    _ => 0.1
  }
  // Every factor is at most one.
  maximum * factor
}

///|
fn SliproadHandler::matches_sliproad_names(
  self : SliproadHandler,
  main_edge : @base.EdgeID,
  sliproad_data : @model.NodeBasedEdgeData,
  candidate_edge : @base.EdgeID,
  target_name_ids : ArrayView[@base.StringViewID],
) -> Bool {
  let context = self.context
  let candidate_name = context.annotation(context.edge_data(candidate_edge)).string_view_id
  if target_name_ids.all(name => context.name_changes(name, candidate_name)) {
    return false
  }

  // Keep both announcements when entering and leaving a named non-link road.
  let main_name = context.annotation(context.edge_data(main_edge)).string_view_id
  let sliproad_name = context.annotation(sliproad_data).string_view_id
  let table = context.string_table
  let main_empty = table.get_name_for_id(main_name).is_empty()
  let sliproad_empty = table.get_name_for_id(sliproad_name).is_empty()
  let candidate_empty = table.get_name_for_id(candidate_name).is_empty()
  !(!sliproad_data.flags.road_classification.is_link_class() &&
  !sliproad_empty &&
  !main_empty &&
  !candidate_empty &&
  context.name_changes(main_name, sliproad_name) &&
  context.name_changes(sliproad_name, candidate_name))
}

///|
fn SliproadHandler::connects_to_main_intersection(
  self : SliproadHandler,
  candidate : @model.IntersectionViewData,
  crossing : @model.IntersectionViewData,
  target_node : @base.NodeID,
  main_node : @base.NodeID,
) -> Bool raise @base.Exception {
  let context = self.context
  let graph = context.node_based_graph
  let candidate_target = @model.get_target(graph, candidate.eid)
  if candidate_target == main_node ||
    (
      candidate_target == @model.get_target(graph, crossing.eid) &&
      @geo.angle_between(
        candidate.perceived_bearing,
        crossing.perceived_bearing,
      ) <
      @model.FUZZY_ANGLE_DIFFERENCE &&
      is_sharp_sliproad_turn(candidate.angle)
    ) {
    return true
  }
  let next = @intersection.get_connected_roads(
    graph,
    context.node_data_container,
    context.node_coordinates[:],
    context.compressed_geometries,
    context.node_restriction_map,
    context.obstacle_nodes,
    context.turn_lanes_data,
    { node: target_node, edge: candidate.eid, },
    use_close_coordinate=false,
  )
  @model.is_obstacle(next[:]) &&
  @model.get_target(graph, next[1].eid) == main_node
}
