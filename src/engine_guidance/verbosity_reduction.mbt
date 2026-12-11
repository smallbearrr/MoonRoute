// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/verbosity_reduction.hpp, src/engine/guidance/verbosity_reduction.cpp

///|
fn can_extend_name_segment_to(step : RouteStep) -> Bool {
  !has_waypoint_type(step) &&
  (!has_turn_type(step) || has_turn_type_equal(step, @model.Suppressed))
}

///|
/// Suppresses repeated names and name changes that cover only a short segment.
pub fn suppress_short_name_segments(input : ArrayView[RouteStep]) -> RouteSteps {
  let steps = input.map(copy_route_step)
  let mut previous_turn = 0
  for current_turn = 1; current_turn < steps.length(); {
    let current = steps[current_turn]
    if has_waypoint_type(current) {
      break
    }
    let previous = steps[previous_turn]
    if !has_turn_type_equal(current, @model.NewName) ||
      has_lanes(current) ||
      !have_same_mode(previous, current) {
      previous_turn = current_turn
      continue current_turn + 1
    }

    let mut segment_end = current_turn
    if have_same_name(previous, current) {
      ignore(previous.elongate_by(current))
      current.invalidate()
    } else {
      let mut distance = current.distance
      while segment_end + 1 < steps.length() &&
            can_extend_name_segment_to(steps[segment_end + 1]) &&
            distance < NAME_SEGMENT_CUTOFF_LENGTH {
        segment_end += 1
        distance += steps[segment_end].distance
      }
      if distance < NAME_SEGMENT_CUTOFF_LENGTH {
        // The scan advances the current instruction to the end of the segment.
        let last = steps[segment_end]
        ignore(previous.elongate_by(last))
        last.invalidate()
      } else {
        previous_turn = current_turn
      }
    }
    continue segment_end + 1
  }
  steps.retain(should_keep_route_step)
  steps
}
