// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_lane_matcher.hpp, src/guidance/turn_lane_matcher.cpp

///|
pub fn get_matching_modifier(tag : @model.Mask) -> @model.DirectionModifierEnum {
  if tag == @model.uturn {
    @model.UTurn
  } else if tag == @model.sharp_right {
    @model.SharpRight
  } else if tag == @model.right {
    @model.Right
  } else if tag == @model.slight_right {
    @model.SlightRight
  } else if tag == @model.straight ||
    tag == @model.merge_to_left ||
    tag == @model.merge_to_right {
    @model.Straight
  } else if tag == @model.slight_left {
    @model.SlightLeft
  } else if tag == @model.left {
    @model.Left
  } else if tag == @model.sharp_left {
    @model.SharpLeft
  } else {
    @model.UTurn
  }
}

///|
pub fn is_valid_match(
  tag : @model.Mask,
  instruction : @model.TurnInstruction,
) -> Bool {
  let modifier = instruction.direction_modifier_value()
  let turn_type = instruction.turn_type()
  if tag == @model.uturn {
    @model.hasLeftModifier(instruction) || modifier == @model.UTurn
  } else if tag == @model.sharp_right ||
    tag == @model.right ||
    tag == @model.slight_right {
    if turn_type == @model.Merge {
      @model.hasLeftModifier(instruction)
    } else {
      @model.leavesRoundabout(instruction) ||
      @model.hasRightModifier(instruction)
    }
  } else if tag == @model.straight {
    modifier == @model.Straight ||
    turn_type == @model.Suppressed ||
    turn_type == @model.NewName ||
    turn_type == @model.StayOnRoundabout ||
    @model.entersRoundabout(instruction) ||
    (
      (turn_type == @model.Fork || turn_type == @model.Continue) &&
      (modifier == @model.SlightLeft || modifier == @model.SlightRight)
    )
  } else if tag == @model.slight_left ||
    tag == @model.left ||
    tag == @model.sharp_left {
    if turn_type == @model.Merge {
      @model.hasRightModifier(instruction)
    } else {
      turn_type == @model.StayOnRoundabout ||
      @model.hasLeftModifier(instruction)
    }
  } else {
    false
  }
}

///|
pub fn get_matching_quality(
  tag : @model.Mask,
  road : @model.ConnectedRoad,
) -> Double {
  let ideal_angle = match get_matching_modifier(tag) {
    @model.UTurn => 0.0
    @model.SharpRight => 35.0
    @model.Right => 90.0
    @model.SlightRight => 135.0
    @model.Straight => 180.0
    @model.SlightLeft => 225.0
    @model.Left => 270.0
    _ => 315.0
  }
  @geo.angular_deviation(ideal_angle, road.angle)
}

///|
fn better_match(
  tag : @model.Mask,
  left : @model.ConnectedRoad,
  right : @model.ConnectedRoad,
) -> Bool {
  let left_valid = is_valid_match(tag, left.instruction)
  let right_valid = is_valid_match(tag, right.instruction)
  if left_valid != right_valid {
    left_valid
  } else if left.entry_allowed != right.entry_allowed {
    left.entry_allowed
  } else {
    get_matching_quality(tag, left) < get_matching_quality(tag, right)
  }
}

///|
pub fn find_best_match(
  tag : @model.Mask,
  intersection : @model.Intersection,
) -> Int32 {
  if intersection.is_empty() {
    return 0
  }
  let mut best = 0
  for index = 1; index < intersection.length(); index = index + 1 {
    if better_match(tag, intersection[index], intersection[best]) {
      best = index
    }
  }
  best
}

///|
pub fn find_best_match_for_reverse(
  neighbor_tag : @model.Mask,
  intersection : @model.Intersection,
) -> Int32 {
  let neighbor = find_best_match(neighbor_tag, intersection)
  if neighbor + 1 == intersection.length() {
    return 0
  }
  let mut best = neighbor
  for index = neighbor + 1; index < intersection.length(); index = index + 1 {
    if better_match(@model.uturn, intersection[index], intersection[best]) {
      best = index
    }
  }
  best
}

