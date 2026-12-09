// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/isatty.hpp

///|
pub fn is_stdout_atty() -> Bool {
  @sys.stdout_isatty()
}
