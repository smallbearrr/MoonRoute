// MoonRoute infrastructure, no OSRM source.

///|
extern "c" fn stdout_isatty_ffi() -> Bool = "moonroute_stdout_isatty"

///|
fn stdout_isatty_impl() -> Bool {
  stdout_isatty_ffi()
}
