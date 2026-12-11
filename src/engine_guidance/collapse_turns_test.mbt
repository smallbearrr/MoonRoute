// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/collapse_turns.hpp, src/engine/guidance/collapse_turns.cpp

///|
fn turn_step(
  index : Int32,
  bearing_before : Int16,
  bearing_after : Int16,
) -> @engine_guidance.RouteStep {
  let maneuver = @engine_guidance.getInvalidStepManeuver()
  maneuver.bearing_before = bearing_before
  maneuver.bearing_after = bearing_after
  maneuver.instruction = @model.TurnInstruction::new(
    @model.Suppressed,
    @model.Right,
  )

  let intersection = @engine_guidance.get_invalid_intersection()
  let entry_bearing = if bearing_before < 180 {
    bearing_before + 180
  } else {
    bearing_before - 180
  }
  intersection.bearings = [entry_bearing, bearing_after]
  intersection.entry = [false, true]
  intersection.in_index = 0
  intersection.out = 1

  {
    from_id: 0,
    name_id: 0,
    is_segregated: false,
    name: "",
    ref: "",
    pronunciation: "",
    destinations: "",
    exits: "",
    rotary_name: "",
    rotary_pronunciation: "",
    duration: 2.0,
    distance: 20.0,
    weight: 3.0,
    mode: @model.TRAVEL_MODE_DRIVING,
    maneuver,
    geometry_begin: index,
    geometry_end: index + 2,
    intersections: [intersection],
    is_left_hand_driving: false,
  }
}

///|
priv struct CountingTurn {
  mut count : Int32
}

///|
impl @engine_guidance.RouteStepStrategy for CountingTurn with fn copy(self) {
  { count: self.count, }
}

///|
impl @engine_guidance.CombineStrategy for CountingTurn with fn apply(
  self,
  step,
  _,
) {
  self.count += 1
  let type_ = if self.count % 2 == 1 { @model.Turn } else { @model.Continue }
  @engine_guidance.set_instruction_type(step, type_)
}

///|
test "each combination gets its own strategy state" {
  let strategy : CountingTurn = { count: 0, }
  let no_change = @engine_guidance.NoModificationStrategy::{ }
  for _ in 0..<2 {
    let turn = turn_step(0, 0, 90)
    let following = turn_step(1, 90, 35)
    @engine_guidance.combine_route_steps(
      turn, following, strategy, no_change, no_change,
    )
    assert_eq(turn.maneuver.instruction.type_, @model.Turn)
    assert_eq(turn.geometry_end, 3)
    assert_eq(following.maneuver.instruction.type_, @model.NoTurn)
  }
  assert_eq(strategy.count, 0)
}

///|
priv suberror InvalidLaneData {
  InvalidLaneData(Int32)
}

///|
priv struct RejectLanes {}

///|
impl @engine_guidance.RouteStepStrategy for RejectLanes with fn copy(self) {
  self
}

///|
impl @engine_guidance.LaneStrategy for RejectLanes with fn apply(
  _,
  _,
  following,
) {
  raise InvalidLaneData(following.geometry_begin)
}

///|
test "lane errors propagate before merging geometry or invalidating steps" {
  let turn = turn_step(0, 0, 90)
  let following = turn_step(1, 90, 35)
  following.name = "Second"
  let strategy : CountingTurn = { count: 0, }
  try
    @engine_guidance.combine_route_steps(
      turn,
      following,
      strategy,
      @engine_guidance.TransferSignageStrategy::{ },
      RejectLanes::{ },
    )
  catch {
    InvalidLaneData(index) => assert_eq(index, 1)
    error => raise error
  } noraise {
    _ => fail("expected a lane error")
  }
  assert_eq(turn.maneuver.instruction.type_, @model.Turn)
  assert_eq(turn.name, "Second")
  assert_eq(turn.geometry_end, 2)
  assert_eq(turn.distance, 20.0)
  assert_eq(turn.intersections.length(), 1)
  assert_eq(following.maneuver.instruction.type_, @model.Suppressed)
  assert_eq(following.geometry_begin, 1)
  assert_eq(strategy.count, 0)
}

///|
test "both combined-turn strategies read the current collapse distance" {
  let angle_strategy = @engine_guidance.AdjustToCombinedTurnAngleStrategy::new(
    10.0,
  )
  let turn_strategy = @engine_guidance.AdjustToCombinedTurnStrategy::new(
    turn_step(0, 0, 0),
    10.0,
  )
  let no_change = @engine_guidance.NoModificationStrategy::{ }
  let before = turn_step(1, 0, 90)
  let after = turn_step(2, 90, 35)
  let short_angle = @engine_guidance.combine_route_steps_copy(
    before, after, angle_strategy, no_change,
  )
  let short_turn = @engine_guidance.combine_route_steps_copy(
    before, after, turn_strategy, no_change,
  )
  assert_eq(short_angle.maneuver.instruction.direction_modifier, @model.Right)
  assert_eq(short_turn.maneuver.instruction.direction_modifier, @model.Right)

  angle_strategy.max_collapse_distance = 30.0
  turn_strategy.max_collapse_distance = 30.0
  let long_angle = @engine_guidance.combine_route_steps_copy(
    before, after, angle_strategy, no_change,
  )
  let long_turn = @engine_guidance.combine_route_steps_copy(
    before, after, turn_strategy, no_change,
  )
  assert_eq(
    long_angle.maneuver.instruction.direction_modifier,
    @model.SlightRight,
  )
  assert_eq(
    long_turn.maneuver.instruction.direction_modifier,
    @model.SlightRight,
  )
}

///|
test "four-argument combination returns a separate merged step" {
  let turn = turn_step(0, 0, 90)
  turn.intersections[0].lane_description = [1]
  let following = turn_step(1, 90, 35)
  following.intersections[0].lane_description = [2]
  following.name = "Second"
  let strategy : CountingTurn = { count: 0, }
  let combined = @engine_guidance.combine_route_steps_copy(
    turn,
    following,
    strategy,
    @engine_guidance.TransferSignageStrategy::{ },
  )
  assert_eq(combined.maneuver.instruction.type_, @model.Turn)
  assert_eq(combined.name, "Second")
  assert_eq(combined.geometry_end, 3)
  assert_eq(combined.distance, 40.0)
  assert_eq(combined.intersections[0].lane_description, [1])
  assert_eq(combined.intersections[1].lane_description, [2])
  assert_eq(turn.name, "")
  assert_eq(turn.geometry_end, 2)
  assert_eq(following.maneuver.instruction.type_, @model.Suppressed)
  assert_eq(following.geometry_begin, 1)
  combined.intersections[1].lane_description[0] = 3
  assert_eq(following.intersections[0].lane_description[0], 2)
  assert_eq(strategy.count, 0)
}
