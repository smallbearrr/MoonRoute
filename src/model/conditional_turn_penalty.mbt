// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/extractor/conditional_turn_penalty.hpp

///|
pub(all) struct ConditionalTurnPenalty {
  turn_offset : UInt64
  location : @geo.Coordinate
  conditions : Array[@ds.OpeningHours]
}
