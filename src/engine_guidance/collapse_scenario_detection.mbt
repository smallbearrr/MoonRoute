// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/collapse_scenario_detection.hpp, src/engine/guidance/collapse_scenario_detection.cpp

///|
fn no_intermediary_intersections(step : RouteStep) -> Bool {
  for intersection in step.intersections[1:] {
    if intersection.entry.length() != 2 {
      return false
    }
  }
  true
}

///|
fn is_link_road(
  pre_link : RouteStep,
  link : RouteStep,
  post_link : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  let is_short = link.distance <= 2.0 * max_collapse_distance
  let unnamed = link.name.is_empty()
  let between_named = !pre_link.name.is_empty() && !post_link.name.is_empty()
  is_short && unnamed && between_named && no_intermediary_intersections(link)
}

///|
fn is_short_and_undisturbed(
  step : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  step.distance <= max_collapse_distance && no_intermediary_intersections(step)
}

///|
fn no_bad_uturn_combination(first : RouteStep, second : RouteStep) -> Bool {
  let first_has_uturn = has_modifier(first, @model.UTurn)
  let second_has_uturn = has_modifier(second, @model.UTurn)
  let has_uturn = first_has_uturn || second_has_uturn
  let from_name_change_into_uturn = has_turn_type_equal(first, @model.NewName) &&
    second_has_uturn
  let uturn_into_name_change = has_turn_type_equal(second, @model.NewName) &&
    first_has_uturn
  !has_uturn || from_name_change_into_uturn || uturn_into_name_change
}

///|
pub fn basic_collapse_preconditions(
  first : RouteStep,
  second : RouteStep,
) -> Bool {
  let has_roundabout_type = @model.hasRoundaboutType(first.maneuver.instruction) ||
    @model.hasRoundaboutType(second.maneuver.instruction)
  let waypoint_type = has_waypoint_type(first) || has_waypoint_type(second)
  let contains_bad_uturn = !no_bad_uturn_combination(first, second)
  !has_roundabout_type &&
  !waypoint_type &&
  have_same_mode(first, second) &&
  !contains_bad_uturn
}

///|
pub fn basic_collapse_preconditions_three(
  first : RouteStep,
  second : RouteStep,
  third : RouteStep,
) -> Bool {
  let has_roundabout_type = @model.hasRoundaboutType(first.maneuver.instruction) ||
    @model.hasRoundaboutType(second.maneuver.instruction) ||
    @model.hasRoundaboutType(third.maneuver.instruction)
  let contains_bad_uturn = !no_bad_uturn_combination(first, second) &&
    !no_bad_uturn_combination(second, third)
  !has_roundabout_type &&
  have_same_mode_three(first, second, third) &&
  !contains_bad_uturn
}

///|
fn first_intersection_entry_bearing(step : RouteStep) -> Double {
  let intersection = step.intersections[0]
  @geo.reverse(
    intersection.bearings[intersection.in_index.to_int()].to_int().to_double(),
  )
}

///|
fn first_intersection_exit_bearing(step : RouteStep) -> Double {
  let intersection = step.intersections[0]
  intersection.bearings[intersection.out.to_int()].to_int().to_double()
}

///|
/// Detects a short zigzag between two opposite turns.
pub fn is_staggered_intersection(
  prior : RouteStep,
  entering : RouteStep,
  leaving : RouteStep,
) -> Bool {
  // The entering and leaving steps are maneuvers within the leg.
  if @model.entersRoundabout(entering.maneuver.instruction) ||
    @model.entersRoundabout(leaving.maneuver.instruction) {
    return false
  }
  let angle = (step : RouteStep) => {
    @geo.angle_between(
      first_intersection_entry_bearing(step),
      first_intersection_exit_bearing(step),
    )
  }
  let entering_angle = angle(entering)
  let is_right = (angle : Double) => angle > 45.0 && angle < 135.0
  let is_left = (angle : Double) => angle > 225.0 && angle < 315.0
  let left_right = is_left(entering_angle) && is_right(angle(leaving))
  let right_left = is_right(entering_angle) && is_left(angle(leaving))
  let is_short = entering.distance < 3.0
  let intermediary_mode_change = prior.mode == leaving.mode &&
    entering.mode != leaving.mode
  let mode_change_when_entering = prior.mode != entering.mode
  is_short &&
  (left_right || right_left) &&
  !intermediary_mode_change &&
  !mode_change_when_entering &&
  no_intermediary_intersections(entering)
}

