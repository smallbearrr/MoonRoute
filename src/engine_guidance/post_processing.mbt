// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/post_processing.hpp, src/engine/guidance/post_processing.cpp
// Original copyright notice retained below.

///|
fn compress_roundabout_range(
  steps : RouteSteps,
  start : Int32,
  end : Int32,
) -> Unit {
  for index in (start + 1)..<end {
    let step = steps[index]
    if !has_waypoint_type(step) {
      ignore(steps[start].elongate_by(step))
      step.invalidate()
    }
  }
}

///|
fn process_roundabout_exits(
  steps : RouteSteps,
  start : Int32,
  end : Int32,
) -> Unit {
  let first = steps[start]
  let last = steps[end - 1]
  let instruction = first.maneuver.instruction
  let enters_rotary = instruction.type_ == @model.EnterRotary ||
    instruction.type_ == @model.EnterRotaryAtExit
  let enters_intersection = instruction.type_ ==
    @model.EnterRoundaboutIntersection ||
    instruction.type_ == @model.EnterRoundaboutIntersectionAtExit

  if !@model.leavesRoundabout(last.maneuver.instruction) {
    if enters_rotary {
      first.rotary_name = first.name
      first.rotary_pronunciation = first.pronunciation
    } else if enters_intersection {
      set_instruction_type(first, @model.EnterRoundabout)
    }
    compress_roundabout_range(steps, start, end)
    return
  }

  let mut exit = 0U
  for index in start..<end {
    let current = steps[index].maneuver.instruction
    if @model.staysOnRoundabout(current) || @model.leavesRoundabout(current) {
      exit += 1
    }
  }
  last.maneuver.exit = exit

  if @model.entersRoundabout(instruction) {
    first.maneuver.exit = exit
    if enters_rotary {
      first.rotary_name = first.name
      first.rotary_pronunciation = first.pronunciation
    } else if enters_intersection {
      let entry = first.intersections[0]
      let leaving = last.intersections[0]
      let angle = @geo.angle_between(
        @geo.reverse(
          entry.bearings[entry.in_index.to_int()].to_int().to_double(),
        ),
        leaving.bearings[leaving.out.to_int()].to_int().to_double(),
      )
      set_modifier(first, @model.getTurnDirection(angle))
    }
    ignore(first.adapt_step_signage(last))
  }

  // A roundabout intersection can use one maneuver across the entry and exit.
  if enters_intersection && have_same_mode(first, last) {
    compress_roundabout_range(steps, start, end)
  } else {
    compress_roundabout_range(steps, start, end - 1)
    // Standalone exits use the same public maneuver for either roundabout type.
    if has_turn_type_equal(last, @model.ExitRoundaboutIntersection) {
      set_instruction_type(last, @model.ExitRoundabout)
    }
  }
}

///|
/// Counts exits and folds intervening steps into the roundabout maneuver.
pub fn handle_roundabouts(input : ArrayView[RouteStep]) -> RouteSteps {
  let steps = input.map(copy_route_step)
  let mut first_roundabout = 0
  while first_roundabout < steps.length() &&
        !@model.hasRoundaboutType(steps[first_roundabout].maneuver.instruction) {
    first_roundabout += 1
  }
  if first_roundabout == steps.length() {
    return steps
  }

  // When the first instruction is a stay or exit, the leg starts on the roundabout.
  let mut start = if @model.entersRoundabout(
      steps[first_roundabout].maneuver.instruction,
    ) {
    first_roundabout
  } else {
    0
  }
  for index in start..<steps.length() {
    let instruction = steps[index].maneuver.instruction
    if start < 0 && @model.entersRoundabout(instruction) {
      start = index
    }
    if start >= 0 && @model.leavesRoundabout(instruction) {
      process_roundabout_exits(steps, start, index + 1)
      start = -1
    }
  }
  if start >= 0 {
    process_roundabout_exits(steps, start, steps.length())
  }
  steps.retain(should_keep_route_step)
  steps
}

///|
fn[T] drop_geometry_prefix(values : Array[T], offset : Int32) -> Unit {
  values[offset:].blit_to(values)
  values.truncate(values.length() - offset)
}

