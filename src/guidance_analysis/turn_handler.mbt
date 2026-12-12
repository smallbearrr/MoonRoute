// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_handler.hpp, src/guidance/turn_handler.cpp

///|
/// Classifies turns at intersections of any degree.
pub struct TurnHandler {
  priv context : IntersectionHandlerContext
}

///|
pub fn TurnHandler::new(context : IntersectionHandlerContext) -> TurnHandler {
  { context, }
}

///|
pub fn TurnHandler::can_process(
  _self : TurnHandler,
  _node : @base.NodeID,
  _via_edge : @base.EdgeID,
  _intersection : ArrayView[@model.ConnectedRoad],
) -> Bool {
  true
}

///|
pub impl IntersectionHandler for TurnHandler with fn can_process(
  self,
  node,
  via_edge,
  intersection,
) {
  self.can_process(node, via_edge, intersection)
}

///|
pub impl IntersectionHandler for TurnHandler with fn process_owned(
  self,
  _node,
  via_edge,
  intersection,
) {
  let context = self.context
  let size = intersection.length()
  if size == 1 {
    @base.assertion(intersection[0].angle < 0.001, "expected a U-turn")
    return intersection
  }
  let uturn = intersection[0]
  if uturn.entry_allowed {
    uturn.instruction = @model.TurnInstruction::new(
      context.find_basic_turn_type(via_edge, uturn),
      @model.UTurn,
    )
  }
  match size {
    2 => {
      @base.assertion(uturn.angle < 0.001, "expected a U-turn")
      let road = intersection[1]
      road.instruction = context.get_instruction_for_obvious(
        size, via_edge, false, road,
      )
    }
    3 => self.handle_three_way_turn(via_edge, intersection)
    _ => self.handle_complex_turn(via_edge, intersection)
  }
  intersection
}

///|
priv struct TurnFork {
  right : Int32
  left : Int32
}

///|
fn is_outermost_fork_candidate(
  candidate : @model.ConnectedRoad,
  next : @model.ConnectedRoad,
) -> Bool {
  let next_deviation = @geo.angular_deviation(next.angle, @model.STRAIGHT_ANGLE)
  let gap = @geo.angular_deviation(candidate.angle, next.angle)
  let candidate_deviation = @geo.angular_deviation(
    candidate.angle,
    @model.STRAIGHT_ANGLE,
  )
  next_deviation > @model.NARROW_TURN_ANGLE &&
  (gap > @model.NARROW_TURN_ANGLE || candidate_deviation > @model.GROUP_ANGLE)
}

///|
fn TurnHandler::is_obvious_of_two(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  road : @model.ConnectedRoad,
  other : @model.ConnectedRoad,
) -> Bool {
  let context = self.context
  let via_data = context.edge_data(via_edge)
  let road_data = context.edge_data(road.eid)
  let via_name = context.annotation(via_data).string_view_id
  let road_name = context.annotation(road_data).string_view_id
  let via_class = via_data.flags.road_classification
  let road_class = road_data.flags.road_classification
  let other_class = context.road_class(other.eid)
  if @model.obviousByRoadClass(via_class, road_class, other_class) {
    return true
  }
  if @model.obviousByRoadClass(via_class, other_class, road_class) {
    return false
  }

  let road_deviation = @geo.angular_deviation(road.angle, @model.STRAIGHT_ANGLE)
  if !context.string_table.get_name_for_id(via_name).is_empty() {
    let same_name = !context.name_changes(via_name, road_name)
    if road_deviation < 2.220446049250313e-16 && same_name {
      return true
    }
  }

  let other_deviation = @geo.angular_deviation(
    other.angle,
    @model.STRAIGHT_ANGLE,
  )
  other_deviation / road_deviation > @model.INCREASES_BY_FOURTY_PERCENT &&
  @geo.angular_deviation(other_deviation, road_deviation) >
  @model.FUZZY_ANGLE_DIFFERENCE
}