///|
pub fn can_match_trivially(
  intersection : @model.Intersection,
  lane_data : @model.LaneDataVector,
) -> Bool {
  let mut lane = 0
  if !lane_data.is_empty() &&
    lane_data[0].tag == @model.uturn &&
    !intersection.is_empty() &&
    intersection[0].entry_allowed {
    lane = 1
  }
  let mut road_index = 1
  while road_index < intersection.length() && lane < lane_data.length() {
    let road = intersection[road_index]
    if road.entry_allowed {
      if !is_valid_match(lane_data[lane].tag, road.instruction) ||
        find_best_match(lane_data[lane].tag, intersection) != road_index {
        return false
      }
      lane += 1
    }
    road_index += 1
  }
  lane == lane_data.length() ||
  (
    lane + 1 == lane_data.length() &&
    lane_data[lane_data.length() - 1].tag == @model.uturn
  )
}

///|
fn find_or_add_lane_data_id(
  lane_data_to_id : Array[@model.LaneTupleIdPair],
  key : @model.LaneTupleIdPair,
) -> @base.LaneDataID {
  for index, existing in lane_data_to_id {
    if existing == key {
      return index.to_uint16()
    }
  }
  lane_data_to_id.push(key)
  (lane_data_to_id.length() - 1).to_uint16()
}

///|
pub fn trivially_match_lanes_to_turns(
  intersection : @model.Intersection,
  lane_data : @model.LaneDataVector,
  node_based_graph : @model.NodeBasedDynamicGraph,
  lane_string_id : @base.LaneDescriptionID,
  lane_data_to_id : Array[@model.LaneTupleIdPair],
) -> @model.Intersection {
  match_lanes_to_turns(
    intersection,
    lane_data,
    node_based_graph,
    lane_string_id,
    key => find_or_add_lane_data_id(lane_data_to_id, key),
  )
}

///|
fn match_lanes_to_turns(
  intersection : @model.Intersection,
  lane_data : @model.LaneDataVector,
  node_based_graph : @model.NodeBasedDynamicGraph,
  lane_string_id : @base.LaneDescriptionID,
  intern_lane : (@model.LaneTupleIdPair) -> @base.LaneDataID,
) -> @model.Intersection {
  let intersection = intersection.copy()
  let mut road_index = 1
  let mut lane = 0
  let match_road = fn(road_index : Int32, data : @model.TurnLaneData) {
    let road = intersection[road_index]
    let key = @model.LaneTupleIdPair::{
      first: @model.LaneTuple::with_values(data.to - data.from + 1, data.from),
      second: lane_string_id,
    }
    intersection[road_index] = { ..road, lane_data_id: intern_lane(key), }
  }
  if !lane_data.is_empty() && lane_data[0].tag == @model.uturn {
    if intersection[0].entry_allowed {
      let mut u_turn = 0
      if node_based_graph.get_edge_data(intersection[0].eid).reversed {
        if intersection.length() <= 1 ||
          !intersection[1].entry_allowed ||
          intersection[1].instruction.direction_modifier_value() !=
          @model.SharpRight {
          return intersection
        }
        u_turn = 1
        road_index = 2
      }
      let road = intersection[u_turn]
      intersection[u_turn] = {
        ..road,
        instruction: @model.TurnInstruction::new(@model.Continue, @model.UTurn),
      }
      match_road(u_turn, lane_data[lane_data.length() - 1])
      lane = 1
    } else {
      return intersection
    }
  }
  while road_index < intersection.length() && lane < lane_data.length() {
    let road = intersection[road_index]
    if road.entry_allowed {
      match_road(road_index, lane_data[lane])
      lane += 1
    }
    road_index += 1
  }
  if lane + 1 == lane_data.length() &&
    lane_data[lane_data.length() - 1].tag == @model.uturn {
    let mut u_turn = 0
    if node_based_graph.get_edge_data(intersection[0].eid).reversed {
      let last_index = intersection.length() - 1
      if !intersection[last_index].entry_allowed ||
        intersection[last_index].instruction.direction_modifier_value() !=
        @model.SharpLeft {
        return intersection
      }
      u_turn = last_index
    }
    let road = intersection[u_turn]
    intersection[u_turn] = {
      ..road,
      instruction: @model.TurnInstruction::new(@model.Continue, @model.UTurn),
    }
    match_road(u_turn, lane_data[lane_data.length() - 1])
  }
  intersection
}