///|
fn trim_short_departure(
  steps : RouteSteps,
  geometry : LegGeometry,
  zero_length_step : Bool,
) -> Unit {
  ignore(geometry.segment_distances.remove(0))
  let offset = if zero_length_step { geometry.segment_offsets[1] } else { 1 }
  if offset > 0 {
    drop_geometry_prefix(geometry.locations, offset)
    drop_geometry_prefix(geometry.annotations, offset)
    drop_geometry_prefix(geometry.node_ids, offset)
  }

  let first_bearing = steps[0].maneuver.bearing_after
  let offsets = geometry.segment_offsets
  if zero_length_step {
    for index in 1..<offsets.length() {
      offsets[index - 1] = offsets[index] - offset
    }
    ignore(offsets.pop())

    let depart = steps[1]
    depart.duration += steps[0].duration
    depart.maneuver.waypoint_type = Depart
    depart.maneuver.bearing_before = 0
    depart.maneuver.instruction = @model.TurnInstruction::no_turn()
    let intersection = depart.intersections[0]
    intersection.lanes = @model.LaneTuple::new()
    intersection.lane_description.clear()
    intersection.bearings = [intersection.bearings[intersection.out.to_int()]]
    intersection.entry = [true]
    intersection.in_index = NO_INDEX
    intersection.out = 0
    ignore(steps.remove(0))
  } else {
    steps[0].geometry_begin = 1
    for index in 0..<offsets.length() {
      offsets[index] -= 1
    }
  }

  for step in steps {
    step.geometry_begin -= offset
    step.geometry_end -= offset
  }

  let depart = steps[0]
  let origin = geometry.locations[depart.geometry_begin]
  let next = geometry.locations[depart.geometry_begin + 1]
  let bearing = if origin != next {
    Int16::from_int(@geo.bearing(origin, next).round().to_int())
  } else {
    first_bearing
  }
  depart.maneuver.bearing_after = bearing
  depart.intersections[0].bearings[0] = bearing
}

///|
fn trim_short_arrival_step(steps : RouteSteps, geometry : LegGeometry) -> Unit {
  let arrive = steps[steps.length() - 2]
  ignore(geometry.segment_offsets.pop())
  let end = geometry.segment_offsets[geometry.segment_offsets.length() - 1]
  geometry.locations.truncate(end + 1)
  geometry.annotations.truncate(end)
  geometry.node_ids.truncate(end + 1)
  ignore(geometry.segment_distances.pop())

  arrive.maneuver.waypoint_type = Arrive
  arrive.maneuver.instruction = @model.TurnInstruction::no_turn()
  arrive.maneuver.bearing_after = 0
  arrive.intersections[0].lanes = @model.LaneTuple::new()
  arrive.intersections[0].lane_description.clear()
  arrive.geometry_end = arrive.geometry_begin + 1
  let intersection = arrive.intersections[arrive.intersections.length() - 1]
  intersection.bearings = [
    intersection.bearings[intersection.in_index.to_int()],
  ]
  intersection.entry = [true]
  intersection.out = NO_INDEX
  intersection.in_index = 0
  ignore(steps.pop())

  // Keep the arrival on the road before the removed turn.
  let previous = steps[steps.length() - 2]
  ignore(arrive.adapt_step_signage(previous))
  arrive.mode = previous.mode
}

///|
fn trim_duplicate_arrival_coordinate(
  steps : RouteSteps,
  geometry : LegGeometry,
) -> Unit {
  ignore(geometry.locations.pop())
  ignore(geometry.annotations.pop())
  ignore(geometry.node_ids.pop())
  geometry.segment_offsets[geometry.segment_offsets.length() - 1] -= 1
  let previous = steps[steps.length() - 2]
  previous.geometry_end -= 1
  let arrive = steps[steps.length() - 1]
  arrive.geometry_begin -= 1
  arrive.geometry_end -= 1
  let bearing = @geo.bearing(
    geometry.locations[previous.geometry_end - 2],
    geometry.locations[arrive.geometry_begin],
  ).round()
  arrive.maneuver.bearing_before = Int16::from_int(bearing.to_int())
  arrive.intersections[0].bearings[0] = Int16::from_int(
    @geo.reverse(bearing).to_int(),
  )
}

