// MoonRoute infrastructure, no OSRM source.

///|
pub using @flatbuffers {type Offset}

///|
pub(all) enum ManeuverType {
  Turn
  NewName
  Depart
  Arrive
  Merge
  OnRamp
  OffRamp
  Fork
  EndOfRoad
  Continue
  Roundabout
  Rotary
  RoundaboutTurn
  Notification
  ExitRoundabout
  ExitRotary
}

///|
pub(all) enum Turn {
  None
  UTurn
  SharpRight
  Right
  SlightRight
  Straight
  SlightLeft
  Left
  SharpLeft
}

///|
pub(all) struct Position {
  longitude : Float
  latitude : Float
}

///|
pub(all) struct Uint64Pair {
  first : UInt64
  second : UInt64
}
