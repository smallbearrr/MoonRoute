// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/msb.hpp

///|
pub fn msb(value : UInt64) -> Int32 {
  let mut current = value
  let mut position = -1
  while current > 0 {
    current = current >> 1
    position += 1
  }
  position
}