///|
/// Trims short segments at the leg endpoints and updates geometry and steps in place.
pub fn trim_short_segments(steps : RouteSteps, geometry : LegGeometry) -> Unit {
  if steps.length() < 2 || geometry.locations.length() <= 2 {
    return
  }

  let zero_length_step = steps[0].distance <= 1.0 && steps.length() > 2
  let duplicated_coordinate = @geo.great_circle_distance(
      geometry.locations[0],
      geometry.locations[1],
    ) <=
    1.0
  if zero_length_step || duplicated_coordinate {
    trim_short_departure(steps, geometry, zero_length_step)
  }

  if steps.length() < 2 || geometry.locations.length() == 2 {
    return
  }

  let next_to_last = steps[steps.length() - 2]
  let last_location = geometry.locations.length() - 1
  if next_to_last.distance <= 1.0 && steps.length() > 2 {
    trim_short_arrival_step(steps, geometry)
  } else if @geo.great_circle_distance(
      geometry.locations[last_location - 1],
      geometry.locations[last_location],
    ) <=
    1.0 {
    trim_duplicate_arrival_coordinate(steps, geometry)
  }
}

///|
fn is_relative_location(
  input : @geo.Coordinate,
  endpoint : @geo.Coordinate,
) -> Bool {
  let distance = @geo.great_circle_distance(input, endpoint)
  distance >= 5.0 && distance <= 300.0
}

///|
/// Sets departure and arrival modifiers from the input coordinates beside the road.
pub fn assign_relative_locations(
  input : ArrayView[RouteStep],
  geometry : LegGeometry,
  source_node : @engine_types.PhantomNode,
  target_node : @engine_types.PhantomNode,
) -> RouteSteps {
  let steps = input.map(copy_route_step)
  let locations = geometry.locations
  let start = locations[0]
  let initial_modifier = if is_relative_location(
      source_node.input_location,
      start,
    ) {
    @model.bearingToDirectionModifier(
      @geo.compute_angle(source_node.input_location, start, locations[1]),
    )
  } else {
    @model.UTurn
  }
  set_modifier(steps[0], initial_modifier)

  let last_index = locations.length() - 1
  let end = locations[last_index]
  let final_modifier = if is_relative_location(target_node.input_location, end) {
    @model.bearingToDirectionModifier(
      @geo.compute_angle(
        locations[last_index - 1],
        end,
        target_node.input_location,
      ),
    )
  } else {
    @model.UTurn
  }
  set_modifier(steps[steps.length() - 1], final_modifier)
  steps
}

///|
/// Rebuilds the segment boundaries and distances after step processing.
pub fn resync_geometry(
  geometry : LegGeometry,
  steps : ArrayView[RouteStep],
) -> LegGeometry {
  let segment_offsets = [0]
  let segment_distances : Array[Double] = []
  // Arrival is a waypoint with no corresponding segment.
  for index in 0..<(steps.length() - 1) {
    let step = steps[index]
    segment_distances.push(step.distance)
    segment_offsets.push(step.geometry_end - 1)
  }
  {
    locations: geometry.locations.copy(),
    segment_offsets,
    segment_distances,
    node_ids: geometry.node_ids.copy(),
    annotations: geometry.annotations.copy(),
  }
}

///|
/// Attaches suppressed steps to the preceding instruction and simplifies end-of-road turns.
pub fn build_intersections(input : ArrayView[RouteStep]) -> RouteSteps {
  let steps = input.map(copy_route_step)
  let mut last_valid = 0
  for index, step in steps {
    let instruction = step.maneuver.instruction
    if instruction.type_ == @model.Suppressed {
      ignore(steps[last_valid].elongate_by(step))
      step.invalidate()
    } else if !@model.isSilent(instruction) {
      if instruction.type_ == @model.EndOfRoad {
        let previous = steps[last_valid]
        if previous.intersections.length() < MIN_END_OF_ROAD_INTERSECTIONS {
          let same_name = !(step.name.is_empty() && step.ref.is_empty()) &&
            !@model.requires_name_announced(
              previous.name,
              previous.ref,
              previous.pronunciation,
              previous.exits,
              step.name,
              step.ref,
              step.pronunciation,
              step.exits,
            )
          set_instruction_type(
            step,
            if same_name {
              @model.Continue
            } else {
              @model.Turn
            },
          )
        }
      }
      last_valid = index
    }
  }
  steps.retain(should_keep_route_step)
  steps
}

