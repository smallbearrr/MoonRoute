// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/guidance/turn_lanes.hpp, src/util/guidance/turn_lanes.cpp

///|
#valtype
#derive(Eq, Debug)
pub(all) struct LaneTuple {
  lanes_in_turn : Byte
  first_lane_from_the_right : Byte
}

///|
pub fn LaneTuple::new() -> LaneTuple {
  { lanes_in_turn: 0, first_lane_from_the_right: @base.INVALID_LANEID, }
}

///|
pub fn LaneTuple::with_values(
  lanes_in_turn : Byte,
  first_lane_from_the_right : Byte,
) -> LaneTuple {
  { lanes_in_turn, first_lane_from_the_right, }
}

///|
#valtype
#derive(Eq, Debug)
pub(all) struct LaneTupleIdPair {
  first : LaneTuple
  second : @base.LaneDescriptionID
}

///|
pub type LaneDataIdMap = Array[LaneTupleIdPair]

///|
pub fn LaneTuple::hash(self : LaneTuple) -> Int32 {
  self.lanes_in_turn.to_int() * 31 + self.first_lane_from_the_right.to_int()
}

///|
pub fn LaneTupleIdPair::hash(self : LaneTupleIdPair) -> Int32 {
  self.first.hash() * 31 + self.second.to_int()
}
