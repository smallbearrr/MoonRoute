// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/collapse_turns.hpp, src/engine/guidance/collapse_turns.cpp

///|
pub(open) trait RouteStepStrategy {
  /// Copies the strategy's value state for one combination. Shared references
  /// remain shared when they are part of the strategy's configuration.
  fn copy(Self) -> Self raise
}

///|
pub(open) trait CombineStrategy: RouteStepStrategy {
  fn apply(Self, RouteStep, RouteStep) -> Unit raise
}

///|
pub(open) trait SignageStrategy: RouteStepStrategy {
  fn apply(Self, RouteStep, RouteStep) -> Unit raise
}

///|
pub(open) trait LaneStrategy: RouteStepStrategy {
  fn apply(Self, RouteStep, RouteStep) -> Unit raise
}

///|
pub(all) struct NoModificationStrategy {}

///|
pub impl RouteStepStrategy for NoModificationStrategy with fn copy(self) {
  self
}

///|
pub impl CombineStrategy for NoModificationStrategy with fn apply(
  _self,
  _step,
  _from,
) {
  ()
}

///|
pub impl SignageStrategy for NoModificationStrategy with fn apply(
  _self,
  _step,
  _from,
) {
  ()
}

///|
pub impl LaneStrategy for NoModificationStrategy with fn apply(
  _self,
  _step,
  _from,
) {
  ()
}

///|
pub(all) struct TransferTurnTypeStrategy {}

///|
pub impl RouteStepStrategy for TransferTurnTypeStrategy with fn copy(self) {
  self
}

///|
pub impl CombineStrategy for TransferTurnTypeStrategy with fn apply(
  _self,
  step,
  from,
) {
  let maneuver = from.maneuver
  step.maneuver = { ..maneuver, instruction: maneuver.instruction, }
}

///|
pub(all) struct AdjustToCombinedTurnAngleStrategy {
  mut max_collapse_distance : Double
}

///|
pub fn AdjustToCombinedTurnAngleStrategy::new(
  max_collapse_distance : Double,
) -> AdjustToCombinedTurnAngleStrategy {
  { max_collapse_distance, }
}

///|
pub impl RouteStepStrategy for AdjustToCombinedTurnAngleStrategy with fn copy(
  self,
) {
  { max_collapse_distance: self.max_collapse_distance, }
}

///|
fn find_total_turn_angle(
  entry_step : RouteStep,
  exit_step : RouteStep,
  max_collapse_distance : Double,
) -> Double {
  if entry_step.geometry_begin > exit_step.geometry_begin {
    return find_total_turn_angle(exit_step, entry_step, max_collapse_distance)
  }
  let exit_out = first_intersection_exit_bearing(exit_step)
  let exit_in = first_intersection_entry_bearing(exit_step)
  let entry_in = first_intersection_entry_bearing(entry_step)
  let entry_out = first_intersection_exit_bearing(entry_step)
  let exit_angle = @geo.angle_between(exit_in, exit_out)
  let entry_angle = @geo.angle_between(entry_in, entry_out)
  let total_angle = @geo.angle_between(entry_in, exit_out)

  if @geo.angular_deviation(total_angle, STRAIGHT_ANGLE) <
    0.5 * @model.NARROW_TURN_ANGLE {
    return entry_angle
  }
  if entry_step.distance < max_collapse_distance ||
    (entry_angle <= 185.0 && exit_angle <= 185.0) ||
    (entry_angle >= 175.0 && exit_angle >= 175.0) {
    total_angle
  } else {
    entry_angle
  }
}

///|
pub impl CombineStrategy for AdjustToCombinedTurnAngleStrategy with fn apply(
  self,
  step,
  from,
) {
  // A fork's direction is determined at the fork.
  if !has_turn_type_equal(step, @model.Fork) {
    let angle = find_total_turn_angle(step, from, self.max_collapse_distance)
    set_modifier(step, @model.getTurnDirection(angle))
  }
}

///|
pub(all) struct AdjustToCombinedTurnStrategy {
  step_prior_to_intersection : RouteStep
  mut max_collapse_distance : Double
}