///|
fn match_override_sequence(
  steps : RouteSteps,
  start : Int32,
  node_sequence : Array[@base.NodeID],
) -> Int32? {
  let mut route_index = start
  for node in node_sequence {
    while route_index < steps.length() &&
          steps[route_index].from_id != node &&
          route_index > 0 &&
          steps[route_index].from_id == steps[route_index - 1].from_id {
      // Guidance can insert extra steps that repeat the current edge-based node.
      route_index += 1
    }
    if route_index == steps.length() || steps[route_index].from_id != node {
      return None
    }
    route_index += 1
  }
  Some(route_index)
}

///|
fn log_override_debug(message : String) -> Unit {
  @base.Log::new(@base.LogDebug).write(message).flush()
}

///|
fn log_override_sequences(
  steps : RouteSteps,
  start : Int32,
  relation : @model.ManeuverOverride,
) -> Unit {
  let override_sequence = StringBuilder()
  for node in relation.node_sequence {
    override_sequence.write_string("\{node} ")
  }
  log_override_debug("Override sequence is " + override_sequence.to_string())
  let override_type = @model.internalInstructionTypeToString(
    relation.override_type,
  )
  log_override_debug("Override type is \{override_type}")
  let direction = @model.instructionModifierToString(relation.direction)
  log_override_debug("Override direction is \{direction}")
  let route_sequence = StringBuilder()
  for index in start..<steps.length() {
    route_sequence.write_string("\{steps[index].from_id} ")
  }
  log_override_debug("Route sequence is " + route_sequence.to_string())
}

///|
/// Applies matching maneuver overrides before route steps are merged or removed.
pub fn apply_overrides(
  facade : &@datafacade.BaseDataFacade,
  steps : RouteSteps,
  geometry : LegGeometry,
) -> Unit {
  let policy = @base.get_instance()
  let debug = !policy.is_mute() && policy.get_level() == @base.LogDebug
  for start, step in steps {
    if debug {
      log_override_debug("Searching for \{step.from_id}")
    }
    let overrides = facade.get_overrides_that_start_at(step.from_id)
    if overrides.is_empty() {
      continue
    }
    if debug {
      log_override_debug("~~~~ GOT A HIT, checking the rest ~~~")
    }
    for relation in overrides {
      if debug {
        log_override_sequences(steps, start, relation)
      }
      guard match_override_sequence(steps, start, relation.node_sequence)
        is Some(end) else {
        continue
      }
      if debug {
        log_override_debug(
          "Node sequence matched, looking for the step that has the via node",
        )
      }
      let via = facade.get_coordinate_of_node(relation.instruction_node)
      for index in start..<end {
        let candidate = steps[index]
        let matches = geometry.locations[candidate.geometry_begin] == via
        if debug {
          log_override_debug(
            "Leg geom from \{candidate.geometry_begin} to \{candidate.geometry_end}",
          )
          for
            coordinate_index in candidate.geometry_begin..<candidate.geometry_end {
            if geometry.locations[coordinate_index] == via {
              let offset = coordinate_index - candidate.geometry_begin
              log_override_debug("Found geometry match at \{offset}")
              break
            }
          }
          log_override_debug("\{matches}")
        }
        // The via node must be where the step begins.
        if !matches {
          continue
        }
        if has_waypoint_type(candidate) {
          if debug {
            log_override_debug("Skipping maneuver override on waypoint step")
          }
          break
        }
        if debug {
          log_override_debug("Updating step \{index}")
        }
        if relation.override_type != @model.MaxTurnType {
          if debug {
            let before = @model.internalInstructionTypeToString(
              candidate.maneuver.instruction.type_,
            )
            let after = @model.internalInstructionTypeToString(
              relation.override_type,
            )
            log_override_debug("    instruction was \{before} now \{after}")
          }
          set_instruction_type(candidate, relation.override_type)
        }
        if relation.direction != @model.MaxDirectionModifier {
          if debug {
            let before = @model.instructionModifierToString(
              candidate.maneuver.instruction.direction_modifier,
            )
            let after = @model.instructionModifierToString(relation.direction)
            log_override_debug("    direction was \{before} now \{after}")
          }
          set_modifier(candidate, relation.direction)
        }
        break
      }
    }
    if debug {
      log_override_debug("Done tweaking steps")
    }
  }
}
