// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/lane_processing.hpp, src/engine/guidance/lane_processing.cpp

///|
fn constrain_lanes(
  steps : RouteSteps,
  start : Int32,
  end : Int32,
  min_distance_needed_for_lane_change : Double,
) -> Unit {
  let mut distance_to_constrained = 0.0
  // Carry a straight step's inferred direction to the preceding pair.
  let mut current_keeps_left = false
  for index = end - 1; index > start; index = index - 1 {
    let current = steps[index]
    let previous = steps[index - 1]
    let current_inst = current.maneuver.instruction
    let previous_inst = previous.maneuver.instruction
    let current_lanes = current.intersections[0].lanes
    let previous_intersection = previous.intersections[0]
    let previous_lanes = previous_intersection.lanes
    let current_count = current_lanes.lanes_in_turn.to_int()
    let previous_count = previous_lanes.lanes_in_turn.to_int()
    let lane_delta = previous_count - current_count

    if previous_inst.type_ == @model.Suppressed {
      distance_to_constrained += previous.distance
    } else {
      distance_to_constrained = 0.0
    }
    let can_make_all_turns = distance_to_constrained >
      lane_delta.to_double() * min_distance_needed_for_lane_change
    if previous_count <= 1 || lane_delta <= 0 || can_make_all_turns {
      current_keeps_left = false
      continue
    }

    let current_is_left = @model.isLeftTurn(current_inst)
    let current_is_right = @model.isRightTurn(current_inst)
    // Unclassified straight steps use the right-side lane mapping.
    let anticipate_left = current_is_left ||
      (!current_is_right && current_keeps_left)
    current_keeps_left = anticipate_left &&
      !@model.isLeftTurn(previous_inst) &&
      !@model.isRightTurn(previous_inst)

    let first_from_right = previous_lanes.first_lane_from_the_right.to_int()
    let new_first_from_right = if anticipate_left {
      first_from_right +
      previous_count -
      current_count -
      current.num_lanes_to_the_left().to_int().min(current_count)
    } else {
      first_from_right +
      current.num_lanes_to_the_right().to_int().min(current_count)
    }
    let constrained = @model.LaneTuple::with_values(
      current_lanes.lanes_in_turn,
      new_first_from_right.to_byte(),
    )
    previous_intersection.lanes = constrained

    if previous_inst.type_ == @model.Suppressed &&
      current_inst.type_ == @model.Suppressed &&
      previous.mode == current.mode &&
      constrained == current_lanes {
      ignore(previous.elongate_by(current))
      current.invalidate()
    }
  }
}

///|
/// Constrains lanes for nearby turns by working backwards from later maneuvers.
pub fn anticipate_lane_change(
  input : ArrayView[RouteStep],
  min_distance_needed_for_lane_change~ : Double = 200.0,
) -> RouteSteps {
  let steps = input.map(copy_route_step)
  let is_short_has_lanes = (step : RouteStep) => {
    if !has_lanes(step) {
      false
    } else {
      let to_cross = step
        .num_lanes_to_the_right()
        .to_int()
        .max(step.num_lanes_to_the_left().to_int())
      let threshold = (1 + to_cross).to_double() *
        min_distance_needed_for_lane_change
      step.distance < threshold
    }
  }
  @base.group_by(steps[:], is_short_has_lanes, (start, end) => {
    if end - start > 1 && is_short_has_lanes(steps[start]) {
      constrain_lanes(steps, start, end, min_distance_needed_for_lane_change)
    }
  })
  steps.retain(should_keep_route_step)
  steps
}
