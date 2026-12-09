// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/roundabout_type.hpp

///|
#derive(Eq, Debug)
pub(all) enum RoundaboutType {
  None
  Roundabout
  Rotary
  RoundaboutIntersection
}