///|
/// Detects a reversal that returns to the same named road.
pub fn is_uturn(
  prior : RouteStep,
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions_three(prior, entering, leaving) else {
    return false
  }
  guard has_turn_type_equal(entering, @model.Turn) ||
    has_turn_type_equal(entering, @model.Continue) ||
    has_turn_type_equal(entering, @model.EndOfRoad) else {
    return false
  }
  let takes_uturn = bearings_are_reversed(
    first_intersection_entry_bearing(entering),
    first_intersection_exit_bearing(leaving),
  )
  guard takes_uturn && have_same_name(prior, leaving) else { return false }

  let collapsible = is_short_and_undisturbed(entering, max_collapse_distance)
  let only_allowed_turn = number_of_allowed_turns(leaving) == 1 &&
    no_intermediary_intersections(entering)
  collapsible ||
  is_link_road(prior, entering, leaving, max_collapse_distance) ||
  only_allowed_turn
}

///|
fn is_straight_turn(step : RouteStep) -> Bool {
  has_turn_type_equal(step, @model.Turn) && has_modifier(step, @model.Straight)
}

///|
/// Detects a temporary road name change from A to B and back to A.
pub fn is_name_oscillation(
  prior : RouteStep,
  entering : RouteStep,
  leaving : RouteStep,
) -> Bool {
  guard basic_collapse_preconditions_three(prior, entering, leaving) else {
    return false
  }
  let are_name_changes = (
      has_turn_type_equal(entering, @model.NewName) ||
      is_straight_turn(entering)
    ) &&
    (
      has_turn_type_equal(leaving, @model.NewName) ||
      (
        has_turn_type_equal(leaving, @model.Suppressed) &&
        leaving.name_id == @base.EMPTY_STRINGVIEWID
      ) ||
      is_straight_turn(leaving)
    )
  are_name_changes &&
  (prior.name_id == leaving.name_id || have_same_name(prior, leaving))
}

///|
fn is_name_change_for_collapse(step : RouteStep) -> Bool {
  has_turn_type_equal(step, @model.NewName) ||
  (
    (
      has_turn_type_equal(step, @model.Turn) ||
      has_turn_type_equal(step, @model.Continue)
    ) &&
    has_modifier(step, @model.Straight)
  )
}

///|
fn is_unsuppressed_maneuver(step : RouteStep) -> Bool {
  has_turn_type(step) && !has_turn_type_equal(step, @model.Suppressed)
}

///|
fn is_suppressed_direction(step : RouteStep) -> Bool {
  has_turn_type_equal(step, @model.Suppressed) &&
  !has_modifier(step, @model.Straight)
}

///|
pub fn maneuver_preceded_by_name_change(
  prior : RouteStep,
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions_three(prior, entering, leaving) else {
    return false
  }
  let short_and_undisturbed = is_short_and_undisturbed(
    entering, max_collapse_distance,
  )
  short_and_undisturbed &&
  is_name_change_for_collapse(entering) &&
  is_unsuppressed_maneuver(leaving)
}

///|
pub fn maneuver_preceded_by_suppressed_direction(
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions(entering, leaving) else { return false }

  let short_and_undisturbed = is_short_and_undisturbed(
    entering, max_collapse_distance,
  )
  let suppressed_direction = is_suppressed_direction(entering)
  let followed_by_maneuver = is_unsuppressed_maneuver(leaving)
  let keeps_direction = are_same_side(entering, leaving)
  let has_choice = number_of_allowed_turns(entering) > 1
  short_and_undisturbed &&
  has_choice &&
  suppressed_direction &&
  followed_by_maneuver &&
  keeps_direction
}