///|
fn TurnHandler::fork_has_obvious_road(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
  fork : TurnFork,
) -> Bool {
  for index in fork.right..<fork.left {
    let road = intersection[index]
    let next = intersection[index + 1]
    if self.is_obvious_of_two(via_edge, road, next) ||
      self.is_obvious_of_two(via_edge, next, road) {
      return true
    }
  }
  false
}

///|
fn find_fork_candidates_by_geometry(
  intersection : @model.Intersection,
) -> TurnFork? {
  let size = intersection.length()
  if size < 3 {
    return None
  }
  let straightmost = @model.find_closest_turn(
    intersection[:],
    @model.STRAIGHT_ANGLE,
  ).unwrap()
  if @geo.angular_deviation(
      intersection[straightmost].angle,
      @model.STRAIGHT_ANGLE,
    ) <=
    @model.NARROW_TURN_ANGLE {
    // Extend the candidate range from the straightmost road in each direction.
    let right = for index = straightmost; index > 0; index = index - 1 {
      if is_outermost_fork_candidate(
          intersection[index],
          intersection[index - 1],
        ) {
        break index
      }
    } nobreak {
      0
    }
    let left = for index = straightmost; index < size - 1; index = index + 1 {
      if is_outermost_fork_candidate(
          intersection[index],
          intersection[index + 1],
        ) {
        break index
      }
    } nobreak {
      size - 1
    }
    if right < left && left - right < 3 {
      return Some({ right, left, })
    }
  }
  None
}

///|
fn TurnHandler::is_compatible_by_road_class(
  self : TurnHandler,
  intersection : @model.Intersection,
  fork : TurnFork,
) -> Bool {
  let context = self.context
  let via_class = context.road_class(intersection[0].eid)
  let right_is_link = context
    .road_class(intersection[fork.right].eid)
    .is_link_class()
  let candidates = intersection[fork.right:fork.left + 1]
  if !candidates[1:].all(road => {
      context.road_class(road.eid).is_link_class() == right_is_link
    }) {
    return false
  }
  candidates.all(road => {
    let road_class = context.road_class(road.eid)
    candidates.all(other => {
      let other_class = context.road_class(other.eid)
      other.eid == road.eid ||
      !@model.obviousByRoadClass(via_class, road_class, other_class)
    })
  })
}

///|
fn TurnHandler::find_fork(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
) -> TurnFork? {
  guard find_fork_candidates_by_geometry(intersection) is Some(fork) else {
    return None
  }
  let next = (fork.left + 1) % intersection.length()
  let separated_at_left_side = @geo.angular_deviation(
      intersection[fork.left].angle,
      intersection[next].angle,
    ) >=
    @model.GROUP_ANGLE
  let separated_at_right_side = @geo.angular_deviation(
      intersection[fork.right].angle,
      intersection[fork.right - 1].angle,
    ) >=
    @model.GROUP_ANGLE

  let has_obvious = self.fork_has_obvious_road(via_edge, intersection, fork)
  let has_compatible_classes = self.is_compatible_by_road_class(
    intersection, fork,
  )
  let candidates = intersection[fork.right:fork.left + 1]
  let only_valid_entries = @model.has_all_valid_entries(candidates)
  let context = self.context
  let has_compatible_modes = candidates.all(road => {
    context.annotation(context.edge_data(road.eid)).travel_mode ==
    context.annotation(context.edge_data(via_edge)).travel_mode
  })

  if separated_at_left_side &&
    separated_at_right_side &&
    !has_obvious &&
    has_compatible_classes &&
    only_valid_entries &&
    has_compatible_modes {
    Some(fork)
  } else {
    None
  }
}

///|
fn is_end_of_road(
  right : @model.ConnectedRoad,
  left : @model.ConnectedRoad,
) -> Bool {
  @geo.angular_deviation(right.angle, 90.0) < @model.NARROW_TURN_ANGLE &&
  @geo.angular_deviation(left.angle, 270.0) < @model.NARROW_TURN_ANGLE &&
  @geo.angular_deviation(right.angle, left.angle) >
  2.0 * @model.NARROW_TURN_ANGLE
}

