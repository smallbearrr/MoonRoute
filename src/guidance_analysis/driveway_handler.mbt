// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/driveway_handler.hpp, src/guidance/driveway_handler.cpp

///|
pub struct DrivewayHandler {
  priv context : IntersectionHandlerContext
}

///|
pub fn DrivewayHandler::new(
  context : IntersectionHandlerContext,
) -> DrivewayHandler {
  { context, }
}

///|
pub fn DrivewayHandler::can_process(
  self : DrivewayHandler,
  _node : @base.NodeID,
  _via_edge : @base.EdgeID,
  intersection : ArrayView[@model.ConnectedRoad],
) -> Bool {
  if intersection.length() <= 2 {
    return false
  }
  let uturn = @model.get_uturn_road(intersection)
  if self.context.edge_data(uturn.eid).flags.road_classification.is_low_priority_road_class() {
    return false
  }
  let low_priority_count = intersection.count_if(road => {
    self.context.edge_data(road.eid).flags.road_classification.is_low_priority_road_class()
  })
  low_priority_count + 2 == intersection.length()
}

///|
pub impl IntersectionHandler for DrivewayHandler with fn can_process(
  self,
  node,
  via_edge,
  intersection,
) {
  self.can_process(node, via_edge, intersection)
}

///|
pub impl IntersectionHandler for DrivewayHandler with fn process_owned(
  self,
  _node,
  via_edge,
  intersection,
) {
  for index in 1..<intersection.length() {
    let road = intersection[index]
    if self.context.edge_data(road.eid).flags.road_classification.is_low_priority_road_class() {
      continue
    }
    if road.instruction == @model.TurnInstruction::invalid() {
      return intersection
    }

    let type_ = if self.context.is_same_name(via_edge, road.eid) {
      @model.NoTurn
    } else {
      @model.NewName
    }
    let direction = road.instruction.direction_modifier
    road.instruction = @model.TurnInstruction::new(type_, direction)
    if direction == @model.Straight {
      for side_index in 1..<intersection.length() {
        let side_road = intersection[side_index]
        if side_index == index ||
          side_road.instruction.direction_modifier != @model.Straight {
          continue
        }
        let side_direction = if side_index < index {
          @model.SlightRight
        } else {
          @model.SlightLeft
        }
        side_road.instruction = {
          ..side_road.instruction,
          direction_modifier: side_direction,
        }
      }
    }
    break
  }
  intersection
}
