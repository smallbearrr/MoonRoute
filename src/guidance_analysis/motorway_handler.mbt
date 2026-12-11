// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/motorway_handler.hpp, src/guidance/motorway_handler.cpp

///|
pub struct MotorwayHandler {
  priv context : IntersectionHandlerContext
}

///|
pub fn MotorwayHandler::new(
  context : IntersectionHandlerContext,
) -> MotorwayHandler {
  { context, }
}

///|
fn IntersectionHandlerContext::road_class(
  self : IntersectionHandlerContext,
  edge : @base.EdgeID,
) -> @model.RoadClassification {
  self.edge_data(edge).flags.road_classification
}

///|
fn IntersectionHandlerContext::obvious_handler_instruction(
  self : IntersectionHandlerContext,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
  through_index : Int32,
  road : @model.ConnectedRoad,
) -> @model.TurnInstruction {
  let through_street = @intersection.is_through_street(
    through_index,
    intersection,
    self.node_based_graph,
    self.node_data_container,
    self.string_table,
    self.street_name_suffix_table,
  )
  self.get_instruction_for_obvious(
    intersection.length(),
    via_edge,
    through_street,
    road,
  )
}

///|
pub fn MotorwayHandler::can_process(
  self : MotorwayHandler,
  _node : @base.NodeID,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Bool {
  let from_motorway = self.context.road_class(via_edge).is_motorway_class()
  let mut has_motorway = false
  let mut has_normal_roads = false
  for road in intersection {
    if road.entry_allowed &&
      @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE) > 60.0 {
      return false
    }
    let road_class = self.context.road_class(road.eid)
    if road_class.is_motorway_class() {
      has_motorway = has_motorway || road.entry_allowed
    } else if !(road_class.is_ramp_class() ||
      (from_motorway && road_class.is_link_class())) {
      has_normal_roads = true
    }
  }
  !has_normal_roads && (has_motorway || from_motorway)
}

///|
pub impl IntersectionHandler for MotorwayHandler with fn can_process(
  self,
  node,
  via_edge,
  intersection,
) {
  self.can_process(node, via_edge, intersection)
}

///|
pub impl IntersectionHandler for MotorwayHandler with fn process_owned(
  self,
  _node,
  via_edge,
  intersection,
) {
  if self.context.road_class(via_edge).is_motorway_class() {
    self.from_motorway(via_edge, intersection)
    for road in intersection {
      if road.instruction.type_ == @model.OnRamp {
        road.instruction = { ..road.instruction, type_: @model.OffRamp, }
      }
    }
  } else {
    self.from_ramp(via_edge, intersection)
  }
  intersection
}

///|
fn MotorwayHandler::continue_angle(
  self : MotorwayHandler,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Double {
  let context = self.context
  let incoming_name = context.annotation(context.edge_data(via_edge)).string_view_id
  let uturn_angle = intersection[0].angle
  for road in intersection {
    if !road.entry_allowed {
      continue
    }
    let data = context.edge_data(road.eid)
    let name = context.annotation(data).string_view_id
    let same_name = !context.name_changes(incoming_name, name)
    if road.angle != 0.0 &&
      incoming_name != @base.EMPTY_STRINGVIEWID &&
      name != @base.EMPTY_STRINGVIEWID &&
      same_name &&
      data.flags.road_classification.is_motorway_class() {
      if road.angle != uturn_angle {
        return road.angle
      }
      break
    }
  }

  let mut angle = uturn_angle
  let mut best = 180.0
  for road in intersection {
    let deviation = @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE)
    if context.road_class(road.eid).is_motorway_class() && deviation < best {
      best = deviation
      angle = road.angle
    }
  }
  angle
}