///|
fn TurnHandler::handle_three_way_turn(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
) -> Unit {
  let context = self.context
  let obvious = context.find_obvious_turn(via_edge, intersection[:])
  @base.assertion(intersection[0].angle < 0.001, "expected a U-turn")
  let all_links = intersection.all(road => {
    context.road_class(road.eid).is_link_class()
  })
  let fork = self.find_fork(via_edge, intersection)
  let right = intersection[1]
  let left = intersection[2]
  if fork is Some(fork) && (all_links || obvious is None) {
    context.assign_fork(
      via_edge,
      intersection[fork.left],
      intersection[fork.right],
    )
  } else if is_end_of_road(right, left) && obvious is None {
    for index, direction in [@model.Right, @model.Left] {
      let road = intersection[index + 1]
      if road.entry_allowed {
        let turn_type = if context.find_basic_turn_type(via_edge, road) ==
          @model.OnRamp {
          @model.OnRamp
        } else {
          @model.EndOfRoad
        }
        road.instruction = @model.TurnInstruction::new(turn_type, direction)
      }
    }
  } else if obvious is Some(index) {
    @base.assertion(index == 1 || index == 2, "expected an outgoing turn")
    let right_direction = @model.getTurnDirection(right.angle)
    let left_direction = @model.getTurnDirection(left.angle)
    let both_straight = right_direction == @model.Straight &&
      left_direction == @model.Straight
    let road = intersection[index]
    road.instruction = context.obvious_handler_instruction(
      via_edge,
      intersection[:],
      index,
      road,
    )
    let other = intersection[3 - index]
    let direction = if index == 1 {
      if both_straight {
        @model.SlightLeft
      } else {
        left_direction
      }
    } else if both_straight {
      @model.SlightRight
    } else {
      right_direction
    }
    other.instruction = @model.TurnInstruction::new(
      context.find_basic_turn_type(via_edge, other),
      direction,
    )
  } else {
    context.assign_trivial_turn(via_edge, right)
    context.assign_trivial_turn(via_edge, left)
  }
}

///|
fn TurnHandler::handle_complex_turn(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
) -> Unit {
  let context = self.context
  let size = intersection.length()
  let obvious = context.find_obvious_turn(via_edge, intersection[:])
  let fork = self.find_fork(via_edge, intersection)
  let straightmost_index = @model.find_closest_turn(
    intersection[:],
    @model.STRAIGHT_ANGLE,
  ).unwrap()
  let straightmost = intersection[straightmost_index]
  let deviation = @geo.angular_deviation(
    straightmost.angle,
    @model.STRAIGHT_ANGLE,
  )
  if obvious is Some(index) {
    let road = intersection[index]
    road.instruction = context.obvious_handler_instruction(
      via_edge,
      intersection[:],
      index,
      road,
    )
    self.assign_left_turns(via_edge, intersection, index)
    self.assign_right_turns(via_edge, intersection, index)
  } else if fork is Some(fork) {
    let left = intersection[fork.left]
    let right = intersection[fork.right]
    if fork.left - fork.right == 1 {
      let left_class = context.road_class(left.eid)
      let right_class = context.road_class(right.eid)
      if @model.canBeSeenAsFork(left_class, right_class) {
        context.assign_fork(via_edge, left, right)
      } else if left_class.get_priority() > right_class.get_priority() {
        right.instruction = context.get_instruction_for_obvious(
          size, via_edge, false, right,
        )
        left.instruction = @model.TurnInstruction::new(
          context.find_basic_turn_type(via_edge, left),
          @model.SlightLeft,
        )
      } else {
        left.instruction = context.get_instruction_for_obvious(
          size, via_edge, false, left,
        )
        right.instruction = @model.TurnInstruction::new(
          context.find_basic_turn_type(via_edge, right),
          @model.SlightRight,
        )
      }
    } else {
      context.assign_fork_three_way(
        via_edge,
        left,
        intersection[fork.right + 1],
        right,
      )
    }
    self.assign_left_turns(via_edge, intersection, fork.left)
    self.assign_right_turns(via_edge, intersection, fork.right)
  } else if deviation < @model.FUZZY_ANGLE_DIFFERENCE &&
    !straightmost.entry_allowed {
    self.assign_left_turns(via_edge, intersection, straightmost_index)
    self.assign_right_turns(via_edge, intersection, straightmost_index)
  } else if straightmost.angle > @model.STRAIGHT_ANGLE {
    self.assign_left_turns(via_edge, intersection, straightmost_index - 1)
    self.assign_right_turns(via_edge, intersection, straightmost_index)
  } else if straightmost.angle < @model.STRAIGHT_ANGLE {
    self.assign_left_turns(via_edge, intersection, straightmost_index)
    self.assign_right_turns(via_edge, intersection, straightmost_index + 1)
  } else {
    context.assign_trivial_turns(via_edge, intersection, 1, size)
  }
}

