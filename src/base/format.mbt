// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/format.hpp

///|
pub struct RuntimeFormatString {
  value : String
}

///|
pub fn runtime_format(value : String) -> RuntimeFormatString {
  { value, }
}
