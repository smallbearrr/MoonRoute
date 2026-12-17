// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/guidance/turn_bearing.hpp

///|
#alias(bearing_scale)
pub let bearing_scale_value : Double = 360.0 / 256.0

///|
#valtype
pub struct TurnBearing {
  bearing : Byte
}

///|
pub fn TurnBearing::TurnBearing(value~ : Double = 0.0) -> TurnBearing {
  { bearing: (value / bearing_scale_value).to_int().to_byte(), }
}

///|
#alias(Get)
pub fn TurnBearing::get(self : TurnBearing) -> Double {
  self.bearing.to_int().to_double() * bearing_scale_value
}