///|
fn mirror_turn_intersection(intersection : @model.Intersection) -> Unit {
  for road in intersection {
    road.mirror()
  }
  // Keep the U-turn at index zero while reversing the other roads.
  let size = intersection.length()
  for index in 1..<((size + 1) / 2) {
    let opposite = size - index
    let road = intersection[index]
    intersection[index] = intersection[opposite]
    intersection[opposite] = road
  }
}

///|
fn TurnHandler::assign_left_turns(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
  starting_at : Int32,
) -> Unit {
  @base.assertion(starting_at < intersection.length(), "expected a turn index")
  mirror_turn_intersection(intersection)
  self.assign_right_turns(
    via_edge,
    intersection,
    intersection.length() - starting_at,
  )
  mirror_turn_intersection(intersection)
}

///|
fn TurnHandler::assign_right_turns(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  intersection : @model.Intersection,
  up_to : Int32,
) -> Unit {
  @base.assertion(up_to <= intersection.length(), "expected a turn range")
  if up_to <= 1 {
    return
  }
  let valid_count = @model.count_enterable(intersection[1:up_to])
  if valid_count == 0 {
    return
  }
  let context = self.context
  if up_to == 3 {
    let right = intersection[1]
    let left = intersection[2]
    if @model.getTurnDirection(right.angle) ==
      @model.getTurnDirection(left.angle) {
      self.handle_distinct_conflict(via_edge, left, right)
      return
    }
  } else if up_to == 4 {
    let first = intersection[1]
    let second = intersection[2]
    let third = intersection[3]
    let first_direction = @model.getTurnDirection(first.angle)
    let second_direction = @model.getTurnDirection(second.angle)
    let third_direction = @model.getTurnDirection(third.angle)
    if first_direction != second_direction &&
      second_direction != third_direction {
      @base.assertion(
        first_direction != third_direction,
        "expected unique turn directions",
      )
      context.assign_trivial_turns(via_edge, intersection, 1, up_to)
      return
    }
    if valid_count <= 2 {
      if !third.entry_allowed {
        self.handle_distinct_conflict(via_edge, second, first)
      } else if !first.entry_allowed {
        self.handle_distinct_conflict(via_edge, third, second)
      } else {
        self.handle_distinct_conflict(via_edge, third, first)
      }
      return
    }

    let first_gap = @geo.angular_deviation(first.angle, second.angle)
    let second_gap = @geo.angular_deviation(second.angle, third.angle)
    if first_gap >= @model.NARROW_TURN_ANGLE &&
      second_gap >= @model.NARROW_TURN_ANGLE {
      first.instruction = @model.TurnInstruction::new(
        context.find_basic_turn_type(via_edge, first),
        @model.SharpRight,
      )
      second.instruction = @model.TurnInstruction::new(
        context.find_basic_turn_type(via_edge, second),
        @model.Right,
      )
      third.instruction = @model.TurnInstruction::new(
        context.find_basic_turn_type(via_edge, third),
        @model.SlightRight,
      )
      return
    }
    let first_conflict = first_direction == second_direction
    let second_conflict = second_direction == third_direction
    let grouped = (first_conflict && second_conflict) ||
      (first_conflict && second_gap < @model.GROUP_ANGLE) ||
      (second_conflict && first_gap < @model.GROUP_ANGLE)
    if !grouped &&
      (
        (first_conflict && second_gap >= @model.GROUP_ANGLE) ||
        (second_conflict && first_gap >= @model.GROUP_ANGLE)
      ) {
      if second_gap >= @model.GROUP_ANGLE {
        self.handle_distinct_conflict(via_edge, second, first)
        third.instruction = @model.TurnInstruction::new(
          context.find_basic_turn_type(via_edge, third),
          third_direction,
        )
      } else {
        first.instruction = @model.TurnInstruction::new(
          context.find_basic_turn_type(via_edge, first),
          first_direction,
        )
        self.handle_distinct_conflict(via_edge, third, second)
      }
      return
    }
  }
  context.assign_trivial_turns(via_edge, intersection, 1, up_to)
}

