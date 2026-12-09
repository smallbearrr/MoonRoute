// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/engine/guidance/step_maneuver.hpp

///|
#derive(Eq)
pub(all) enum WaypointType {
  None
  Arrive
  Depart
  MaxWaypointType
}

///|
pub(all) struct StepManeuver {
  mut location : @geo.Coordinate
  mut bearing_before : Int16
  mut bearing_after : Int16
  mut instruction : @model.TurnInstruction
  mut waypoint_type : WaypointType
  mut exit : UInt32
}

///|
pub fn getInvalidStepManeuver() -> StepManeuver {
  {
    location: @geo.Coordinate::from_floating(
      @geo.FloatLongitude(0.0),
      @geo.FloatLatitude(0.0),
    ),
    bearing_before: 0,
    bearing_after: 0,
    instruction: @model.TurnInstruction::no_turn(),
    waypoint_type: None,
    exit: 0,
  }
}