///|
pub fn suppressed_straight_between_turns(
  entering : RouteStep,
  center : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions_three(entering, center, leaving) else {
    return false
  }
  let both_short_enough = entering.distance < 0.8 * max_collapse_distance &&
    center.distance < 0.8 * max_collapse_distance
  let similar_length = (entering.distance < 5.0 && center.distance < 5.0) ||
    entering.distance.min(center.distance) /
    entering.distance.max(center.distance) >
    0.75
  let correct_types = has_turn_type_equal(center, @model.Suppressed) &&
    has_modifier(center, @model.Straight) &&
    (
      has_turn_type_equal(entering, @model.Turn) ||
      has_turn_type_equal(entering, @model.Continue)
    ) &&
    (
      has_turn_type_equal(leaving, @model.Turn) ||
      has_turn_type_equal(leaving, @model.Continue) ||
      has_turn_type_equal(leaving, @model.OnRamp)
    )
  let total_angle = total_turn_angle(entering, leaving)
  let total_angle_is_not_uturn = total_angle > @model.NARROW_TURN_ANGLE &&
    total_angle < 360.0 - @model.NARROW_TURN_ANGLE
  both_short_enough &&
  similar_length &&
  correct_types &&
  total_angle_is_not_uturn
}

///|
pub fn maneuver_succeeded_by_name_change(
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions(entering, leaving) else { return false }

  let short_and_undisturbed = is_short_and_undisturbed(
    entering, max_collapse_distance,
  )
  let followed_by_name_change = is_name_change_for_collapse(leaving)
  let is_maneuver = is_unsuppressed_maneuver(entering)
  let is_strong_name_change = has_turn_type_equal(leaving, @model.NewName) &&
    has_modifier(leaving, @model.Straight) &&
    entering.distance <= 1.5 * max_collapse_distance
  let is_choiceless_name_change = has_turn_type_equal(leaving, @model.NewName) &&
    number_of_allowed_turns(leaving) == 1 &&
    entering.distance <= 1.5 * max_collapse_distance
  (short_and_undisturbed || is_strong_name_change || is_choiceless_name_change) &&
  followed_by_name_change &&
  is_maneuver
}

///|
pub fn maneuver_succeeded_by_suppressed_direction(
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions(entering, leaving) else { return false }

  let short_and_undisturbed = is_short_and_undisturbed(
    entering, max_collapse_distance,
  )
  let followed_by_suppressed_direction = is_suppressed_direction(leaving)
  let is_maneuver = is_unsuppressed_maneuver(entering)
  let keeps_direction = are_same_side(entering, leaving)
  short_and_undisturbed &&
  followed_by_suppressed_direction &&
  is_maneuver &&
  keeps_direction
}

///|
pub fn name_change_immediately_after_suppressed(
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions(entering, leaving) else { return false }

  let very_short = entering.distance < 0.25 * max_collapse_distance
  let correct_types = has_turn_type_equal(entering, @model.Suppressed) &&
    has_turn_type_equal(leaving, @model.NewName)
  very_short && correct_types
}

///|
pub fn close_choiceless_turn_after_turn(
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions(entering, leaving) else { return false }

  let short_and_undisturbed = is_short_and_undisturbed(
    entering, max_collapse_distance,
  )
  let is_turn = !has_modifier(entering, @model.Straight)
  let followed_by_choiceless = number_of_allowed_turns(leaving) == 1
  let followed_by_suppressed = has_turn_type_equal(leaving, @model.Suppressed)
  short_and_undisturbed &&
  is_turn &&
  followed_by_choiceless &&
  !followed_by_suppressed
}

///|
pub fn double_choiceless(
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions(entering, leaving) else { return false }

  let double_choiceless = number_of_allowed_turns(leaving) == 1 &&
    entering.intersections.length() == 2 &&
    entering.intersections[1].entry.fold(init=0, (count, allowed) => {
      if allowed {
        count + 1
      } else {
        count
      }
    }) ==
    1
  let short_enough = entering.distance < 1.5 * max_collapse_distance
  double_choiceless && short_enough
}

///|
pub fn straight_turn_followed_by_choiceless(
  entering : RouteStep,
  leaving : RouteStep,
  max_collapse_distance : Double,
) -> Bool {
  guard basic_collapse_preconditions(entering, leaving) else { return false }

  let is_short = entering.distance <= 2.0 * max_collapse_distance
  let has_correct_type = has_turn_type_equal(entering, @model.Continue) ||
    has_turn_type_equal(entering, @model.Turn)
  let is_straight = has_modifier(entering, @model.Straight)
  let only_choice = number_of_allowed_turns(leaving) == 1
  is_short &&
  has_correct_type &&
  is_straight &&
  only_choice &&
  no_intermediary_intersections(entering)
}