///|
fn MotorwayHandler::from_motorway(
  self : MotorwayHandler,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Unit {
  let continue_angle = self.continue_angle(via_edge, intersection)
  if continue_angle == intersection[0].angle {
    self.handle_motorway_end(via_edge, intersection)
    return
  }

  let context = self.context
  let valid_exits = @model.count_enterable(intersection)
  let motorways = intersection.filter(road => {
    road.entry_allowed && context.road_class(road.eid).is_motorway_class()
  })
  let exiting_motorways = motorways.length()
  if exiting_motorways == 0 {
    for road in intersection {
      if road.entry_allowed {
        road.instruction = @model.TurnInstruction::suppressed(
          @model.getTurnDirection(road.angle),
        )
      }
    }
  } else if exiting_motorways == 1 || exiting_motorways != valid_exits {
    if intersection.length() == 2 {
      let road = intersection[1]
      road.instruction = context.obvious_handler_instruction(
        via_edge, intersection, 1, road,
      )
      return
    }

    // Use the through-street status of the first road after the U-turn.
    for road in intersection {
      if !road.entry_allowed {
        continue
      }
      if road.angle == continue_angle {
        road.instruction = context.obvious_handler_instruction(
          via_edge, intersection, 1, road,
        )
      } else if road.angle < continue_angle || road.angle > continue_angle {
        let road_class = context.road_class(road.eid)
        let type_ = if road_class.is_ramp_class() || road_class.is_link_class() {
          @model.OffRamp
        } else {
          @model.Turn
        }
        let direction = if road.angle < continue_angle {
          if road.angle < 145.0 {
            @model.Right
          } else {
            @model.SlightRight
          }
        } else if road.angle > 215.0 {
          @model.Left
        } else {
          @model.SlightLeft
        }
        road.instruction = @model.TurnInstruction::new(type_, direction)
      }
    }
  } else {
    match motorways {
      [right, left] => context.assign_fork(via_edge, left, right)
      [right, center, left] =>
        context.assign_fork_three_way(via_edge, left, center, right)
      _ => self.fallback(intersection)
    }
  }
}

///|
fn MotorwayHandler::handle_motorway_end(
  self : MotorwayHandler,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Unit {
  let context = self.context
  match intersection {
    [_, road] =>
      road.instruction = @model.TurnInstruction::new(
        @model.NoTurn,
        @model.getTurnDirection(road.angle),
      )
    [_, right, left] =>
      if right.entry_allowed && left.entry_allowed {
        context.assign_fork(via_edge, left, right)
      } else {
        let road = if right.entry_allowed { right } else { left }
        road.instruction = @model.TurnInstruction::new(
          @model.NoTurn,
          @model.getTurnDirection(road.angle),
        )
      }
    [_, right, center, left] if context.road_class(right.eid) ==
      context.road_class(center.eid) &&
      context.road_class(center.eid) == context.road_class(left.eid) =>
      context.assign_fork_three_way(via_edge, left, center, right)
    _ =>
      if @model.count_enterable(intersection) > 0 {
        self.fallback(intersection)
      }
  }
}

///|
fn MotorwayHandler::from_ramp(
  self : MotorwayHandler,
  via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Unit {
  let context = self.context
  let num_valid_turns = @model.count_enterable(intersection)
  match intersection {
    [_, road] if num_valid_turns == 1 =>
      road.instruction = context.obvious_handler_instruction(
        via_edge, intersection, 1, road,
      )
    [_, right, left] =>
      if num_valid_turns == 1 {
        let left_name = context.annotation(context.edge_data(left.eid)).string_view_id
        let right_name = context.annotation(context.edge_data(right.eid)).string_view_id
        let same_name = !context.name_changes(left_name, right_name)
        let right_name_empty = context.string_table
          .get_name_for_id(right_name)
          .is_empty()
        let left_name_empty = context.string_table
          .get_name_for_id(left_name)
          .is_empty()
        let index = if right.entry_allowed { 1 } else { 2 }
        let road = intersection[index]
        road.instruction = if context.road_class(road.eid).is_motorway_class() &&
          !left_name_empty &&
          !right_name_empty &&
          same_name {
          let direction = if @geo.angular_deviation(
              road.angle,
              @model.STRAIGHT_ANGLE,
            ) <
            2.0 * @model.NARROW_TURN_ANGLE {
            if index == 1 {
              @model.SlightLeft
            } else {
              @model.SlightRight
            }
          } else {
            @model.getTurnDirection(road.angle)
          }
          @model.TurnInstruction::new(@model.Merge, direction)
        } else {
          context.obvious_handler_instruction(
            via_edge, intersection, index, road,
          )
        }
      } else if context.road_class(right.eid).is_motorway_class() &&
        !context.road_class(left.eid).is_motorway_class() {
        right.instruction = @model.TurnInstruction::new(
          @model.Turn,
          @model.SlightRight,
        )
        left.instruction = @model.TurnInstruction::new(
          @model.Continue,
          @model.SlightLeft,
        )
      } else {
        context.assign_fork(via_edge, left, right)
      }
    [_, _, _, _] => {
      let mut passed_highway_entry = false
      for road in intersection {
        if context.road_class(road.eid).is_motorway_class() {
          if road.entry_allowed {
            let direction = if passed_highway_entry {
              @model.SlightRight
            } else {
              @model.SlightLeft
            }
            road.instruction = @model.TurnInstruction::new(
              @model.Merge,
              direction,
            )
          } else {
            passed_highway_entry = true
          }
        } else {
          road.instruction = @model.TurnInstruction::new(
            @model.OffRamp,
            @model.getTurnDirection(road.angle),
          )
        }
      }
    }
    _ => self.fallback(intersection)
  }
}

///|
fn MotorwayHandler::fallback(
  self : MotorwayHandler,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Unit {
  for road in intersection {
    if !road.entry_allowed {
      continue
    }

    road.instruction = if self.context.road_class(road.eid).is_motorway_class() {
      let direction = if road.angle < @model.STRAIGHT_ANGLE {
        @model.SlightLeft
      } else {
        @model.SlightRight
      }
      @model.TurnInstruction::new(@model.Merge, direction)
    } else {
      let direction = if @geo.angular_deviation(
          road.angle,
          @model.STRAIGHT_ANGLE,
        ) <
        @model.FUZZY_ANGLE_DIFFERENCE {
        @model.Straight
      } else if road.angle > @model.STRAIGHT_ANGLE {
        @model.SlightLeft
      } else {
        @model.SlightRight
      }
      @model.TurnInstruction::new(@model.Turn, direction)
    }
  }
}
