// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/assemble_steps.hpp, src/engine/guidance/assemble_steps.cpp

///|
fn get_depart_bearings(
  leg_geometry : LegGeometry,
  source_node : @engine_types.PhantomNode,
  traversed_in_reverse : Bool,
) -> (Int16, Int16) {
  @base.assertion(
    leg_geometry.locations.length() >= 2,
    "leg geometry must contain two locations",
  )
  let turn_coordinate = leg_geometry.locations[0]
  let post_turn_coordinate = leg_geometry.locations[1]
  if @geo.great_circle_distance(turn_coordinate, post_turn_coordinate) <= 1.0 {
    (0, Int16::from_int(source_node.get_bearing(traversed_in_reverse)))
  } else {
    (
      0,
      Int16::from_int(
        @geo.bearing(turn_coordinate, post_turn_coordinate).round().to_int(),
      ),
    )
  }
}

///|
fn get_arrive_bearings(
  leg_geometry : LegGeometry,
  target_node : @engine_types.PhantomNode,
  traversed_in_reverse : Bool,
) -> (Int16, Int16) {
  @base.assertion(
    leg_geometry.locations.length() >= 2,
    "leg geometry must contain two locations",
  )
  let last_index = leg_geometry.locations.length() - 1
  let turn_coordinate = leg_geometry.locations[last_index]
  let pre_turn_coordinate = leg_geometry.locations[last_index - 1]
  if @geo.great_circle_distance(turn_coordinate, pre_turn_coordinate) <= 1.0 {
    (Int16::from_int(target_node.get_bearing(traversed_in_reverse)), 0)
  } else {
    (
      Int16::from_int(
        @geo.bearing(pre_turn_coordinate, turn_coordinate).round().to_int(),
      ),
      0,
    )
  }
}

