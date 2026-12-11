// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/intersection.hpp

///|
/// A potential turn together with its instruction and lane data.
#derive(Eq, Debug)
pub(all) struct ConnectedRoad {
  eid : @base.EdgeID
  initial_bearing : Double
  perceived_bearing : Double
  segment_length : Double
  mut entry_allowed : Bool
  mut angle : Double
  mut instruction : TurnInstruction
  lane_data_id : @base.LaneDataID
}

///|
pub fn ConnectedRoad::new(
  view : IntersectionViewData,
  instruction : TurnInstruction,
  lane_data_id : @base.LaneDataID,
) -> ConnectedRoad {
  {
    eid: view.eid,
    initial_bearing: view.initial_bearing,
    perceived_bearing: view.perceived_bearing,
    segment_length: view.segment_length,
    entry_allowed: view.entry_allowed,
    angle: view.angle,
    instruction,
    lane_data_id,
  }
}

///|
pub fn ConnectedRoad::compare_by_angle(
  self : ConnectedRoad,
  other : ConnectedRoad,
) -> Bool {
  self.angle < other.angle
}

///|
pub fn ConnectedRoad::mirror(self : ConnectedRoad) -> Unit {
  if @geo.angular_deviation(self.angle, 0.0) > 2.220446049250313e-16 {
    let mirrored_modifier = match self.instruction.direction_modifier_value() {
      UTurn => UTurn
      SharpRight => SharpLeft
      Right => Left
      SlightRight => SlightLeft
      Straight => Straight
      SlightLeft => SlightRight
      Left => Right
      SharpLeft => SharpRight
      _ => abort("invalid direction modifier")
    }
    self.angle = 360.0 - self.angle
    self.instruction = TurnInstruction::new(
      self.instruction.turn_type(),
      mirrored_modifier,
    )
  }
}

///|
pub type Intersection = Base[ConnectedRoad]

///|
pub impl EnableShapeOps for ConnectedRoad with fn edge_geometry(self) {
  {
    eid: self.eid,
    initial_bearing: self.initial_bearing,
    perceived_bearing: self.perceived_bearing,
    segment_length: self.segment_length,
  }
}

///|
pub impl EnableIntersectionOps for ConnectedRoad with fn view_data(self) {
  {
    eid: self.eid,
    initial_bearing: self.initial_bearing,
    perceived_bearing: self.perceived_bearing,
    segment_length: self.segment_length,
    entry_allowed: self.entry_allowed,
    angle: self.angle,
  }
}

///|
fn fixed_six(value : Double) -> String {
  let negative = value < 0.0 || (value == 0.0 && 1.0 / value < 0.0)
  let scaled = (value.abs() * 1000000.0 + 0.5).to_int64()
  let integer = (scaled / 1000000L).to_string()
  let fraction = (scaled % 1000000L).to_string()
  let padding = "0".repeat(6 - fraction.length())
  (if negative { "-" } else { "" }) + integer + "." + padding + fraction
}

///|
/// Formats the fields used when inspecting a connected road.
pub fn to_string(road : ConnectedRoad) -> String {
  "[connection] " +
  road.eid.to_string() +
  " allows entry: " +
  (if road.entry_allowed { "1" } else { "0" }) +
  " angle: " +
  fixed_six(road.angle) +
  " bearing: " +
  fixed_six(road.perceived_bearing) +
  " instruction: " +
  road.instruction.turn_type().to_int().to_string() +
  " " +
  road.instruction.direction_modifier_value().to_int().to_string() +
  " " +
  road.lane_data_id.to_string()
}
