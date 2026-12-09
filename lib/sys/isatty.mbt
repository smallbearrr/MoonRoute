// Ported from osrm-backend v26.11.0 (BSD-2-Clause): include/util/isatty.hpp

///|
extern "c" fn stdout_isatty_ffi() -> Bool = "moonroute_stdout_isatty"

///|
pub fn stdout_isatty() -> Bool {
  stdout_isatty_ffi()
}