///|
pub fn assembleSteps(
  facade : &@datafacade.BaseDataFacade,
  leg_data : ArrayView[@engine_types.PathData],
  leg_geometry : LegGeometry,
  source_node : @engine_types.PhantomNode,
  target_node : @engine_types.PhantomNode,
  source_traversed_in_reverse : Bool,
  target_traversed_in_reverse : Bool,
) -> Array[RouteStep] raise @base.DisabledDatasetException {
  let weight_multiplier = facade.get_weight_multiplier()
  let source_weight = if source_traversed_in_reverse {
    source_node.reverse_weight
  } else {
    source_node.forward_weight
  }
  let source_duration = if source_traversed_in_reverse {
    source_node.reverse_duration
  } else {
    source_node.forward_duration
  }
  let source_node_id = if source_traversed_in_reverse {
    source_node.reverse_segment_id.id
  } else {
    source_node.forward_segment_id.id
  }
  let source_name_id = facade.get_name_index(source_node_id)
  let mut is_segregated = facade.is_segregated(source_node_id)
  let source_mode = facade.get_travel_mode(source_node_id)
  let source_classes = facade.get_classes(facade.get_class_data(source_node_id))
  let target_duration = if target_traversed_in_reverse {
    target_node.reverse_duration
  } else {
    target_node.forward_duration
  }
  let target_weight = if target_traversed_in_reverse {
    target_node.reverse_weight
  } else {
    target_node.forward_weight
  }
  let target_node_id = if target_traversed_in_reverse {
    target_node.reverse_segment_id.id
  } else {
    target_node.forward_segment_id.id
  }
  let target_name_id = facade.get_name_index(target_node_id)
  let target_mode = facade.get_travel_mode(target_node_id)
  let segment_count = leg_geometry.get_number_of_segments()
  @base.assertion(
    leg_geometry.locations.length() >= 2,
    "leg geometry must contain two locations",
  )
  let (bearing_before, bearing_after) = get_depart_bearings(
    leg_geometry, source_node, source_traversed_in_reverse,
  )
  let mut maneuver : StepManeuver = {
    location: source_node.location,
    bearing_before,
    bearing_after,
    instruction: @model.TurnInstruction::no_turn(),
    waypoint_type: Depart,
    exit: 0,
  }
  let mut intersection : IntermediateIntersection = {
    location: source_node.location,
    bearings: [bearing_after],
    entry: [true],
    in_index: @base.INVALID_INDEX,
    out: 0UL,
    lanes: @model.LaneTuple::new(),
    lane_description: [],
    classes: source_classes.copy(),
  }
  let steps : Array[RouteStep] = []
  let mut segment_index = 0
  if !leg_data.is_empty() {
    let mut segment_duration = @base.to_alias(0)
    let mut segment_weight = @base.to_alias(0)
    let mut step_name_id = source_name_id
    for leg_data_index, path_point in leg_data {
      segment_duration = segment_duration + path_point.duration_until_turn
      segment_weight = segment_weight + path_point.weight_until_turn
      let turn_instruction = path_turn_instruction(facade, path_point)
      if turn_instruction.turn_type() != @model.NoTurn {
        @base.assertion(
          segment_weight >= @base.to_alias(0),
          "turn step weight must be nonnegative",
        )
        let from_id = path_point.from_edge_based_node
        intersection.classes = facade.get_classes(
          facade.get_class_data(from_id),
        )
        let travel_mode = facade.get_travel_mode(from_id)
        @base.assertion(
          travel_mode > 0,
          "turn step must have an accessible travel mode",
        )
        // Later turns update the working intersection.
        steps.push({
          from_id,
          name_id: step_name_id,
          is_segregated,
          name: facade.get_name_for_id(step_name_id),
          ref: facade.get_ref_for_id(step_name_id),
          pronunciation: facade.get_pronunciation_for_id(step_name_id),
          destinations: facade.get_destinations_for_id(step_name_id),
          exits: facade.get_exits_for_id(step_name_id),
          rotary_name: "",
          rotary_pronunciation: "",
          duration: @base.from_alias(segment_duration).to_double() / 10.0,
          distance: leg_geometry.segment_distances[segment_index],
          weight: @base.from_alias(segment_weight).to_double() /
          weight_multiplier,
          mode: travel_mode,
          maneuver,
          geometry_begin: leg_geometry.front_index(segment_index),
          geometry_end: leg_geometry.back_index(segment_index) + 1,
          intersections: [copy_intersection(intersection)],
          is_left_hand_driving: facade.is_left_hand_driving(from_id),
        })
        if leg_data_index + 1 < leg_data.length() {
          let next_node_id = leg_data[leg_data_index + 1].from_edge_based_node
          step_name_id = facade.get_name_index(next_node_id)
          is_segregated = facade.is_segregated(next_node_id)
        } else {
          step_name_id = facade.get_name_index(target_node_id)
          is_segregated = facade.is_segregated(target_node_id)
        }
        let (pre_turn_bearing, post_turn_bearing) = match path_point.turn_edge {
          Some(edge) =>
            (
              facade.pre_turn_bearing(edge).get().to_int(),
              facade.post_turn_bearing(edge).get().to_int(),
            )
          None => (0, 0)
        }
        let bearing_class = facade.get_bearing_class(path_point.turn_via_node)
        let bearing_data = bearing_class.getAvailableBearings()
        let lane_data = match path_point.turn_edge {
          Some(edge) if facade.has_lane_data(edge) => facade.get_lane_data(edge)
          _ =>
            @model.LaneTupleIdPair::{
              first: @model.LaneTuple::with_values(0, @base.INVALID_LANEID),
              second: @base.INVALID_LANE_DESCRIPTIONID,
            }
        }
        intersection.in_index = bearing_class
          .findMatchingBearing(pre_turn_bearing.to_double())
          .to_uint64()
        intersection.out = bearing_class
          .findMatchingBearing(post_turn_bearing.to_double())
          .to_uint64()
        intersection.location = path_coordinate(facade, path_point)
        intersection.bearings = []
        for bearing in bearing_data {
          intersection.bearings.push(Int16::from_int(bearing.to_int()))
        }
        intersection.lanes = lane_data.first
        intersection.lane_description = if lane_data.second !=
          @base.INVALID_LANE_DESCRIPTIONID {
          facade.get_turn_description(lane_data.second).copy()
        } else {
          []
        }
        @base.assertion(
          intersection.lanes.lanes_in_turn.to_int() <=
          intersection.lane_description.length(),
          "turn lane count must fit its description",
        )
        @base.assertion(
          (
            intersection.lane_description.is_empty() &&
            intersection.lanes.lanes_in_turn == 0
          ) ||
          (
            !intersection.lane_description.is_empty() &&
            intersection.lanes.lanes_in_turn != 0
          ),
          "turn lane data must be present together",
        )
        let entry_class = match path_point.turn_edge {
          Some(edge) => facade.get_entry_class(edge)
          None => @model.empty_entry_class
        }
        intersection.entry = []
        for index = 0; index < intersection.bearings.length(); index = index + 1 {
          intersection.entry.push(
            entry_class.allowsEntry(index.reinterpret_as_uint()),
          )
        }
        maneuver = {
          location: intersection.location,
          bearing_before: Int16::from_int(
            @geo.reverse(pre_turn_bearing.to_double()).to_int(),
          ),
          bearing_after: Int16::from_int(post_turn_bearing),
          instruction: turn_instruction,
          waypoint_type: None,
          exit: 0,
        }
        segment_index = segment_index + 1
        segment_duration = @base.to_alias(0)
        segment_weight = @base.to_alias(0)
      }
    }
    let last_path_point = leg_data[leg_data.length() - 1]
    let duration = segment_duration + target_duration
    let weight = segment_weight + target_weight
    intersection.classes = facade
      .get_classes(facade.get_class_data(target_node_id))
      .copy()
    @base.assertion(
      duration >= @base.to_alias(0),
      "final traveling step duration must be nonnegative",
    )
    steps.push({
      from_id: last_path_point.from_edge_based_node,
      name_id: step_name_id,
      is_segregated,
      name: facade.get_name_for_id(step_name_id),
      ref: facade.get_ref_for_id(step_name_id),
      pronunciation: facade.get_pronunciation_for_id(step_name_id),
      destinations: facade.get_destinations_for_id(step_name_id),
      exits: facade.get_exits_for_id(step_name_id),
      rotary_name: "",
      rotary_pronunciation: "",
      duration: @base.from_alias(duration).to_double() / 10.0,
      distance: leg_geometry.segment_distances[segment_index],
      weight: @base.from_alias(weight).to_double() / weight_multiplier,
      mode: target_mode,
      maneuver,
      geometry_begin: leg_geometry.front_index(segment_index),
      geometry_end: leg_geometry.back_index(segment_index) + 1,
      intersections: [intersection],
      is_left_hand_driving: facade.is_left_hand_driving(target_node_id),
    })
  } else {
    @base.assertion(
      source_node.fwd_segment_position == target_node.fwd_segment_position,
      "empty leg must use one segment position",
    )
    @base.assertion(
      source_traversed_in_reverse == target_traversed_in_reverse,
      "empty leg must traverse both phantom nodes in the same direction",
    )
    let weight = target_weight - source_weight
    @base.assertion(
      target_weight >= source_weight,
      "target weight must not precede source weight",
    )
    @base.assertion(
      target_duration >= source_duration || weight == @base.to_alias(0),
      "target duration must not precede source duration",
    )
    let duration = @base.from_alias(target_duration - source_duration).max(0)
    steps.push({
      from_id: source_node_id,
      name_id: source_name_id,
      is_segregated,
      name: facade.get_name_for_id(source_name_id),
      ref: facade.get_ref_for_id(source_name_id),
      pronunciation: facade.get_pronunciation_for_id(source_name_id),
      destinations: facade.get_destinations_for_id(source_name_id),
      exits: facade.get_exits_for_id(source_name_id),
      rotary_name: "",
      rotary_pronunciation: "",
      duration: duration.to_double() / 10.0,
      distance: leg_geometry.segment_distances[segment_index],
      weight: @base.from_alias(weight).to_double() / weight_multiplier,
      mode: source_mode,
      maneuver,
      geometry_begin: leg_geometry.front_index(segment_index),
      geometry_end: leg_geometry.back_index(segment_index) + 1,
      intersections: [intersection],
      is_left_hand_driving: facade.is_left_hand_driving(source_node_id),
    })
  }
  @base.assertion(
    segment_index == segment_count - 1,
    "all geometry segments must be assembled",
  )
  let (bearing_before, bearing_after) = get_arrive_bearings(
    leg_geometry, target_node, target_traversed_in_reverse,
  )
  intersection = {
    location: target_node.location,
    bearings: [
      Int16::from_int(@geo.reverse(bearing_before.to_double()).to_int()),
    ],
    entry: [true],
    in_index: 0UL,
    out: @base.INVALID_INDEX,
    lanes: @model.LaneTuple::new(),
    lane_description: [],
    classes: [],
  }
  maneuver = {
    location: intersection.location,
    bearing_before,
    bearing_after,
    instruction: @model.TurnInstruction::no_turn(),
    waypoint_type: Arrive,
    exit: 0,
  }
  steps.push({
    from_id: target_node_id,
    name_id: target_name_id,
    is_segregated: facade.is_segregated(target_node_id),
    name: facade.get_name_for_id(target_name_id),
    ref: facade.get_ref_for_id(target_name_id),
    pronunciation: facade.get_pronunciation_for_id(target_name_id),
    destinations: facade.get_destinations_for_id(target_name_id),
    exits: facade.get_exits_for_id(target_name_id),
    rotary_name: "",
    rotary_pronunciation: "",
    duration: 0.0,
    distance: 0.0,
    weight: 0.0,
    mode: target_mode,
    maneuver,
    geometry_begin: leg_geometry.locations.length() - 1,
    geometry_end: leg_geometry.locations.length(),
    intersections: [intersection],
    is_left_hand_driving: facade.is_left_hand_driving(target_node_id),
  })
  let depart_step = steps[0]
  let arrive_step = steps[steps.length() - 1]
  @base.assertion(
    depart_step.intersections.length() == 1,
    "departure must have one intersection",
  )
  @base.assertion(
    depart_step.intersections[0].bearings.length() == 1,
    "departure must have one bearing",
  )
  @base.assertion(
    depart_step.intersections[0].entry.length() == 1,
    "departure must have one entry",
  )
  @base.assertion(
    depart_step.maneuver.waypoint_type == Depart,
    "first step must depart",
  )
  @base.assertion(
    arrive_step.intersections.length() == 1,
    "arrival must have one intersection",
  )
  let arrive_intersection = arrive_step.intersections[0]
  @base.assertion(
    arrive_intersection.bearings.length() == 1,
    "arrival must have one bearing",
  )
  @base.assertion(
    arrive_intersection.entry.length() == 1,
    "arrival must have one entry",
  )
  @base.assertion(
    arrive_step.maneuver.waypoint_type == Arrive,
    "last step must arrive",
  )
  @base.assertion(
    arrive_intersection.lanes == @model.LaneTuple::new(),
    "arrival must have no turn lanes",
  )
  @base.assertion(
    arrive_intersection.lane_description.is_empty(),
    "arrival must have no lane description",
  )
  @base.assertion(
    depart_step.maneuver.exit == 0 && arrive_step.maneuver.exit == 0,
    "waypoint maneuvers must have no exit",
  )
  steps
}
