// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/bearing.hpp

///|
pub fn check_in_bounds(a : Int32, b : Int32, range : Int32) -> Bool {
  if range >= 180 {
    return true
  }
  if range < 0 {
    return false
  }
  let normalized_b = if b < 0 { b % 360 + 360 } else { b % 360 }
  let normalized_a = if a < 0 { a % 360 + 360 } else { a % 360 }
  if normalized_b - range < 0 {
    (normalized_b - range + 360 <= normalized_a && normalized_a < 360) ||
    (0 <= normalized_a && normalized_a <= normalized_b + range)
  } else if normalized_b + range > 360 {
    (normalized_b - range <= normalized_a && normalized_a < 360) ||
    (0 <= normalized_a && normalized_a <= normalized_b + range - 360)
  } else {
    normalized_b - range <= normalized_a && normalized_a <= normalized_b + range
  }
}

///|
pub fn reverse(bearing : Double) -> Double {
  if bearing >= 180.0 {
    bearing - 180.0
  } else {
    bearing + 180.0
  }
}

///|
pub fn angle_between(entry_bearing : Double, exit_bearing : Double) -> Double {
  (entry_bearing - exit_bearing + 540.0) % 360.0
}

///|
pub fn angular_deviation(angle_or_bearing : Double, from : Double) -> Double {
  let deviation = (angle_or_bearing - from).abs()
  if 360.0 - deviation < deviation {
    360.0 - deviation
  } else {
    deviation
  }
}

///|
pub fn restrict_angle_to_valid_range(angle : Double) -> Double {
  if angle < 0.0 {
    restrict_angle_to_valid_range(angle + 360.0)
  } else if angle > 360.0 {
    restrict_angle_to_valid_range(angle - 360.0)
  } else {
    angle
  }
}