///|
fn TurnHandler::handle_distinct_conflict(
  self : TurnHandler,
  via_edge : @base.EdgeID,
  left : @model.ConnectedRoad,
  right : @model.ConnectedRoad,
) -> Unit {
  let context = self.context
  if !left.entry_allowed || !right.entry_allowed || left.angle == right.angle {
    if left.entry_allowed {
      context.assign_trivial_turn(via_edge, left)
    }
    if right.entry_allowed {
      context.assign_trivial_turn(via_edge, right)
    }
    return
  }

  let left_direction = @model.getTurnDirection(left.angle)
  let right_direction = @model.getTurnDirection(right.angle)
  if left_direction == @model.Straight ||
    left_direction == @model.SlightLeft ||
    right_direction == @model.SlightRight {
    let left_class = context.road_class(left.eid)
    let right_class = context.road_class(right.eid)
    // Use complex intersection instructions when only the pair is known.
    if left_class.get_priority() > right_class.get_priority() {
      right.instruction = context.get_instruction_for_obvious(
        4, via_edge, false, right,
      )
      left.instruction = @model.TurnInstruction::new(
        context.find_basic_turn_type(via_edge, left),
        @model.SlightLeft,
      )
    } else {
      left.instruction = context.get_instruction_for_obvious(
        4, via_edge, false, left,
      )
      right.instruction = @model.TurnInstruction::new(
        context.find_basic_turn_type(via_edge, right),
        @model.SlightRight,
      )
    }
    return
  }

  let left_type = context.find_basic_turn_type(via_edge, left)
  let right_type = context.find_basic_turn_type(via_edge, right)
  let tolerance = @model.MAXIMAL_ALLOWED_NO_TURN_DEVIATION
  let (left_modifier, right_modifier) = if @geo.angular_deviation(
      left.angle,
      90.0,
    ) <
    tolerance {
    (@model.Right, @model.SharpRight)
  } else if @geo.angular_deviation(right.angle, 90.0) < tolerance {
    (@model.SlightRight, @model.Right)
  } else if @geo.angular_deviation(left.angle, 270.0) < tolerance {
    (@model.Left, @model.SlightLeft)
  } else if @geo.angular_deviation(right.angle, 270.0) < tolerance {
    (@model.SharpLeft, @model.Left)
  } else if left_direction == @model.SharpLeft {
    (@model.SharpLeft, @model.Left)
  } else if right_direction == @model.SharpRight {
    (@model.Right, @model.SharpRight)
  } else if left_direction.to_int() <= 180 {
    // This threshold is applied to the numeric modifier value.
    if @geo.angular_deviation(left.angle, 85.0) >=
      @geo.angular_deviation(right.angle, 85.0) {
      (@model.SlightRight, @model.Right)
    } else {
      (@model.Right, @model.SharpRight)
    }
  } else if @geo.angular_deviation(left.angle, 265.0) >=
    @geo.angular_deviation(right.angle, 265.0) {
    (@model.SharpLeft, @model.Left)
  } else {
    (@model.Left, @model.SlightLeft)
  }
  left.instruction = @model.TurnInstruction::new(left_type, left_modifier)
  right.instruction = @model.TurnInstruction::new(right_type, right_modifier)
}
