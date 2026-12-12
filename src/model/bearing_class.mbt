// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/guidance/bearing_class.hpp, src/util/guidance/bearing_class.cpp

///|
pub let discrete_step_size : Double = 360.0 / 24.0

///|
#derive(Eq, Hash, Debug)
pub struct BearingClass {
  available_bearings : Array[@base.DiscreteBearing]
}

///|
pub fn BearingClass::new() -> BearingClass {
  { available_bearings: [], }
}

///|
pub fn BearingClass::add(
  self : BearingClass,
  bearing : @base.DiscreteBearing,
) -> Unit {
  self.available_bearings.push(bearing)
}

///|
pub fn BearingClass::getAvailableBearings(
  self : BearingClass,
) -> Array[@base.DiscreteBearing] {
  self.available_bearings
}

///|
pub fn BearingClass::getDiscreteBearing(
  bearing : Double,
) -> @base.DiscreteBearing {
  if bearing < 0.0 || bearing > 360.0 {
    abort("bearing out of range")
  }
  let mut shifted_bearing = bearing + 0.5 * discrete_step_size
  if shifted_bearing >= 360.0 {
    shifted_bearing = shifted_bearing - 360.0
  }
  (shifted_bearing / discrete_step_size).to_int().to_uint16()
}

///|
pub fn BearingClass::findMatchingBearing(
  self : BearingClass,
  bearing : Double,
) -> Int32 {
  if self.available_bearings.length() == 0 {
    abort("empty bearing class")
  }
  let requested = bearing.to_int().to_uint16()
  let mut best = 0
  let mut best_deviation = 361
  for i = 0; i < self.available_bearings.length(); i = i + 1 {
    let candidate = self.available_bearings[i].to_int()
    let diff = (candidate - requested.to_int()).abs()
    let deviation = if diff > 180 { 360 - diff } else { diff }
    if deviation < best_deviation {
      best = i
      best_deviation = deviation
    }
  }
  best
}

///|
pub fn BearingClass::hash(self : BearingClass) -> Int32 {
  let mut hash = 0
  for bearing in self.available_bearings {
    hash = hash * 31 + bearing.to_int()
  }
  hash
}
