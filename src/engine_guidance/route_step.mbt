// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/route_step.hpp

///|
pub const NO_INDEX : UInt64 = @base.INVALID_INDEX

///|
pub(all) struct IntermediateIntersection {
  mut location : @geo.Coordinate
  mut bearings : Array[Int16]
  mut entry : Array[Bool]
  mut in_index : UInt64
  mut out : UInt64
  mut lanes : @model.LaneTuple
  mut lane_description : @model.TurnLaneDescription
  mut classes : Array[String]
}

///|
pub fn get_invalid_intersection() -> IntermediateIntersection {
  {
    location: @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
    bearings: [],
    entry: [],
    in_index: NO_INDEX,
    out: NO_INDEX,
    lanes: @model.LaneTuple::new(),
    lane_description: [],
    classes: [],
  }
}

///|
fn copy_intersection(
  intersection : IntermediateIntersection,
) -> IntermediateIntersection {
  {
    location: intersection.location,
    bearings: intersection.bearings.copy(),
    entry: intersection.entry.copy(),
    in_index: intersection.in_index,
    out: intersection.out,
    lanes: intersection.lanes,
    lane_description: intersection.lane_description.copy(),
    classes: intersection.classes.copy(),
  }
}

///|
pub(all) struct RouteStep {
  mut from_id : @base.NodeID
  mut name_id : UInt32
  mut is_segregated : Bool
  mut name : String
  mut ref : String
  mut pronunciation : String
  mut destinations : String
  mut exits : String
  mut rotary_name : String
  mut rotary_pronunciation : String
  mut duration : Double
  mut distance : Double
  mut weight : Double
  mut mode : @model.TravelMode
  mut maneuver : StepManeuver
  mut geometry_begin : Int32
  mut geometry_end : Int32
  mut intersections : Array[IntermediateIntersection]
  mut is_left_hand_driving : Bool
}

///|
pub fn RouteStep::invalidate(self : RouteStep) -> Unit {
  self.name_id = @base.EMPTY_STRINGVIEWID
  self.name = ""
  self.ref = ""
  self.pronunciation = ""
  self.destinations = ""
  self.exits = ""
  self.rotary_name = ""
  self.rotary_pronunciation = ""
  self.duration = 0.0
  self.distance = 0.0
  self.weight = 0.0
  self.mode = @model.TRAVEL_MODE_INACCESSIBLE
  self.maneuver = getInvalidStepManeuver()
  self.geometry_begin = 0
  self.geometry_end = 0
  self.intersections = [get_invalid_intersection()]
  self.is_left_hand_driving = false
}

///|
pub fn RouteStep::add_in_front(
  self : RouteStep,
  preceding_step : RouteStep,
) -> RouteStep {
  @base.assertion(
    preceding_step.geometry_end == self.geometry_begin + 1,
    "preceding step geometry must meet this step",
  )
  @base.assertion(
    self.mode == preceding_step.mode,
    "steps must use the same travel mode",
  )
  self.duration = self.duration + preceding_step.duration
  self.distance = self.distance + preceding_step.distance
  self.weight = self.weight + preceding_step.weight
  self.geometry_begin = preceding_step.geometry_begin
  let intersections : Array[IntermediateIntersection] = []
  for intersection in preceding_step.intersections {
    intersections.push(copy_intersection(intersection))
  }
  for intersection in self.intersections {
    intersections.push(copy_intersection(intersection))
  }
  self.intersections = intersections
  self
}

///|
pub fn RouteStep::elongate_by(
  self : RouteStep,
  following_step : RouteStep,
) -> RouteStep {
  @base.assertion(
    self.geometry_end == following_step.geometry_begin + 1,
    "following step geometry must meet this step",
  )
  @base.assertion(
    self.mode == following_step.mode,
    "steps must use the same travel mode",
  )
  self.duration = self.duration + following_step.duration
  self.distance = self.distance + following_step.distance
  self.weight = self.weight + following_step.weight
  self.geometry_end = following_step.geometry_end
  let intersections : Array[IntermediateIntersection] = []
  for intersection in self.intersections {
    intersections.push(copy_intersection(intersection))
  }
  for intersection in following_step.intersections {
    intersections.push(copy_intersection(intersection))
  }
  self.intersections = intersections
  self
}

///|
pub fn RouteStep::merge_with(
  self : RouteStep,
  by_step : RouteStep,
) -> RouteStep {
  if self.geometry_end == by_step.geometry_begin + 1 {
    self.add_in_front(by_step)
  } else {
    self.elongate_by(by_step)
  }
}

///|
pub fn RouteStep::adapt_step_signage(
  self : RouteStep,
  origin : RouteStep,
) -> RouteStep {
  self.name_id = origin.name_id
  self.name = origin.name
  self.pronunciation = origin.pronunciation
  self.destinations = origin.destinations
  self.exits = origin.exits
  self.ref = origin.ref
  self
}

///|
pub fn RouteStep::has_lanes_at_turn(self : RouteStep) -> Bool {
  self.num_lanes_in_total() != 0
}

///|
pub fn RouteStep::num_lanes_in_turn(self : RouteStep) -> @base.LaneID {
  self.intersections[0].lanes.lanes_in_turn
}

///|
pub fn RouteStep::num_lanes_in_total(self : RouteStep) -> @base.LaneID {
  self.intersections[0].lane_description.length().to_byte()
}

///|
pub fn RouteStep::num_lanes_to_the_right(self : RouteStep) -> @base.LaneID {
  if !self.has_lanes_at_turn() {
    return 0
  }
  self.intersections[0].lanes.first_lane_from_the_right
}

///|
pub fn RouteStep::num_lanes_to_the_left(self : RouteStep) -> @base.LaneID {
  if !self.has_lanes_at_turn() {
    return 0
  }
  self.num_lanes_in_total() -
  (self.num_lanes_in_turn() + self.num_lanes_to_the_right())
}

///|
pub fn RouteStep::lanes_to_the_left(self : RouteStep) -> ArrayView[@model.Mask] {
  let description = self.intersections[0].lane_description
  description[0:self.num_lanes_to_the_left().to_int()]
}

///|
pub fn RouteStep::lanes_to_the_right(
  self : RouteStep,
) -> ArrayView[@model.Mask] {
  let description = self.intersections[0].lane_description
  let right_count = self.num_lanes_to_the_right().to_int()
  description[description.length() - right_count:]
}