///|
pub fn AdjustToCombinedTurnStrategy::new(
  step_prior_to_intersection : RouteStep,
  max_collapse_distance : Double,
) -> AdjustToCombinedTurnStrategy {
  { step_prior_to_intersection, max_collapse_distance, }
}

///|
pub impl RouteStepStrategy for AdjustToCombinedTurnStrategy with fn copy(self) {
  { ..self, max_collapse_distance: self.max_collapse_distance, }
}

///|
fn is_non_turn_for_combination(step : RouteStep) -> Bool {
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
pub impl CombineStrategy for AdjustToCombinedTurnStrategy with fn apply(
  self,
  step,
  from,
) {
  let angle = find_total_turn_angle(step, from, self.max_collapse_distance)
  let new_modifier = if has_turn_type_equal(step, @model.Fork) ||
    has_turn_type_equal(step, @model.Merge) {
    step.maneuver.instruction.direction_modifier
  } else {
    @model.getTurnDirection(angle)
  }

  let from_non_turn = is_non_turn_for_combination(from)
  let step_non_turn = is_non_turn_for_combination(step) ||
    has_turn_type_equal(step, @model.Suppressed)
  let prior = self.step_prior_to_intersection
  if from_non_turn || step_non_turn {
    if has_turn_type_equal(step, @model.Suppressed) {
      let type_ = if new_modifier == @model.Straight {
        @model.NewName
      } else if have_same_name(prior, from) {
        @model.Continue
      } else {
        @model.Turn
      }
      set_instruction_type(step, type_)
    } else if has_turn_type_equal(step, @model.NewName) &&
      has_turn_type_equal(from, @model.Suppressed) &&
      new_modifier != @model.Straight {
      set_instruction_type(step, @model.Turn)
    } else if has_turn_type_equal(step, @model.Continue) &&
      !have_same_name(prior, from) {
      set_instruction_type(step, @model.Turn)
    } else if has_turn_type_equal(step, @model.Turn) &&
      !has_turn_type_equal(from, @model.Suppressed) &&
      have_same_name(prior, from) {
      set_instruction_type(step, @model.Continue)
    }
  } else if has_turn_type_equal(from, @model.OnRamp) {
    set_instruction_type(step, @model.OnRamp)
  } else if has_turn_type_equal(step, @model.Turn) &&
    has_turn_type_equal(from, @model.Turn) &&
    have_same_name(prior, from) {
    set_instruction_type(step, @model.Continue)
  } else if has_turn_type_equal(step, @model.Continue) &&
    has_turn_type_equal(from, @model.Turn) &&
    !have_same_name(prior, from) {
    set_instruction_type(step, @model.Turn)
  }
  set_modifier(step, new_modifier)
}

///|
pub(all) struct SetFixedInstructionStrategy {
  instruction : @model.TurnInstruction
}

///|
pub fn SetFixedInstructionStrategy::new(
  instruction : @model.TurnInstruction,
) -> SetFixedInstructionStrategy {
  { instruction, }
}

///|
pub impl RouteStepStrategy for SetFixedInstructionStrategy with fn copy(self) {
  self
}

///|
pub impl CombineStrategy for SetFixedInstructionStrategy with fn apply(
  self,
  step,
  _from,
) {
  step.maneuver.instruction = self.instruction
}

///|
pub(all) struct StaggeredTurnStrategy {
  step_prior_to_intersection : RouteStep
}

///|
pub fn StaggeredTurnStrategy::new(
  step_prior_to_intersection : RouteStep,
) -> StaggeredTurnStrategy {
  { step_prior_to_intersection, }
}

///|
pub impl RouteStepStrategy for StaggeredTurnStrategy with fn copy(self) {
  self
}

///|
pub impl CombineStrategy for StaggeredTurnStrategy with fn apply(
  self,
  step,
  from,
) {
  set_modifier(step, @model.Straight)
  set_instruction_type(
    step,
    if have_same_name(self.step_prior_to_intersection, from) {
      @model.Suppressed
    } else {
      @model.NewName
    },
  )
}

///|
pub(all) struct CombineSegregatedStepsStrategy {}

///|
pub impl RouteStepStrategy for CombineSegregatedStepsStrategy with fn copy(self) {
  self
}

///|
pub impl CombineStrategy for CombineSegregatedStepsStrategy with fn apply(
  _self,
  step,
  from,
) {
  if has_turn_type_equal(step, @model.EndOfRoad) ||
    has_turn_type_equal(from, @model.EndOfRoad) {
    set_instruction_type(step, @model.EndOfRoad)
  }
}

///|
pub(all) struct SegregatedTurnStrategy {
  step_prior_to_intersection : RouteStep
}

///|
pub fn SegregatedTurnStrategy::new(
  step_prior_to_intersection : RouteStep,
) -> SegregatedTurnStrategy {
  { step_prior_to_intersection, }
}

///|
pub impl RouteStepStrategy for SegregatedTurnStrategy with fn copy(self) {
  self
}

///|
fn is_segregated_turn_step(step : RouteStep) -> Bool {
  match step.maneuver.instruction.type_ {
    @model.NewName | @model.Continue | @model.Suppressed | @model.Turn => true
    _ => false
  }
}

///|
fn is_segregated_straight_step(step : RouteStep) -> Bool {
  let is_straight = match step.maneuver.instruction.direction_modifier {
    @model.Straight | @model.SlightLeft | @model.SlightRight => true
    _ => false
  }
  is_segregated_turn_step(step) && is_straight
}

///|
pub impl CombineStrategy for SegregatedTurnStrategy with fn apply(
  self,
  step,
  from,
) {
  let turn_angle = @geo.angle_between(
    step.maneuver.bearing_before.to_int().to_double(),
    from.maneuver.bearing_after.to_int().to_double(),
  )
  let turn_direction = @model.getTurnDirection(turn_angle)
  let mut modifier = turn_direction

  if has_turn_type_equal(step, @model.EndOfRoad) ||
    has_turn_type_equal(from, @model.EndOfRoad) {
    set_instruction_type(step, @model.EndOfRoad)
  } else if has_turn_type_equal(step, @model.Fork) {
    return
  } else if turn_direction == @model.Straight &&
    is_segregated_straight_step(from) {
    set_instruction_type(
      step,
      if have_same_name(self.step_prior_to_intersection, from) {
        @model.Suppressed
      } else {
        @model.NewName
      },
    )
  } else if is_wider_straight(turn_angle) &&
    has_single_intersection(step) &&
    has_straightest_turn(step) &&
    has_straightest_turn(from) {
    set_instruction_type(
      step,
      if have_same_name(self.step_prior_to_intersection, from) {
        @model.Suppressed
      } else {
        @model.NewName
      },
    )
    modifier = @model.Straight
  } else if turn_direction != @model.Straight && is_segregated_turn_step(from) {
    set_instruction_type(step, @model.Turn)
  } else {
    set_instruction_type(step, from.maneuver.instruction.type_)
  }

  set_modifier(step, modifier)
}

///|
pub(all) struct TransferSignageStrategy {}

///|
pub impl RouteStepStrategy for TransferSignageStrategy with fn copy(self) {
  self
}

///|
pub impl SignageStrategy for TransferSignageStrategy with fn apply(
  _self,
  step,
  from,
) {
  ignore(step.adapt_step_signage(from))
  step.rotary_name = from.rotary_name
  step.rotary_pronunciation = from.rotary_pronunciation
}

///|
pub(all) struct TransferLanesStrategy {}

///|
pub impl RouteStepStrategy for TransferLanesStrategy with fn copy(self) {
  self
}

///|
pub impl LaneStrategy for TransferLanesStrategy with fn apply(_self, step, from) {
  let intersection = step.intersections[0]
  let source = from.intersections[0]
  intersection.lanes = source.lanes
  intersection.lane_description = source.lane_description.copy()
}

///|
/// Applies per-call strategy copies before joining the geometry and
/// invalidating the following step. Strategy errors propagate to the caller.
pub fn[C : CombineStrategy, S : SignageStrategy, L : LaneStrategy] combine_route_steps(
  step_at_turn_location : RouteStep,
  step_after_turn_location : RouteStep,
  combine_strategy : C,
  signage_strategy : S,
  lane_strategy : L,
) -> Unit raise {
  let combine = RouteStepStrategy::copy(combine_strategy)
  let signage = RouteStepStrategy::copy(signage_strategy)
  let lanes = RouteStepStrategy::copy(lane_strategy)
  C::apply(combine, step_at_turn_location, step_after_turn_location)
  S::apply(signage, step_at_turn_location, step_after_turn_location)
  L::apply(lanes, step_at_turn_location, step_after_turn_location)
  suppress_step(step_at_turn_location, step_after_turn_location)
}

///|
/// Returns a combined copy with the turn step's lane guidance.
pub fn[C : CombineStrategy, S : SignageStrategy] combine_route_steps_copy(
  step_at_turn_location : RouteStep,
  step_after_turn_location : RouteStep,
  combine_strategy : C,
  signage_strategy : S,
) -> RouteStep raise {
  let combined = copy_route_step(step_at_turn_location)
  combine_route_steps(
    combined,
    copy_route_step(step_after_turn_location),
    combine_strategy,
    signage_strategy,
    NoModificationStrategy::{ },
  )
  combined
}

///|
pub fn suppress_step(
  step_at_turn_location : RouteStep,
  step_after_turn_location : RouteStep,
) -> Unit {
  ignore(step_at_turn_location.elongate_by(step_after_turn_location))
  step_after_turn_location.invalidate()
}

///|
fn handle_sliproad(
  steps : ArrayView[RouteStep],
  sliproad_index : RouteStepIterator,
  max_collapse_distance : Double,
) -> Unit raise {
  let sliproad = steps[sliproad_index]
  let mut next_index = find_next_turn(steps, sliproad_index)
  while is_traffic_light_step(steps[next_index]) {
    suppress_step(sliproad, steps[next_index])
    next_index = find_next_turn(steps, next_index)
  }
  let next = steps[next_index]

  if has_waypoint_type(next) {
    set_instruction_type(sliproad, @model.Turn)
  } else {
    let previous = steps[find_previous_turn(steps, sliproad_index)]
    set_instruction_type(
      sliproad,
      if have_same_name(previous, next) {
        @model.Continue
      } else {
        @model.Turn
      },
    )
    combine_route_steps(
      sliproad,
      next,
      AdjustToCombinedTurnAngleStrategy::new(max_collapse_distance),
      TransferSignageStrategy::{ },
      TransferLanesStrategy::{ },
    )
  }
}

///|
fn merge_uturn(step : RouteStep, next : RouteStep) -> Unit raise {
  combine_route_steps(
    step,
    next,
    SetFixedInstructionStrategy::new(
      @model.TurnInstruction::new(@model.Continue, @model.UTurn),
    ),
    TransferSignageStrategy::{ },
    NoModificationStrategy::{ },
  )
}

///|
/// Collapses adjacent maneuvers and leaves invalidated steps for later cleanup.
pub fn collapse_turn_instructions(
  input : ArrayView[RouteStep],
  max_collapse_distance : Double,
) -> RouteSteps raise {
  let steps = input.map(copy_route_step)
  if steps.length() <= 2 {
    return steps
  }
  let view = steps[:]
  // Departure and arrival bound the searches for neighboring turns.
  for current_index in 1..<(steps.length() - 1) {
    let current = steps[current_index]
    let instruction = current.maneuver.instruction
    if @model.entersRoundabout(instruction) ||
      @model.staysOnRoundabout(instruction) {
      continue
    }
    if !has_turn_type(current) {
      continue
    }
    if has_turn_type_equal(current, @model.Sliproad) {
      handle_sliproad(view, current_index, max_collapse_distance)
      continue
    }

    let next = steps[find_next_turn(view, current_index)]
    if has_waypoint_type(next) {
      break
    }
    let previous_index = find_previous_turn(view, current_index)
    let previous = steps[previous_index]
    if !have_same_mode(current, next) {
      continue
    }

    let adjust = AdjustToCombinedTurnStrategy::new(
      previous, max_collapse_distance,
    )
    if is_staggered_intersection(previous, current, next) {
      combine_route_steps(
        current,
        next,
        StaggeredTurnStrategy::new(previous),
        TransferSignageStrategy::{ },
        NoModificationStrategy::{ },
      )
    } else if is_uturn(previous, current, next, max_collapse_distance) {
      merge_uturn(current, next)
    } else if is_name_oscillation(previous, current, next) {
      suppress_step(current, next)
      suppress_step(previous, current)
    } else if maneuver_preceded_by_name_change(
        previous, current, next, max_collapse_distance,
      ) ||
      maneuver_preceded_by_suppressed_direction(
        current, next, max_collapse_distance,
      ) {
      CombineStrategy::apply(adjust, next, current)
      suppress_step(previous, current)
    } else if maneuver_succeeded_by_name_change(
        current, next, max_collapse_distance,
      ) ||
      name_change_immediately_after_suppressed(
        current, next, max_collapse_distance,
      ) ||
      maneuver_succeeded_by_suppressed_direction(
        current, next, max_collapse_distance,
      ) ||
      close_choiceless_turn_after_turn(current, next, max_collapse_distance) ||
      straight_turn_followed_by_choiceless(current, next, max_collapse_distance) {
      combine_route_steps(current, next, adjust, TransferSignageStrategy::{ }, NoModificationStrategy::{
      })
    } else if suppressed_straight_between_turns(
        previous, current, next, max_collapse_distance,
      ) {
      let far_back = steps[find_previous_turn(view, previous_index)]
      suppress_step(previous, current)
      combine_route_steps(
        previous,
        next,
        AdjustToCombinedTurnStrategy::new(far_back, max_collapse_distance),
        TransferSignageStrategy::{ },
        NoModificationStrategy::{ },
      )
    }

    // Merging a pair can expose another choiceless turn or U-turn.
    let new_next = steps[find_next_turn(view, current_index)]
    if double_choiceless(current, new_next, max_collapse_distance) {
      combine_route_steps(
        current,
        new_next,
        adjust,
        TransferSignageStrategy::{ },
        NoModificationStrategy::{ },
      )
    }
    if !has_waypoint_type(previous) {
      let far_back = steps[find_previous_turn(view, previous_index)]
      if is_uturn(far_back, previous, current, max_collapse_distance) {
        merge_uturn(previous, current)
      }
    }
  }
  steps
}

///|
/// Collapses consecutive segregated steps and removes the invalidated instructions.
pub fn collapse_segregated_turn_instructions(
  input : ArrayView[RouteStep],
  _max_collapse_distance : Double,
) -> RouteSteps raise {
  let steps = input.map(copy_route_step)
  if steps.length() <= 2 {
    return steps
  }
  let last_index = steps.length() - 1
  let departure = steps[0]
  let arrival = steps[last_index]
  if has_turn_type(departure) ||
    has_turn_type(arrival) ||
    !has_waypoint_type(departure) ||
    !has_waypoint_type(arrival) {
    return steps
  }

  let view = steps[:]
  let mut current_index = 1
  for next_index in 2..<last_index {
    let current = steps[current_index]
    let next = steps[next_index]
    let previous = steps[find_previous_turn(view, current_index)]

    if current.is_segregated && next.is_segregated {
      combine_route_steps(
        current,
        next,
        CombineSegregatedStepsStrategy::{ },
        TransferSignageStrategy::{ },
        TransferLanesStrategy::{ },
      )
    } else if current.is_segregated &&
      !next.is_segregated &&
      !@model.hasRoundaboutType(current.maneuver.instruction) &&
      !@model.hasRoundaboutType(next.maneuver.instruction) {
      if bearings_are_reversed(
          first_intersection_entry_bearing(current),
          first_intersection_exit_bearing(next),
        ) {
        merge_uturn(current, next)
      } else {
        combine_route_steps(
          current,
          next,
          SegregatedTurnStrategy::new(previous),
          TransferSignageStrategy::{ },
          NoModificationStrategy::{ },
        )
      }
      current.is_segregated = false
    } else {
      current_index = next_index
    }
  }

  remove_no_turn_instructions(view)
}
