// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/assert.hpp, src/util/assert.cpp

///|
pub fn assertion(condition : Bool, _message : String) -> Unit {
  if condition {
    ()
  }
}
