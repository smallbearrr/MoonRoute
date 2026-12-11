// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/collapsing_utility.hpp

///|
pub type RouteSteps = Array[RouteStep]

///|
/// An index into the route steps supplied to the search.
pub type RouteStepIterator = Int32

///|
pub const MIN_END_OF_ROAD_INTERSECTIONS : Int32 = 2

///|
pub const MAX_COLLAPSE_DISTANCE : Double = 30.0

///|
pub const NAME_SEGMENT_CUTOFF_LENGTH : Double = 105.0

///|
pub const STRAIGHT_ANGLE : Double = 180.0

///|
/// Checks whether the step has any turn type other than `NoTurn`.
pub fn has_turn_type(step : RouteStep) -> Bool {
  step.maneuver.instruction.type_ != @model.NoTurn
}

///|
/// Checks whether the step has the specified turn type.
pub fn has_turn_type_equal(
  step : RouteStep,
  type_ : @model.TurnTypeEnum,
) -> Bool {
  step.maneuver.instruction.type_ == type_
}

///|
pub fn has_waypoint_type(step : RouteStep) -> Bool {
  step.maneuver.waypoint_type != WaypointType::None
}

///|
/// Finds the preceding step with a turn type or waypoint type.
pub fn find_previous_turn(
  steps : ArrayView[RouteStep],
  current_step : RouteStepIterator,
) -> RouteStepIterator {
  @base.assertion(
    !has_waypoint_type(steps[current_step]),
    "cannot search from a waypoint",
  )
  for index = current_step - 1; ; index = index - 1 {
    let step = steps[index]
    if has_turn_type(step) || has_waypoint_type(step) {
      break index
    }
  }
}

///|
/// Finds the following step with a turn type or waypoint type.
pub fn find_next_turn(
  steps : ArrayView[RouteStep],
  current_step : RouteStepIterator,
) -> RouteStepIterator {
  @base.assertion(
    !has_waypoint_type(steps[current_step]),
    "cannot search from a waypoint",
  )
  for index = current_step + 1; ; index = index + 1 {
    let step = steps[index]
    if has_turn_type(step) || has_waypoint_type(step) {
      break index
    }
  }
}

///|
pub fn has_modifier(
  step : RouteStep,
  modifier : @model.DirectionModifierEnum,
) -> Bool {
  step.maneuver.instruction.direction_modifier == modifier
}

///|
pub fn has_lanes(step : RouteStep) -> Bool {
  step.num_lanes_in_turn() != 0
}

///|
pub fn number_of_available_turns(step : RouteStep) -> Int32 {
  step.intersections[0].entry.length()
}

///|
pub fn number_of_allowed_turns(step : RouteStep) -> Int32 {
  let mut allowed_turns = 0
  for allowed in step.intersections[0].entry {
    if allowed {
      allowed_turns += 1
    }
  }
  allowed_turns
}

///|
pub fn is_traffic_light_step(step : RouteStep) -> Bool {
  has_turn_type_equal(step, @model.Suppressed) &&
  number_of_available_turns(step) == 2 &&
  number_of_allowed_turns(step) == 1
}

///|
pub fn set_instruction_type(
  step : RouteStep,
  type_ : @model.TurnTypeEnum,
) -> Unit {
  step.maneuver.instruction = @model.TurnInstruction::new(
    type_,
    step.maneuver.instruction.direction_modifier,
  )
}

///|
pub fn set_modifier(
  step : RouteStep,
  modifier : @model.DirectionModifierEnum,
) -> Unit {
  step.maneuver.instruction = @model.TurnInstruction::new(
    step.maneuver.instruction.type_,
    modifier,
  )
}

///|
pub fn have_same_mode(lhs : RouteStep, rhs : RouteStep) -> Bool {
  lhs.mode == rhs.mode
}

///|
/// Checks whether all three steps have the same travel mode.
pub fn have_same_mode_three(
  first : RouteStep,
  second : RouteStep,
  third : RouteStep,
) -> Bool {
  have_same_mode(first, second) && have_same_mode(second, third)
}

///|
pub fn have_same_name(lhs : RouteStep, rhs : RouteStep) -> Bool {
  if (lhs.name.is_empty() && lhs.ref.is_empty()) ||
    (rhs.name.is_empty() && rhs.ref.is_empty()) {
    return false
  }
  if lhs.name_id == rhs.name_id {
    return true
  }
  !@model.requires_name_announced(
    lhs.name,
    lhs.ref,
    lhs.pronunciation,
    lhs.exits,
    rhs.name,
    rhs.ref,
    rhs.pronunciation,
    rhs.exits,
  )
}

///|
pub fn are_same_side(lhs : RouteStep, rhs : RouteStep) -> Bool {
  let is_left = (step : RouteStep) => {
    has_modifier(step, @model.Straight) ||
    @model.hasLeftModifier(step.maneuver.instruction)
  }
  let is_right = (step : RouteStep) => {
    has_modifier(step, @model.Straight) ||
    @model.hasRightModifier(step.maneuver.instruction)
  }
  (is_left(lhs) && is_left(rhs)) || (is_right(lhs) && is_right(rhs))
}

///|
fn should_keep_route_step(step : RouteStep) -> Bool {
  step.maneuver.instruction != @model.TurnInstruction::no_turn() ||
  has_waypoint_type(step)
}

