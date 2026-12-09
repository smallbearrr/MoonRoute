// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/exception_utils.hpp

///|
pub fn source_ref(path : String, line : Int32) -> String {
  "\{path}:\{line}"
}
