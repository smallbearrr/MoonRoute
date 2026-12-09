// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/json_util.hpp

///|
pub fn clamp_float(value : Double) -> Double {
  if value.is_nan() || value == @double.infinity {
    @double.max_value
  } else if value == @double.neg_infinity {
    @double.min_value
  } else {
    value
  }
}

///|
pub fn clamp_float32(value : Float) -> Float {
  if value.is_nan() || value == @float.infinity {
    @float.max_value
  } else if value == @float.neg_infinity {
    @float.min_value
  } else {
    value
  }
}