///|
fn copy_route_step(step : RouteStep) -> RouteStep {
  let maneuver = step.maneuver
  {
    ..step,
    maneuver: { ..maneuver, instruction: maneuver.instruction, },
    intersections: step.intersections.map(copy_intersection),
  }
}

///|
/// Copies the retained steps in order, including departure and arrival.
pub fn remove_no_turn_instructions(steps : ArrayView[RouteStep]) -> RouteSteps {
  let retained : RouteSteps = Array(capacity=steps.length())
  for step in steps {
    if should_keep_route_step(step) {
      retained.push(copy_route_step(step))
    }
  }

  @base.assertion(
    retained.length() >= 2,
    "steps must include departure and arrival",
  )
  @base.assertion(
    retained[0].intersections.length() >= 1,
    "departure must have an intersection",
  )
  @base.assertion(
    retained[0].intersections[0].bearings.length() == 1,
    "departure must have one bearing",
  )
  @base.assertion(
    retained[0].intersections[0].entry.length() == 1,
    "departure must have one entry",
  )
  @base.assertion(
    retained[0].maneuver.waypoint_type == Depart,
    "first step must be departure",
  )

  let arrival = retained[retained.length() - 1]
  @base.assertion(
    arrival.intersections.length() == 1,
    "arrival must have one intersection",
  )
  @base.assertion(
    arrival.intersections[0].bearings.length() == 1,
    "arrival must have one bearing",
  )
  @base.assertion(
    arrival.intersections[0].entry.length() == 1,
    "arrival must have one entry",
  )
  @base.assertion(
    arrival.maneuver.waypoint_type == Arrive,
    "last step must be arrival",
  )
  retained
}

///|
pub fn total_turn_angle(
  entry_step : RouteStep,
  exit_step : RouteStep,
) -> Double {
  if entry_step.geometry_begin > exit_step.geometry_begin {
    return total_turn_angle(exit_step, entry_step)
  }
  let exit_intersection = exit_step.intersections[0]
  let entry_intersection = entry_step.intersections[0]
  if exit_intersection.out >= exit_intersection.bearings.length().to_uint64() ||
    entry_intersection.in_index >=
    entry_intersection.bearings.length().to_uint64() {
    return entry_intersection.bearings[entry_intersection.out.to_int()]
      .to_int()
      .to_double()
  }
  let exit_bearing = exit_intersection.bearings[exit_intersection.out.to_int()]
  let entry_bearing = entry_intersection.bearings[entry_intersection.in_index.to_int()]
  @geo.angle_between(
    @geo.reverse(entry_bearing.to_int().to_double()),
    exit_bearing.to_int().to_double(),
  )
}

///|
pub fn bearings_are_reversed(bearing_in : Double, bearing_out : Double) -> Bool {
  let left_turn_angle = if 0.0 <= bearing_out && bearing_out <= bearing_in {
    bearing_in - bearing_out
  } else {
    bearing_in + 360.0 - bearing_out
  }
  @geo.angular_deviation(left_turn_angle, STRAIGHT_ANGLE) <= 35.0
}

///|
pub fn has_single_intersection(step : RouteStep) -> Bool {
  step.intersections.length() == 1
}

///|
pub fn is_wider_straight(angle : Double) -> Bool {
  angle >= 125.0 && angle <= 235.0
}

///|
/// Returns 360 degrees if there is no allowed intersecting turn.
pub fn get_straightest_intersecting_edge_turn(
  step : RouteStep,
) -> Double raise @base.Exception {
  let intersection = step.intersections[0]
  let bearing_in = @geo.reverse(
    intersection.bearings[intersection.in_index.to_int()].to_int().to_double(),
  )
  let mut straightest_turn = 360.0
  let mut straightest_delta = 360.0
  for i, bearing in intersection.bearings {
    if i.to_uint64() == intersection.in_index ||
      i.to_uint64() == intersection.out {
      continue
    }
    let allowed = match intersection.entry.get(i) {
      Some(allowed) => allowed
      None => raise @base.exception("intersection entry index out of bounds")
    }
    if !allowed {
      continue
    }
    let turn = @geo.angle_between(bearing_in, bearing.to_int().to_double())
    let delta = @geo.angular_deviation(turn, STRAIGHT_ANGLE)
    if delta < straightest_delta {
      straightest_delta = delta
      straightest_turn = turn
    }
  }
  straightest_turn
}

///|
pub fn has_straightest_turn(step : RouteStep) -> Bool raise @base.Exception {
  let intersection = step.intersections[0]
  let bearing_in = intersection.bearings[intersection.in_index.to_int()]
  let bearing_out = intersection.bearings[intersection.out.to_int()]
  let path_turn = @geo.angle_between(
    @geo.reverse(bearing_in.to_int().to_double()),
    bearing_out.to_int().to_double(),
  )
  if !is_wider_straight(path_turn) {
    return false
  }

  let intersecting_turn = get_straightest_intersecting_edge_turn(step)
  let path_straight_delta = @geo.angular_deviation(path_turn, STRAIGHT_ANGLE)
  let intersecting_straight_delta = @geo.angular_deviation(
    intersecting_turn,
    STRAIGHT_ANGLE,
  )
  let path_intersecting_delta = @geo.angular_deviation(
    path_turn, intersecting_turn,
  )
  if path_intersecting_delta > 10.0 {
    path_straight_delta <= intersecting_straight_delta
  } else {
    true
  }
}
